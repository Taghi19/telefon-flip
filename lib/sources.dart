/// tap.az (GraphQL + detal səhifəsi) və lalafo (API) mənbələri.
/// Sorğular birbaşa telefondan gedir — Azərbaycan IP-si ilə, server lazım deyil.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

const _ua =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

// ======================= tap.az =======================

/// Elan saytdan silinib (çox vaxt satılıb).
class AdGoneException implements Exception {
  @override
  String toString() => 'Elan silinib';
}

const warnDetailFailed = 'Təsvir yüklənmədi';
const warnAdGone = 'Elan saytdan silinib (çox güman satılıb)';

class TapAz {
  static const _endpoint = 'https://tap.az/graphql';
  static const _phonesCategory = 'Z2lkOi8vdGFwL0NhdGVnb3J5LzYxOQ'; // Telefonlar
  static const _brandPropId = 749; // Marka
  static const _iphoneValue = '3855'; // Apple iPhone

  static const _query = r'''
query GetAdSearch($keywords: String, $first: Int, $after: String, $source: SourceEnum!, $filters: AdFilterInput) {
  adSearch(keywords: $keywords, source: $source, filters: $filters) {
    ads(first: $first, after: $after) {
      nodes { id title price updatedAt region path kinds legacyResourceId shop { id } photo { url } }
      pageInfo { endCursor hasNextPage }
    }
  }
}''';

  /// [pages] x 50 elan çəkir. [onlyPrivate] true olsa server tərəfdə
  /// mağazalar çıxarılır.
  static Future<List<Listing>> search({
    String? keywords,
    int? minPrice,
    int? maxPrice,
    bool onlyPrivate = true,
    int pages = 4,
    DateTime? notOlderThan,
  }) async {
    final out = <Listing>[];
    String? after;
    for (var p = 0; p < pages; p++) {
      final body = jsonEncode({
        'operationName': 'GetAdSearch',
        'query': _query,
        'variables': {
          'first': 50,
          if (after != null) 'after': after,
          if (keywords != null && keywords.trim().isNotEmpty) 'keywords': keywords.trim(),
          'source': 'DESKTOP',
          'filters': {
            'categoryId': _phonesCategory,
            'price': {'from': minPrice, 'to': maxPrice},
            'regionId': null,
            'isShop': onlyPrivate ? false : null,
            'propertyOptions': {
              'collection': [
                {'legacyId': _brandPropId, 'value': _iphoneValue}
              ],
              'boolean': [],
              'range': [],
              'string': [],
            },
          },
        },
      });
      final r = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'content-type': 'application/json',
          'accept': '*/*',
          'user-agent': _ua,
          'origin': 'https://tap.az',
          'referer': 'https://tap.az/elanlar/elektronika/telefonlar',
        },
        body: body,
      );
      if (r.statusCode != 200) {
        throw Exception('tap.az ${r.statusCode}');
      }
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final ads = j['data']?['adSearch']?['ads'];
      if (ads == null) throw Exception('tap.az: cavab boşdur ${j['errors'] ?? ''}');
      var tooOld = false;
      for (final a in (ads['nodes'] as List)) {
        final updated = DateTime.tryParse(a['updatedAt'] ?? '');
        final kinds = (a['kinds'] as List?)?.cast<String>() ?? const [];
        if (notOlderThan != null &&
            updated != null &&
            updated.isBefore(notOlderThan) &&
            !kinds.contains('VIPPED')) {
          tooOld = true;
        }
        out.add(Listing(
          source: Source.tapaz,
          id: '${a['legacyResourceId']}',
          title: a['title'] ?? '',
          price: ((a['price'] ?? 0) as num).round(),
          url: 'https://tap.az${a['path']}',
          isShop: a['shop'] != null,
          city: a['region'] ?? '',
          updatedAt: updated,
          thumb: a['photo']?['url'],
        ));
      }
      final pi = ads['pageInfo'];
      if (pi == null || pi['hasNextPage'] != true || tooOld) break;
      after = pi['endCursor'];
    }
    return out;
  }

  static final _nextData = RegExp(
      r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>',
      dotAll: true);
  static final _fullPhoto = RegExp(
      r'https://tap\.azstatic\.com/uploads/full/[^"\x27\s\\]+?\.(?:jpe?g|webp|png)',
      caseSensitive: false);

  /// Təsvir, şəkillər və SIM növü.
  /// Sayt bəzən çox sorğuda 429/403 qaytarır və ya gecikir — 3 dəfə yenidən cəhd edir.
  /// Elan silinibsə [AdGoneException] atır.
  static Future<void> loadDetails(Listing l) async {
    http.Response? r;
    Object? lastErr;
    for (var attempt = 0; attempt < 3; attempt++) {
      if (attempt > 0) await Future.delayed(Duration(milliseconds: 900 * attempt * attempt));
      try {
        r = await http.get(Uri.parse(l.url), headers: {
          'user-agent': _ua,
          'accept': 'text/html,application/xhtml+xml',
          'accept-language': 'az,en;q=0.8',
        }).timeout(const Duration(seconds: 15));
      } catch (e) {
        lastErr = e;
        r = null;
        continue;
      }
      if (r.statusCode == 404 || r.statusCode == 410) throw AdGoneException();
      if (r.statusCode == 200) break;
      lastErr = Exception('tap.az detal ${r.statusCode}');
      r = null;
    }
    if (r == null) throw lastErr ?? Exception('tap.az detal');
    final html = utf8.decode(r.bodyBytes);
    final m = _nextData.firstMatch(html);
    if (m != null) {
      final data = jsonDecode(m.group(1)!);
      final state = data['props']?['pageProps']?['apolloState'] as Map?;
      if (state != null) {
        for (final v in state.values) {
          if (v is Map && v['__typename'] == 'Ad') {
            l.description = (v['body'] ?? '').toString();
            for (final p in (v['properties'] as List? ?? const [])) {
              if (p is Map && p['name'] == 'Sim-kart') {
                l.sim = (p['value'] ?? '').toString().trim();
              }
            }
            break;
          }
        }
      }
    }
    l.photos = _fullPhoto.allMatches(html).map((e) => e.group(0)!).toSet().toList();
  }
}

