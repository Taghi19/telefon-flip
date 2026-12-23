/// İstənilən məhsul üzrə axtarış: tap.az + lalafo, kateqoriyasız.
/// Nəticələri süzür (uyğunluq, aksessuar, kopya) və ortaq qiyməti hesablayır.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'sources.dart';

const _ua =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

const _tapQuery = r'''
query GetAdSearch($keywords: String, $first: Int, $after: String, $source: SourceEnum!, $filters: AdFilterInput) {
  adSearch(keywords: $keywords, source: $source, filters: $filters) {
    ads(first: $first, after: $after) {
      nodes { title price updatedAt region path legacyResourceId shop { id } photo { url } }
      pageInfo { endCursor hasNextPage }
    }
  }
}''';

const warnCopy = 'Kopya / replika ola bilər';

class ProductFetch {
  ProductFetch(this.items, this.errors);
  final List<Listing> items;
  final List<String> errors;
}

class ProductSearch {
  /// tap.az — bütün kateqoriyalarda açar sözlə.
  static Future<List<Listing>> tapaz(String q, {int pages = 5, void Function(String)? onPartial}) async {
    final out = <Listing>[];
    String? after;
    var useFilters = true;
    for (var p = 0; p < pages; p++) {
      try {
        final r = await http
            .post(
              Uri.parse('https://tap.az/graphql'),
              headers: {
                'content-type': 'application/json',
                'accept': '*/*',
                'user-agent': _ua,
                'origin': 'https://tap.az',
                'referer': 'https://tap.az/elanlar',
              },
              body: jsonEncode({
                'operationName': 'GetAdSearch',
                'query': _tapQuery,
                'variables': {
                  'first': 50,
                  if (after != null) 'after': after,
                  'keywords': q,
                  'source': 'DESKTOP',
                  if (useFilters) 'filters': {'price': {'from': null, 'to': null}},
                },
              }),
            )
            .timeout(const Duration(seconds: 20));
        if (r.statusCode != 200) throw Exception('tap.az ${r.statusCode}');
        final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final ads = j['data']?['adSearch']?['ads'];
        if (ads == null) {
          if (useFilters && p == 0) {
            useFilters = false;
            p--;
            continue;
          }
          throw Exception('tap.az cavabı boş');
        }
        for (final a in ads['nodes'] as List) {
          if (a is! Map) {
            onPartial?.call('Bəzi elanlar oxunmadı.');
            continue;
          }
          try {
            final id = '${a['legacyResourceId']}';
            final price = num.tryParse('${a['price']}');
            if (!RegExp(r'^\d+$').hasMatch(id) || price == null || !price.isFinite) continue;
            out.add(Listing(
              source: Source.tapaz,
              id: id,
              title: (a['title'] ?? '') as String,
              price: price.round(),
              url: 'https://tap.az${a['path'] ?? ''}',
              isShop: a['shop'] != null,
              city: (a['region'] ?? '') as String,
              updatedAt: DateTime.tryParse((a['updatedAt'] ?? '') as String),
              thumb: a['photo']?['url'] as String?,
            ));
          } catch (_) {
            onPartial?.call('Bəzi elanlar oxunmadı.');
            continue;
          }
        }
        final pi = ads['pageInfo'];
        if (pi == null || pi['hasNextPage'] != true) break;
        final next = pi['endCursor'];
        if (next is! String || next.isEmpty || next == after) break;
        after = next;
      } catch (_) {
        if (out.isEmpty || onPartial == null) rethrow;
        onPartial('Sonrakı səhifə yüklənmədi. Nəticələr natamamdır.');
        break;
      }
    }
    return out;
  }

