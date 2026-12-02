/// Canlı hərrac (eBay Live) üçün ani "MAX BID" hesablayıcı.
/// Bakı bazar qiymətləri tap.az-dan çəkilib telefonda keşlənir — axtarış dərhal, internetsiz.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'analysis.dart' show parseModel;
import 'sources.dart' show TapAz;

// ───────────────────────── Kataloq ─────────────────────────

class CatalogItem {
  const CatalogItem(this.name, this.query, this.kg, {this.must = const [], this.not = const [], this.phone = false, this.minPrice = 40});

  /// Göstərilən ad
  final String name;

  /// tap.az axtarış sözü
  final String query;

  /// Kargo çəkisi (qutu ilə, kq)
  final double kg;

  /// Başlıqda MÜTLƏQ olmalı sözlər (kiçik hərf, regex)
  final List<String> must;

  /// Başlıqda OLMAMALI sözlər
  final List<String> not;

  /// Telefondur → IMEI qeydiyyatı + aksiz əlavə olunur
  final bool phone;

  /// Bundan ucuz elanlar (aksesuar, ehtiyat hissə) sayılmır
  final int minPrice;

  String get id => name.toLowerCase();

  bool get isIphone => name.startsWith('iPhone');
}

/// Aksesuar/ehtiyat hissə/problemli elanları çıxarmaq üçün ümumi qara siyahı.
const _junk = [
  'kabro', 'çexol', 'chexol', 'cexol', ' case', 'örtük', 'ortuk', 'şüşə', 'plonka', 'qoruyucu',
  'adapter', 'kabel', 'şnur', 'ehtiyat', 'hissə', 'hisse', 'korpus', 'dəyiş', 'deyis', 'barter',
  'kopya', 'replika', 'dubai', 'kredit', 'icarə', 'icare', 'axtarıram', 'alıram', 'aliram', 'stiker',
];

List<CatalogItem> _iphones() {
  const gens = {
    '11': ['', 'Pro', 'Pro Max'],
    '12': ['', 'Pro', 'Pro Max'],
    '13': ['', 'Pro', 'Pro Max'],
    '14': ['', 'Plus', 'Pro', 'Pro Max'],
    '15': ['', 'Plus', 'Pro', 'Pro Max'],
    '16': ['', 'Plus', 'Pro', 'Pro Max'],
    '17': ['', 'Pro', 'Pro Max'],
  };
  const storages = ['128', '256', '512'];
  final out = <CatalogItem>[];
  gens.forEach((g, vars) {
    for (final v in vars) {
      for (final s in storages) {
        if (g == '17' && s == '128') continue;
        final name = 'iPhone $g${v.isEmpty ? '' : ' $v'} ${s}GB';
        final must = <String>['iphone', '\\b$g\\b', '\\b$s\\b'];
        final not = <String>[];
        if (v.isEmpty) {
          not.addAll(['pro', 'plus', 'max', 'mini']);
        } else if (v == 'Pro') {
          must.add('pro');
          not.addAll(['max', 'plus']);
        } else if (v == 'Pro Max') {
          must.addAll(['pro', 'max']);
        } else if (v == 'Plus') {
          must.add('plus');
          not.add('pro');
        }
        out.add(CatalogItem(name, 'iphone $g ${v.toLowerCase()} $s'.replaceAll('  ', ' '), .6,
            must: must, not: not, phone: true, minPrice: 150));
      }
    }
  });
  out.add(const CatalogItem('iPhone Air 256GB', 'iphone air 256', .5,
      must: ['iphone', 'air', '\\b256\\b'], phone: true, minPrice: 500));
  out.add(const CatalogItem('iPhone Air 512GB', 'iphone air 512', .5,
      must: ['iphone', 'air', '\\b512\\b'], phone: true, minPrice: 500));
  return out;
}