// ======================= lalafo =======================

class Lalafo {
  static const _api = 'https://lalafo.az/api/search/v3/feed/search';
  static const _iphoneCategory = 1361;
  static const _headers = {
    'device': 'pc',
    'country-id': '13',
    'language': 'az_AZ',
    'user-agent': _ua,
    'accept': 'application/json',
  };

  /// Açar sözlə bütün kateqoriyalarda axtarış (Bid üçün).
  static Future<List<Listing>> keywordSearch(String q, {int pages = 2}) =>
      search(pages: pages, keywords: q);

  static Future<List<Listing>> search({int pages = 4, DateTime? notOlderThan, String? keywords}) async {
    final out = <Listing>[];
    for (var p = 1; p <= pages; p++) {
      final uri = Uri.parse(_api).replace(queryParameters: {
        'expand': 'url',
        'page': '$p',
        'per-page': '50',
        if (keywords == null) 'category_id': '$_iphoneCategory',
        if (keywords == null) 'sort_by': 'newest',
        if (keywords != null) 'q': keywords,
      });
      final r = await http.get(uri, headers: _headers);
      if (r.statusCode != 200) throw Exception('lalafo ${r.statusCode}');
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final items = (j['items'] as List?) ?? const [];
      if (items.isEmpty) break;
      var tooOld = false;
      for (final i in items) {
        final ts = i['created_time'];
        final created = ts is num
            ? DateTime.fromMillisecondsSinceEpoch((ts * 1000).round())
            : null;
        if (notOlderThan != null && created != null && created.isBefore(notOlderThan)) {
          tooOld = true;
        }
        final imgs = <String>[];
        for (final im in (i['images'] as List? ?? const [])) {
          if (im is Map) {
            final u = im['original_url'] ?? im['url'] ?? im['thumbnail_url'];
            if (u is String && u.isNotEmpty) imgs.add(u);
          } else if (im is String) {
            imgs.add(im);
          }
        }
        final path = (i['url'] ?? '/ads/id-${i['id']}').toString();
        out.add(Listing(
          source: Source.lalafo,
          id: '${i['id']}',
          title: (i['title'] ?? '').toString(),
          price: ((i['price'] ?? 0) as num? ?? 0).round(),
          url: path.startsWith('http') ? path : 'https://lalafo.az$path',
          isShop: i['user']?['pro'] == true,
          city: (i['city'] ?? '').toString(),
          updatedAt: created,
          thumb: imgs.isNotEmpty ? imgs.first : null,
          description: (i['description'] ?? '').toString(),
          photos: imgs,
        ));
      }
      if (tooOld) break;
    }
    return out;
  }
}