  /// Hər iki saytdan çəkir, təkrarları və qiyməti olmayanları atır.
  static Future<ProductFetch> fetch(String q, {bool tap = true, bool lal = true, int pages = 5}) async {
    final errors = <String>[];
    final futures = <Future<List<Listing>>>[
      if (tap)
        tapaz(q, pages: pages, onPartial: (m) => errors.add('tap.az: $m')).catchError((Object _) {
          errors.add('tap.az: Elanları yükləmək mümkün olmadı');
          return <Listing>[];
        }),
      if (lal)
        Lalafo.keywordSearch(q, pages: pages, onPartial: (m) => errors.add('lalafo: $m')).catchError((Object _) {
          errors.add('lalafo: Elanları yükləmək mümkün olmadı');
          return <Listing>[];
        }),
    ];
    final all = (await Future.wait(futures)).expand((e) => e).toList();
    final seen = <String>{};
    all.retainWhere((l) => l.price > 1 && seen.add(l.uid));
    for (final l in all) {
      if (_copy.hasMatch(norm(l.title)) && !l.warnings.contains(warnCopy)) l.warnings.add(warnCopy);
    }
    return ProductFetch(all, errors);
  }

  // ───────────── Mətn uyğunluğu ─────────────

  /// Kiçik hərf, Azərbaycan hərfləri latına, simvollar boşluğa.
  static String norm(String s) => ' ${s.toLowerCase().replaceAll('\u0307', '').replaceAll('ı', 'i').replaceAll('ə', 'e').replaceAll('ö', 'o').replaceAll('ü', 'u').replaceAll('ş', 's').replaceAll('ç', 'c').replaceAll('ğ', 'g').replaceAll(RegExp(r'[^a-z0-9а-яё]+'), ' ').trim()} ';

  static String _modelText(String s) => norm(s).replaceAllMapped(
      RegExp(r'\b(?:playstation|ps)\s*([345])\b'), (m) => 'ps${m[1]}');

  static List<String> tokens(String q) => _modelText(q)
      .trim()
      .split(' ')
      .where((t) => t.isNotEmpty)
      .toList();

  /// Sorğunun bütün sözləri başlıqda varmı (rəqəmlər tam söz kimi).
  static bool titleMatches(Listing l, List<String> toks) {
    final t = _modelText(l.title);
    for (final k in toks) {
      if (RegExp(r'^\d+$').hasMatch(k)) {
        if (!RegExp('(^|[^0-9])$k([^0-9]|\$)').hasMatch(t)) return false;
      } else if (k.length == 1 || RegExp(r'\d').hasMatch(k)) {
        if (!t.contains(' $k ')) return false;
      } else if (!t.contains(k)) {
        return false;
      }
    }
    return true;
  }

  static const _acc = [
    'pult', 'pultu', 'joystick', 'kontroller', 'sarj cihazi', 'qulaqliq', 'sukan', 'gamepad',
    'qab', 'qabi', 'cexol', 'chexol', 'case', 'keys', 'kabel', 'kabeli', 'adapter', 'adapteri', 'snur',
    'snuru', 'zaryadka', 'zaryadnik', 'qoruyucu', 'plyonka', 'steklo', 'stiker', 'strap', 'kemer', 'qayis',
    'ucluq', 'ucluqlari', 'silikon', 'korpus', 'ehtiyat', 'nakleyka', 'derzhatel', 'holder', 'stand',
  ];
  static final _copy = RegExp(r' (kopya|kopiya|kopyasi|replika|replica|copy) ');

  /// Başlıqda aksessuar sözü varsa (sorğunun özündə olmayan).
  static bool isAccessory(Listing l, List<String> toks) {
    final t = norm(l.title);
    final query = ' ${toks.join(' ')} ';
    final console = RegExp(r' (ps ?[345]|playstation ?[345]|xbox) ').hasMatch(query);
    const extras = ['oyun','oyunu','disk','diski','diskler','diskleri','gta','fifa','balans','kiraye','icare','hesab','hesabi','temir','temiri'];
    for (final w in [..._acc, if (console) ...extras]) {
      if (query.contains(' $w ')) continue;
      if (t.contains(' $w ')) return true;
    }
    return false;
  }