final List<CatalogItem> catalog = [
  ..._iphones(),
  // MacBook
  const CatalogItem('MacBook Air M1', 'macbook air m1', 2.2, must: ['macbook', 'air', '\\bm1\\b'], minPrice: 400),
  const CatalogItem('MacBook Air M2', 'macbook air m2', 2.2, must: ['macbook', 'air', '\\bm2\\b'], minPrice: 500),
  const CatalogItem('MacBook Air M3', 'macbook air m3', 2.2, must: ['macbook', 'air', '\\bm3\\b'], minPrice: 700),
  const CatalogItem('MacBook Air M4', 'macbook air m4', 2.2, must: ['macbook', 'air', '\\bm4\\b'], minPrice: 900),
  const CatalogItem('MacBook Pro 13 M1', 'macbook pro m1', 2.4, must: ['macbook', 'pro', '\\bm1\\b'], not: ['max', '16'], minPrice: 500),
  const CatalogItem('MacBook Pro 14 M1 Pro', 'macbook pro 14 m1 pro', 2.6, must: ['macbook', '\\b14\\b', 'm1'], minPrice: 900),
  const CatalogItem('MacBook Pro 14 M3', 'macbook pro 14 m3', 2.6, must: ['macbook', '\\b14\\b', 'm3'], minPrice: 1200),
  const CatalogItem('MacBook Pro 16 2019 (Intel)', 'macbook pro 16 2019', 3.2, must: ['macbook', '\\b16\\b', '2019|i7|i9'], minPrice: 500),
  const CatalogItem('MacBook Pro 16 M1 Pro/Max', 'macbook pro 16 m1', 3.2, must: ['macbook', '\\b16\\b', 'm1'], minPrice: 1200),
  // iPad
  const CatalogItem('iPad 9', 'ipad 9', 1, must: ['ipad', '\\b9\\b'], not: ['pro', 'air', 'mini'], minPrice: 150),
  const CatalogItem('iPad 10', 'ipad 10', 1, must: ['ipad', '\\b10\\b'], not: ['pro', 'air', 'mini'], minPrice: 200),
  const CatalogItem('iPad Air M2', 'ipad air m2', 1, must: ['ipad', 'air', 'm2'], minPrice: 400),
  const CatalogItem('iPad Pro 11 M4', 'ipad pro m4', 1, must: ['ipad', 'pro', 'm4'], minPrice: 800),
  const CatalogItem('iPad mini 6', 'ipad mini 6', .8, must: ['ipad', 'mini', '\\b6\\b'], minPrice: 250),
  // Apple Watch
  const CatalogItem('Apple Watch SE 2', 'apple watch se', .4, must: ['watch', '\\bse\\b'], minPrice: 100),
  const CatalogItem('Apple Watch Series 9', 'apple watch 9', .4, must: ['watch', '\\b9\\b'], not: ['ultra'], minPrice: 200),
  const CatalogItem('Apple Watch Series 10', 'apple watch 10', .4, must: ['watch', '\\b10\\b'], not: ['ultra'], minPrice: 250),
  const CatalogItem('Apple Watch Series 11', 'apple watch 11', .4, must: ['watch', '\\b11\\b'], not: ['ultra'], minPrice: 300),
  const CatalogItem('Apple Watch Ultra 2', 'apple watch ultra 2', .5, must: ['watch', 'ultra', '\\b2\\b'], minPrice: 500),
  // AirPods
  const CatalogItem('AirPods Pro 2', 'airpods pro 2', .25, must: ['airpods', 'pro', '\\b2\\b'], minPrice: 120),
  const CatalogItem('AirPods 4', 'airpods 4', .25, must: ['airpods', '\\b4\\b'], not: ['pro', 'max'], minPrice: 100),
  const CatalogItem('AirPods Max', 'airpods max', .9, must: ['airpods', 'max'], minPrice: 400),
  // Oyun
  const CatalogItem('PlayStation 5 Slim', 'ps5 slim', 5, must: ['ps5|playstation 5', 'slim'], not: ['pult', 'controller', 'disk', 'oyun'], minPrice: 500),
  const CatalogItem('PlayStation 5 Pro', 'ps5 pro', 5, must: ['ps5|playstation 5', '\\bpro\\b'], not: ['pult', 'controller'], minPrice: 900),
  const CatalogItem('PS5 DualSense pult', 'dualsense', .6, must: ['dualsense|pult|controller|joystick'], not: ['edge'], minPrice: 50),
  const CatalogItem('PS5 DualSense Edge', 'dualsense edge', .9, must: ['edge'], minPrice: 200),
  const CatalogItem('Nintendo Switch OLED', 'nintendo switch oled', 1.5, must: ['switch', 'oled'], minPrice: 300),
  const CatalogItem('Steam Deck OLED', 'steam deck oled', 1.8, must: ['steam deck', 'oled'], minPrice: 700),
  const CatalogItem('Xbox Series X', 'xbox series x', 6, must: ['xbox', 'series x|seriesx'], minPrice: 600),
  // Digər
  const CatalogItem('Ray-Ban Meta', 'ray-ban meta', .5, must: ['meta'], minPrice: 300),
  const CatalogItem('Samsung Galaxy S24 Ultra', 's24 ultra', .6, must: ['s24', 'ultra'], phone: true, minPrice: 700),
  const CatalogItem('Samsung Galaxy S25 Ultra', 's25 ultra', .6, must: ['s25', 'ultra'], phone: true, minPrice: 900),
  const CatalogItem('Dyson Airwrap', 'dyson airwrap', 2, must: ['dyson', 'airwrap'], minPrice: 400),
  const CatalogItem('Stanley Quencher 40oz', 'stanley', 1, must: ['stanley'], minPrice: 30),
];

