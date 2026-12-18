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

/// Apollo səhifəsində əlaqəli elanlar əsas elandan əvvəl gələ bilər.
Map? findTapAd(Map? state, String id) {
  final ads = state?.values.whereType<Map>().where((a) => a['__typename'] == 'Ad').toList() ?? [];
  for (final ad in ads) {
    final path = RegExp(r'/(\d+)(?:[/?#]|$)').firstMatch('${ad['path'] ?? ''}')?.group(1);
    final legacy = ad['legacyResourceId']?.toString();
    if ((legacy != null && legacy != id) || (path != null && path != id)) continue;
    if (legacy == id || path == id || '${ad['id']}' == id) return ad;
  }
  if (ads.length == 1 && ads.single['id'] == null && ads.single['legacyResourceId'] == null &&
      ads.single['path'] == null) return ads.single;
  return null;
}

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
    void Function(String)? onPartial,
  }) async {
    final out = <Listing>[];
    String? after;
    for (var p = 0; p < pages; p++) {
      try {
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
        ).timeout(const Duration(seconds: 20));
        if (r.statusCode != 200) {
          throw Exception('tap.az ${r.statusCode}');
        }
        final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final ads = j['data']?['adSearch']?['ads'];
        if (ads == null) throw Exception('tap.az: cavab boşdur ${j['errors'] ?? ''}');
        for (final a in (ads['nodes'] as List)) {
          try {
            if (a is! Map) continue;
            final id = '${a['legacyResourceId']}';
            final price = num.tryParse('${a['price']}');
            if (!RegExp(r'^\d+$').hasMatch(id) || price == null || !price.isFinite) continue;
            final updated = DateTime.tryParse(a['updatedAt'] ?? '');
            out.add(Listing(
              source: Source.tapaz,
              id: id,
              title: a['title'] ?? '',
              price: price.round(),
              url: 'https://tap.az${a['path']}',
              isShop: a['shop'] != null,
              city: a['region'] ?? '',
              updatedAt: updated,
              thumb: a['photo']?['url'],
            ));
          } on TypeError {
            continue;
          } on ArgumentError {
            continue;
          }
        }
        final pi = ads['pageInfo'];
        if (pi == null || pi['hasNextPage'] != true) break;
        after = pi['endCursor'];
      } catch (_) {
        if (out.isEmpty || onPartial == null) rethrow;
        onPartial('Sonrakı səhifə yüklənmədi. Nəticələr natamamdır.');
        break;
      }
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
      final v = findTapAd(state, l.id);
      if (v == null) throw const FormatException('Elan nömrəsi uyğun gəlmir');
      l.description = (v['body'] ?? '').toString();
      for (final p in (v['properties'] as List? ?? const [])) {
        if (p is Map && p['name'] == 'Sim-kart') l.sim = (p['value'] ?? '').toString().trim();
      }
    } else {
      throw const FormatException('Elanın təsviri oxunmadı');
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
  static Future<List<Listing>> keywordSearch(String q, {int pages = 2, void Function(String)? onPartial}) =>
      search(pages: pages, keywords: q, onPartial: onPartial);

  static Future<List<Listing>> search({int pages = 4, DateTime? notOlderThan, String? keywords, void Function(String)? onPartial}) async {
    final out = <Listing>[];
    for (var p = 1; p <= pages; p++) {
      try {
        final uri = Uri.parse(_api).replace(queryParameters: {
          'expand': 'url',
          'page': '$p',
          'per-page': '50',
          if (keywords == null) 'category_id': '$_iphoneCategory',
          if (keywords == null) 'sort_by': 'newest',
          if (keywords != null) 'q': keywords,
        });
        final r = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 20));
        if (r.statusCode != 200) throw Exception('lalafo ${r.statusCode}');
        final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final items = j['items'];
        if (items is! List) throw const FormatException('Elan siyahısı yoxdur');
        if (items.isEmpty) break;
        for (final i in items) {
          try {
            if (i is! Map) continue;
            final id = '${i['id']}';
            final price = num.tryParse('${i['price']}');
            if (!RegExp(r'^\d+$').hasMatch(id) || price == null || !price.isFinite) continue;
            final ts = i['created_time'];
            final created = ts is num
                ? DateTime.fromMillisecondsSinceEpoch((ts * 1000).round())
                : null;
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
              id: id,
              title: (i['title'] ?? '').toString(),
              price: price.round(),
              url: path.startsWith('http') ? path : 'https://lalafo.az$path',
              isShop: i['user']?['pro'] == true,
              city: (i['city'] ?? '').toString(),
              updatedAt: created,
              thumb: imgs.isNotEmpty ? imgs.first : null,
              description: (i['description'] ?? '').toString(),
              photos: imgs,
            ));
          } on TypeError {
            continue;
          } on ArgumentError {
            continue;
          }
        }
      } catch (_) {
        if (out.isEmpty || onPartial == null) rethrow;
        onPartial('Sonrakı səhifə yüklənmədi. Nəticələr natamamdır.');
        break;
      }
    }
    return out;
  }
}