  // ───────────── Son axtarışlar ─────────────

  static const _recentKey = 'product_recent_v1';

  static Future<List<String>> recent() async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(_recentKey) ?? const [];
  }

  static Future<List<String>> addRecent(String q) async {
    final p = await SharedPreferences.getInstance();
    final list = [q, ...(p.getStringList(_recentKey) ?? const <String>[]).where((e) => e.toLowerCase() != q.toLowerCase())]
        .take(10)
        .toList();
    await p.setStringList(_recentKey, list);
    return list;
  }

  static Future<List<String>> removeRecent(String q) async {
    final p = await SharedPreferences.getInstance();
    final list = (p.getStringList(_recentKey) ?? const <String>[]).where((e) => e != q).toList();
    await p.setStringList(_recentKey, list);
    return list;
  }
}

// ───────────────────────── Qiymət statistikası ─────────────────────────

double _pct(List<int> s, double p) {
  if (s.isEmpty) return 0;
  final i = ((s.length - 1) * p).clamp(0, s.length - 1).toDouble();
  final lo = i.floor(), hi = i.ceil();
  return s[lo] + (s[hi] - s[lo]) * (i - lo);
}

class PriceStats {
  PriceStats._({
    required this.count,
    required this.excluded,
    required this.median,
    required this.mean,
    required this.p25,
    required this.p75,
    required this.min,
    required this.max,
    required this.privateMedian,
    required this.privateN,
    required this.shopMedian,
    required this.shopN,
    required this.hist,
    required this.histFrom,
    required this.histTo,
    required this.medianBucket,
  });

  /// Hesaba alınan elan sayı
  final int count;

  /// Kənar qiymət və ya kopya olduğu üçün atılanlar
  final int excluded;
  final double median, mean, p25, p75;
  final int min, max;
  final double? privateMedian, shopMedian;
  final int privateN, shopN;
  final List<int> hist;
  final double histFrom, histTo;
  final int medianBucket;

  /// Median-dan çox uzaq qiymətlər (0.4x-dən aşağı, 2.5x-dən yuxarı) və kopyalar atılır.
  static PriceStats? of(List<Listing> items) {
    final base = items.where((l) => !l.warnings.contains(warnCopy)).toList();
    if (base.length < 2) return null;
    final s0 = base.map((l) => l.price).toList()..sort();
    final m0 = _pct(s0, .5);
    final use = base.where((l) => l.price >= m0 * .4 && l.price <= m0 * 2.5).toList();
    if (use.length < 2) return null;
    final s = use.map((l) => l.price).toList()..sort();
    final priv = (use.where((l) => !l.isShop).map((l) => l.price).toList()..sort());
    final shop = (use.where((l) => l.isShop).map((l) => l.price).toList()..sort());
    final median = _pct(s, .5);

    // Histoqram: 5%–95% aralığı, 10 sütun
    var from = _pct(s, .05), to = _pct(s, .95);
    if (to - from < 1) {
      from = s.first.toDouble();
      to = s.last.toDouble() + 1;
    }
    const n = 10;
    final hist = List<int>.filled(n, 0);
    int bucket(num v) => (((v - from) / (to - from)) * n).floor().clamp(0, n - 1).toInt();
    for (final v in s) {
      hist[bucket(v)]++;
    }

    return PriceStats._(
      count: s.length,
      excluded: items.length - use.length,
      median: median,
      mean: s.reduce((a, b) => a + b) / s.length,
      p25: _pct(s, .25),
      p75: _pct(s, .75),
      min: s.first,
      max: s.last,
      privateMedian: priv.length >= 2 ? _pct(priv, .5) : null,
      privateN: priv.length,
      shopMedian: shop.length >= 2 ? _pct(shop, .5) : null,
      shopN: shop.length,
      hist: hist,
      histFrom: from,
      histTo: to,
      medianBucket: bucket(median),
    );
  }
}