// ───────────────────────── Ayarlar və hesablama ─────────────────────────

class BidSettings {
  BidSettings({
    this.profitPct = 30,
    this.usdAzn = 1.70,
    this.imeiFee = 80,
    this.excise = 20,
    this.usShip = 0,
    this.salesTaxPct = 0,
    this.dutyFreeUsd = 300,
    this.dutyPct = 36,
  });

  double profitPct;
  double usdAzn;

  /// IMEI qeydiyyatı (₼), yalnız telefonlar
  double imeiFee;

  /// Mobil cihaz aksizi (₼)
  double excise;

  /// ABŞ daxili çatdırılma ($)
  double usShip;
  double salesTaxPct;
  double dutyFreeUsd;
  double dutyPct;

  Map<String, dynamic> toJson() => {
        'profitPct': profitPct,
        'usdAzn': usdAzn,
        'imeiFee': imeiFee,
        'excise': excise,
        'usShip': usShip,
        'salesTaxPct': salesTaxPct,
        'dutyFreeUsd': dutyFreeUsd,
        'dutyPct': dutyPct,
      };

  static BidSettings fromJson(Map<String, dynamic> j) {
    double d(String k, double def) => (j[k] as num?)?.toDouble() ?? def;
    return BidSettings(
      profitPct: d('profitPct', 30),
      usdAzn: d('usdAzn', 1.70),
      imeiFee: d('imeiFee', 80),
      excise: d('excise', 20),
      usShip: d('usShip', 0),
      salesTaxPct: d('salesTaxPct', 0),
      dutyFreeUsd: d('dutyFreeUsd', 300),
      dutyPct: d('dutyPct', 36),
    );
  }
}

/// Kargo tarifi ($) — ABŞ, standart göndəriş.
double cargoUsd(double kg) {
  if (kg <= .1) return 3.77;
  if (kg <= .25) return 5.77;
  if (kg <= .5) return 7.77;
  if (kg <= .75) return 8.77;
  if (kg <= 1) return 9.77;
  return (kg * 10).ceil() / 10 * 9.77;
}

class BidResult {
  BidResult({required this.maxBid, required this.cargo, required this.duty, required this.fixedAzn, required this.targetCostAzn});
  final double maxBid; // $
  final double cargo; // $
  final double duty; // $
  final double fixedAzn; // ₼
  final double targetCostAzn; // ₼
}

/// Bakıda [resaleAzn]-ə satılacaq əşya üçün maksimum bid ($).
BidResult maxBid({required double resaleAzn, required double kg, required bool phone, required BidSettings s}) {
  final cargo = cargoUsd(kg);
  final fixed = phone ? s.imeiFee + s.excise : 0.0;
  final target = resaleAzn / (1 + s.profitPct / 100);
  final t = (target - fixed) / s.usdAzn; // $ ilə icazə verilən: (bid*(1+tax) + usShip + cargo + duty)
  final tax = 1 + s.salesTaxPct / 100;
  final r = s.dutyPct / 100;
  // dəyər = bid*tax + usShip + cargo (gömrük dəyəri)
  double value;
  if (t <= s.dutyFreeUsd) {
    value = t;
  } else {
    value = (t + r * s.dutyFreeUsd) / (1 + r);
  }
  final bid = math.max(0.0, (value - s.usShip - cargo) / tax);
  final duty = math.max(0.0, value - s.dutyFreeUsd) * r;
  return BidResult(maxBid: bid, cargo: cargo, duty: duty, fixedAzn: fixed, targetCostAzn: target);
}

// ───────────────────────── Bazar qiymətləri (keş) ─────────────────────────

class MarketPrice {
  MarketPrice({required this.median, required this.low, required this.count, required this.updated});
  final double median;
  final double low; // 25-ci faiz — "tez satılan" qiymət
  final int count;
  final DateTime updated;

  Map<String, dynamic> toJson() =>
      {'m': median, 'l': low, 'c': count, 'u': updated.toIso8601String()};
  static MarketPrice fromJson(Map<String, dynamic> j) => MarketPrice(
        median: (j['m'] as num).toDouble(),
        low: (j['l'] as num).toDouble(),
        count: j['c'] as int,
        updated: DateTime.tryParse(j['u'] as String? ?? '') ?? DateTime(2000),
      );
}

class BidStore {
  BidStore._();
  static final BidStore instance = BidStore._();

  final Map<String, MarketPrice> prices = {};
  BidSettings settings = BidSettings();
  DateTime? lastRefresh;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    try {
      final s = p.getString('bid_prices_v1');
      if (s != null) {
        (jsonDecode(s) as Map<String, dynamic>).forEach((k, v) {
          prices[k] = MarketPrice.fromJson(v as Map<String, dynamic>);
        });
      }
      final st = p.getString('bid_settings_v1');
      if (st != null) settings = BidSettings.fromJson(jsonDecode(st) as Map<String, dynamic>);
      lastRefresh = DateTime.tryParse(p.getString('bid_last') ?? '');
    } catch (_) {}
  }

  Future<void> saveSettings() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('bid_settings_v1', jsonEncode(settings.toJson()));
  }

  Future<void> _savePrices() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('bid_prices_v1', jsonEncode(prices.map((k, v) => MapEntry(k, v.toJson()))));
    await p.setString('bid_last', (lastRefresh ?? DateTime.now()).toIso8601String());
  }

  /// Bütün kataloqu tap.az-dan yenilə (paralel 4-4). Telefonda ~1-2 dəq.
  Future<int> refreshAll({void Function(int done, int total)? onProgress}) async {
    var ok = 0;
    var done = 0;
    final iphones = catalog.where((e) => e.isIphone).toList();
    final others = catalog.where((e) => !e.isIphone).toList();
    // 1) iPhone-lar: Telefonlar kateqoriyasından son ~600 elan, modelə görə qruplaşdır
    try {
      final ads = await TapAz.search(onlyPrivate: false, pages: 12);
      final rows = [for (final l in ads) (l.title, l.price, l.isShop)];
      for (final it in iphones) {
        final mp = _stats(rows.where((r) => _iphoneMatch(it, r.$1)).toList(), it.minPrice);
        if (mp != null) {
          prices[it.id] = mp;
          ok++;
        }
      }
    } catch (_) {}
    done = iphones.length;
    onProgress?.call(done, catalog.length);
    // 2) Digərləri: açar sözlə axtarış
    for (var i = 0; i < others.length; i += 4) {
      final batch = others.skip(i).take(4).toList();
      await Future.wait(batch.map((it) async {
        try {
          final mp = await fetchPrice(it);
          if (mp != null) {
            prices[it.id] = mp;
            ok++;
          }
        } catch (_) {}
        done++;
        onProgress?.call(done, catalog.length);
      }));
    }
    lastRefresh = DateTime.now();
    await _savePrices();
    return ok;
  }

  /// Tək model üçün canlı qiymət (2-3 san).
  Future<MarketPrice?> refreshOne(CatalogItem it) async {
    final mp = await fetchPrice(it);
    if (mp != null) {
      prices[it.id] = mp;
      await _savePrices();
    }
    return mp;
  }
}

// ───────────────────────── tap.az sorğusu ─────────────────────────

const _ua =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

const _q = r'''
query GetAdSearch($keywords: String, $first: Int, $after: String, $source: SourceEnum!, $filters: AdFilterInput) {
  adSearch(keywords: $keywords, source: $source, filters: $filters) {
    ads(first: $first, after: $after) {
      nodes { title price shop { id } }
      pageInfo { endCursor hasNextPage }
    }
  }
}''';

Future<List<(String, int, bool)>> _search(String keywords, {int pages = 2, int? minPrice}) async {
  final out = <(String, int, bool)>[];
  String? after;
  var useFilters = true;
  for (var p = 0; p < pages; p++) {
    final r = await http.post(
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
        'query': _q,
        'variables': {
          'first': 50,
          if (after != null) 'after': after,
          'keywords': keywords,
          'source': 'DESKTOP',
          if (useFilters) 'filters': {'price': {'from': minPrice, 'to': null}},
        },
      }),
    );
    if (r.statusCode != 200) throw Exception('tap.az ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final ads = j['data']?['adSearch']?['ads'];
    if (ads == null) {
      if (useFilters && p == 0) {
        // filtr qəbul olunmadısa, filtrsiz yenidən cəhd et
        useFilters = false;
        p--;
        continue;
      }
      throw Exception('tap.az cavabı boş');
    }
    for (final a in ads['nodes'] as List) {
      out.add(((a['title'] ?? '') as String, ((a['price'] ?? 0) as num).round(), a['shop'] != null));
    }
    final pi = ads['pageInfo'];
    if (pi == null || pi['hasNextPage'] != true) break;
    after = pi['endCursor'];
  }
  return out;
}

bool _matches(CatalogItem it, String title) {
  final t = ' ${title.toLowerCase()} ';
  for (final m in it.must) {
    if (!RegExp(m).hasMatch(t)) return false;
  }
  for (final n in it.not) {
    if (RegExp('\\b${RegExp.escape(n)}\\b').hasMatch(t)) return false;
  }
  for (final j in _junk) {
    if (t.contains(j)) return false;
  }
  return true;
}

double _pct(List<int> s, double p) {
  final i = ((s.length - 1) * p).clamp(0, s.length - 1).toDouble();
  final lo = i.floor(), hi = i.ceil();
  return s[lo] + (s[hi] - s[lo]) * (i - lo);
}

bool _iphoneMatch(CatalogItem it, String title) {
  final pm = parseModel(title);
  return pm != null && pm.key == it.name;
}

MarketPrice? _stats(List<(String, int, bool)> rows, int minPrice) {
  // Şəxsi satıcılar əsasdır; azdırsa mağazaları da qat
  var prices = rows.where((a) => !a.$3 && a.$2 >= minPrice).map((a) => a.$2).toList();
  if (prices.length < 4) prices = rows.where((a) => a.$2 >= minPrice).map((a) => a.$2).toList();
  if (prices.length < 3) return null;
  prices.sort();
  // Kənar qiymətləri at: median-ın 0.55x-dən aşağı və 1.8x-dən yuxarı
  final m0 = _pct(prices, .5);
  prices = prices.where((p) => p >= m0 * .55 && p <= m0 * 1.8).toList();
  if (prices.length < 3) return null;
  return MarketPrice(
    median: _pct(prices, .5),
    low: _pct(prices, .25),
    count: prices.length,
    updated: DateTime.now(),
  );
}

Future<MarketPrice?> fetchPrice(CatalogItem it) async {
  if (it.isIphone) {
    final ads = await TapAz.search(keywords: it.query, onlyPrivate: false, pages: 3);
    return _stats([for (final l in ads) if (_iphoneMatch(it, l.title)) (l.title, l.price, l.isShop)], it.minPrice);
  }
  final ads = await _search(it.query, minPrice: it.minPrice);
  return _stats(ads.where((a) => _matches(it, a.$1)).toList(), it.minPrice);
}

/// Sürətli axtarış: "14 pro 256", "mba m2", "ps5" kimi yazılışları tanıyır.
List<CatalogItem> searchCatalog(String q) {
  final s = q
      .toLowerCase()
      .replaceAll('promax', 'pro max')
      .replaceAll('pm', 'pro max')
      .replaceAll('mba', 'macbook air')
      .replaceAll('mbp', 'macbook pro')
      .replaceAll('gb', '')
      .replaceAll('tb', '');
  final tokens = s.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (tokens.isEmpty) return catalog.take(30).toList();
  final res = <(CatalogItem, int)>[];
  for (final it in catalog) {
    final n = it.name.toLowerCase().replaceAll('gb', '');
    var score = 0;
    var all = true;
    for (final t in tokens) {
      if (RegExp('(^|\\s)${RegExp.escape(t)}').hasMatch(n)) {
        score += 2;
      } else if (n.contains(t)) {
        score += 1;
      } else {
        all = false;
        break;
      }
    }
    if (all) {
      // "14 pro" yazanda Pro Max-dan əvvəl Pro gəlsin
      score -= n.split(' ').length;
      res.add((it, score));
    }
  }
  res.sort((a, b) => b.$2.compareTo(a.$2));
  return res.map((e) => e.$1).toList();
}
