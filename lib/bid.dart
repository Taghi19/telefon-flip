/// Canlı hərrac (eBay Live) üçün ani "MAX BID" hesablayıcı.
/// Bakı bazar qiymətləri tap.az-dan çəkilib telefonda keşlənir — axtarış dərhal, internetsiz.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as html_parser;
import 'package:shared_preferences/shared_preferences.dart';

import 'analysis.dart' show parseModel, isPhoneAccessory;
import 'models.dart';
import 'storage_recovery.dart';
import 'sources.dart' show TapAz, Lalafo;

// ───────────────────────── Kataloq ─────────────────────────

class CatalogItem {
  const CatalogItem(this.name, this.query, this.kg,
      {this.must = const [], this.not = const [], this.phone = false, this.laptop = false, this.minPrice = 40});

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

  /// Noutbuk/kompüter — gömrük rüsumu 5% (+18% ƏDV), digər mallardan aşağı
  final bool laptop;

  /// Bundan ucuz elanlar (aksesuar, ehtiyat hissə) sayılmır
  final int minPrice;

  bool get isLaptop => laptop || name.startsWith('MacBook');

  String get id => name.toLowerCase();

  bool get isIphone => name.startsWith('iPhone') && !name.endsWith('★') && must.contains('iphone');

  Map<String, dynamic> toJson() =>
      {'name': name, 'query': query, 'kg': kg, 'must': must, 'not': not, 'phone': phone, 'laptop': laptop, 'minPrice': minPrice};
  static CatalogItem fromJson(Map<String, dynamic> j) => CatalogItem(
        j['name'] as String,
        j['query'] as String,
        (j['kg'] as num).toDouble(),
        must: ((j['must'] as List?) ?? const []).cast<String>(),
        not: ((j['not'] as List?) ?? const []).cast<String>(),
        phone: (j['phone'] as bool?) ?? false,
        laptop: (j['laptop'] as bool?) ?? false,
        minPrice: (j['minPrice'] as num?)?.toInt() ?? 40,
      );

  /// İstifadəçinin yazdığı addan sadə kataloq elementi.
  static CatalogItem custom(
      {required String name, required double kg, required bool phone, bool laptop = false, int minPrice = 40}) {
    final words = name.toLowerCase().split(RegExp(r'\s+')).where((w) => w.length > 1).toList();
    return CatalogItem('$name ★', name.toLowerCase(), kg,
        must: [for (final w in words) RegExp.escape(w)], phone: phone, laptop: laptop, minPrice: minPrice);
  }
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

/// Bütün kataloq: hazır + istifadəçinin əlavə etdikləri.
List<CatalogItem> get catalog => [...builtinCatalog, ...BidStore.instance.custom];

final List<CatalogItem> builtinCatalog = [
  ..._iphones(),
  // MacBook (isLaptop → 5% rüsum)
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
    this.laptopDutyPct = 23.9,
    this.customsFeeAzn = 25,
    this.usedUsd = 0,
    this.usedMonth = '',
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
  /// Aylıq gömrüksüz limit ($) — təqvim ayı üzrə, bütün bağlamalar cəmi
  double dutyFreeUsd;

  /// Limiti aşan hissədən: digər mallar ~15% rüsum + 18% ƏDV ≈ 36%
  double dutyPct;

  /// Noutbuk: 5% rüsum + 18% ƏDV (rüsumlu dəyərdən) = 1.05 × 1.18 − 1 ≈ 23.9%
  double laptopDutyPct;

  /// Limit aşılanda sabit: gömrük yığımı 15 ₼ + elektron xidmət 10 ₼
  double customsFeeAzn;

  /// Bu ay artıq bəyan olunmuş dəyər ($) və hansı ay ('2026-12')
  double usedUsd;
  String usedMonth;

  static String monthKey([DateTime? t]) {
    final d = t ?? DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }

  /// Bu ay istifadə olunub (ay dəyişibsə 0)
  double get usedThisMonth => usedMonth == monthKey() ? usedUsd : 0;

  /// Bu ay gömrüksüz qalan limit ($)
  double get freeLeftUsd => math.max(0, dutyFreeUsd - usedThisMonth);

  void setUsed(double usd) {
    usedUsd = math.max(0, usd);
    usedMonth = monthKey();
  }

  void addUsed(double usd) => setUsed(usedThisMonth + usd);

  Map<String, dynamic> toJson() => {
        'profitPct': profitPct,
        'usdAzn': usdAzn,
        'imeiFee': imeiFee,
        'excise': excise,
        'usShip': usShip,
        'salesTaxPct': salesTaxPct,
        'dutyFreeUsd': dutyFreeUsd,
        'dutyPct': dutyPct,
        'laptopDutyPct': laptopDutyPct,
        'customsFeeAzn': customsFeeAzn,
        'usedUsd': usedUsd,
        'usedMonth': usedMonth,
      };

  static BidSettings fromJson(Map<String, dynamic> j) {
    double d(String k, double def) {
      final value = j[k] is num ? (j[k] as num).toDouble() : null;
      if (value == null || !value.isFinite || value < 0 ||
          (k == 'usdAzn' && value <= 0) ||
          (k.endsWith('Pct') && value > 100)) return def;
      return value;
    }
    return BidSettings(
      profitPct: d('profitPct', 30),
      usdAzn: d('usdAzn', 1.70),
      imeiFee: d('imeiFee', 80),
      excise: d('excise', 20),
      usShip: d('usShip', 0),
      salesTaxPct: d('salesTaxPct', 0),
      dutyFreeUsd: d('dutyFreeUsd', 300),
      dutyPct: d('dutyPct', 36),
      laptopDutyPct: d('laptopDutyPct', 23.9),
      customsFeeAzn: d('customsFeeAzn', 25),
      usedUsd: d('usedUsd', 0),
      usedMonth: (j['usedMonth'] as String?) ?? '',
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
  BidResult({
    required this.maxBid,
    required this.cargo,
    required this.duty,
    required this.feeAzn,
    required this.fixedAzn,
    required this.targetCostAzn,
    required this.valueUsd,
    required this.freeLeftUsd,
    required this.dutyPct,
  });
  final double maxBid; // $
  final double cargo; // $
  final double duty; // $ — rüsum + ƏDV (limiti aşan hissədən)
  final double feeAzn; // ₼ — gömrük yığımı + e-xidmət (yalnız limit aşılanda)
  final double fixedAzn; // ₼ — IMEI + aksiz (telefon)
  final double targetCostAzn; // ₼ — mənfəətlə birlikdə icazə verilən ümumi xərc
  final double valueUsd; // $ — gömrük dəyəri (bid + vergi + ABŞ çatdırılma + kargo)
  final double freeLeftUsd; // $ — hesabda istifadə olunan qalan limit
  final double dutyPct; // tətbiq olunan dərəcə

  bool get overLimit => duty > 0;

  /// Bakıya çatana qədər bid-dən əlavə xərclər (₼)
  double extraAzn(double usdAzn) => (cargo + duty) * usdAzn + feeAzn + fixedAzn;
}

double _rate(bool laptop, BidSettings s) => (laptop ? s.laptopDutyPct : s.dutyPct) / 100;

/// Faktiki alış üçün gömrük: [valueUsd] = gömrük dəyəri ($).
({double duty, double feeAzn}) customsFor({required double valueUsd, required bool laptop, required BidSettings s}) {
  final over = valueUsd - s.freeLeftUsd;
  if (over <= 0) return (duty: 0.0, feeAzn: 0.0);
  return (duty: over * _rate(laptop, s), feeAzn: s.customsFeeAzn);
}

/// Bakıda [resaleAzn]-ə satılacaq əşya üçün maksimum bid ($).
///
/// Qayda: ayda $300-a qədər (bütün bağlamalar cəmi) gömrüksüz. Limiti aşan HİSSƏDƏN
/// rüsum + ƏDV, üstəgəl sabit yığım. Gömrük dəyərinə bid, sales tax, ABŞ çatdırılma və kargo daxildir.
BidResult maxBid({
  required double resaleAzn,
  required double kg,
  required bool phone,
  bool laptop = false,
  required BidSettings s,
}) {
  final cargo = cargoUsd(kg);
  const fixed = 0.0; // telefon gətirilmir — IMEI/aksiz hesablanmır
  final target = resaleAzn / (1 + s.profitPct / 100);
  final t = (target - fixed) / s.usdAzn; // $: gömrük dəyəri + rüsum + yığım ən çox bu qədər ola bilər
  final tax = 1 + s.salesTaxPct / 100;
  final r = _rate(laptop, s);
  final free = s.freeLeftUsd;
  final fee = s.customsFeeAzn / s.usdAzn;

  // 1) Limitdən çıxmırıq: dəyər ≤ qalan limit, gömrük yoxdur
  var value = math.min(t, free);
  var duty = 0.0;
  var feeAzn = 0.0;
  // 2) Limiti aşırıq: dəyər + (dəyər − limit)·r + yığım = t
  if (t > free) {
    final v = (t - fee + r * free) / (1 + r);
    if (v > free) {
      value = v;
      duty = (v - free) * r;
      feeAzn = s.customsFeeAzn;
    }
  }
  final bid = math.max(0.0, (value - s.usShip - cargo) / tax);
  return BidResult(
    maxBid: bid,
    cargo: cargo,
    duty: duty,
    feeAzn: feeAzn,
    fixedAzn: fixed,
    targetCostAzn: target,
    valueUsd: value,
    freeLeftUsd: free,
    dutyPct: r * 100,
  );
}

// ───────────────────────── Bazar qiymətləri (keş) ─────────────────────────

class MarketPrice {
  MarketPrice({required this.median, required this.low, required this.count, required this.updated,
    this.ads = const [], this.observedIds, this.trackingComplete = false});
  final Set<String>? observedIds;
  final bool trackingComplete;
  final double median;
  final double low; // 25-ci faiz — "tez satılan" qiymət
  final int count;
  final DateTime updated;

  /// Hesablamaya daxil olan elanlar (ucuzdan bahaya)
  final List<Listing> ads;

  Map<String, dynamic> toJson() => {
        'm': median,
        'l': low,
        'c': count,
        'u': updated.toIso8601String(),
        'a': [for (final l in ads) l.toJson()],
      };
  static MarketPrice fromJson(Map<String, dynamic> j) => MarketPrice(
        median: (j['m'] as num).toDouble(),
        low: (j['l'] as num).toDouble(),
        count: j['c'] as int,
        updated: DateTime.tryParse(j['u'] as String? ?? '') ?? DateTime(2000),
        ads: [
          for (final a in (j['a'] as List? ?? const []))
            Listing.fromJson(a as Map<String, dynamic>)
        ],
      );
}

class BidStore {
  BidStore._();
  static final BidStore instance = BidStore._();

  final Map<String, MarketPrice> prices = {};
  BidSettings settings = BidSettings();

  /// İstifadəçinin əlavə etdiyi modellər
  final List<CatalogItem> custom = [];

  /// Satış sürəti izləmə: model → (elan id → ilk görülmə), satılma müddətləri (gün)
  final Map<String, Map<String, int>> _seen = {};
  final Map<String, List<double>> _soldDays = {};
  final Map<String, Map<String, double>> _missingDays = {};

  /// Qiymət tarixçəsi: model → [(gün, median)]
  final Map<String, List<(int, double)>> history = {};
  DateTime? lastRefresh;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    await recoverStoredValue(p, 'bid_prices_v1', (value, decoder) {
      prices.addAll(decoder.map(value, (row) {
        final data = Map<String, dynamic>.from(row as Map);
        final ads = decoder.list(data['a'] ?? [],
            (ad) => Listing.fromJson(ad as Map<String, dynamic>));
        data['a'] = [for (final ad in ads) ad.toJson()];
        final price = MarketPrice.fromJson(data);
        if (!price.median.isFinite || price.median <= 0 ||
            !price.low.isFinite || price.low <= 0 || price.count <= 0) {
          throw const FormatException('Invalid stored price');
        }
        return price;
      }));
    });
    await recoverStoredValue(p, 'bid_settings_v1', (value, decoder) {
      settings = BidSettings.fromJson(value as Map<String, dynamic>);
    });
    lastRefresh = DateTime.tryParse(p.getString('bid_last') ?? '');
    await recoverStoredValue(p, 'bid_custom_v1', (value, decoder) {
      custom.addAll(decoder.list(value, (row) {
        final item = CatalogItem.fromJson(row as Map<String, dynamic>);
        if (!item.kg.isFinite || item.kg <= 0 || item.name.trim().isEmpty) {
          throw const FormatException('Invalid stored model');
        }
        // Materialize lazy casts so a damaged element is isolated here.
        item.must.toList();
        item.not.toList();
        return item;
      }));
    });
    await recoverStoredValue(p, 'bid_track_v1', (value, decoder) {
      final now = DateTime.now().millisecondsSinceEpoch;
      double duration(dynamic value) {
        final days = (value as num).toDouble();
        if (!days.isFinite || days <= 0) throw const FormatException('Invalid duration');
        return days;
      }
      decoder.map(value, (row) {
        final m = row as Map<String, dynamic>;
        return m;
      }).forEach((key, row) {
        _seen[key] = decoder.map(row['s'], (value) {
          final time = value as int;
          if (time < 0 || time > now) throw const FormatException('Invalid observation');
          return time;
        });
        _soldDays[key] = decoder.list(row['d'] ?? [], duration);
        _missingDays[key] = decoder.map(row['gone'] ?? <String, dynamic>{}, duration);
      });
    });
    await recoverStoredValue(p, 'bid_hist_v1', (value, decoder) {
      final today = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
      history.addAll(decoder.map(value, (rows) {
        final points = decoder.list(rows, (row) {
          final pair = row as List;
          final day = pair[0] as int;
          final price = (pair[1] as num).toDouble();
          if (pair.length != 2 || day < 0 || day > today || !price.isFinite || price <= 0) {
            throw const FormatException('Invalid price history');
          }
          return (day, price);
        });
        final byDay = <int, double>{};
        for (final point in points) {
          if (byDay.containsKey(point.$1)) decoder.damaged = true;
          byDay[point.$1] = point.$2;
        }
        return [for (final day in byDay.keys.toList()..sort()) (day, byDay[day]!)];
      }));
    });
  }
  // ── Xüsusi modellər ──
  Future<void> addCustom(CatalogItem it) async {
    if (!it.kg.isFinite || it.kg <= 0) throw const FormatException('Çəki sıfırdan böyük olmalıdır.');
    _requestVersions[it.id] = ++_nextVersion;
    custom.removeWhere((e) => e.id == it.id);
    custom.add(it);
    await _saveCustom();
  }

  Future<void> removeCustom(CatalogItem it) async {
    _requestVersions[it.id] = ++_nextVersion;
    custom.removeWhere((e) => e.id == it.id);
    prices.remove(it.id);
    await _saveCustom();
    await _savePrices();
  }

  Future<void> _saveCustom() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('bid_custom_v1', jsonEncode([for (final c in custom) c.toJson()]));
  }

  // ── Satış sürəti + tarixçə ──
  void _record(CatalogItem it, MarketPrice mp) {
    prices[it.id] = mp;
    final now = DateTime.now().millisecondsSinceEpoch;
    final seen = _seen.putIfAbsent(it.id, () => {});
    final cur = mp.observedIds ?? {for (final l in mp.ads) l.uid};
    // Legacy numeric IDs do not identify a source, so never infer disappearance from them.
    final gone = mp.trackingComplete
        ? seen.keys.where((id) => id.contains(':') && !cur.contains(id)).toList() : <String>[];
    final missing = _missingDays.putIfAbsent(it.id, () => {});
    for (final id in gone) {
      final days = (now - seen[id]!) / 86400000;
      if (days >= .05 && days <= 60) missing[id] = days;
      seen.remove(id);
    }
    for (final id in cur) {
      missing.remove(id);
      seen.putIfAbsent(id, () => now);
    }
    while (missing.length > 40) { missing.remove(missing.keys.first); }
    final day = now ~/ 86400000;
    final h = history.putIfAbsent(it.id, () => []);
    if (h.isNotEmpty && h.last.$1 == day) h.removeLast();
    h.add((day, mp.median));
    if (h.length > 90) h.removeRange(0, h.length - 90);
  }

  /// Elanların görünmə müddəti; yoxa çıxmaq satışın təsdiqi deyil.
  (double, int)? sellSpeed(CatalogItem it) {
    final d = _missingDays[it.id]?.values.toList();
    if (d == null || d.length < 3) return null;
    final s = [...d]..sort();
    return (s[s.length ~/ 2], s.length);
  }

  Future<void> _saveTrack() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'bid_track_v1',
        jsonEncode({
          for (final k in _seen.keys) k: {'s': _seen[k], 'd': _soldDays[k] ?? [], 'gone': _missingDays[k] ?? {}}
        }));
    await p.setString(
        'bid_hist_v1',
        jsonEncode({
          for (final e in history.entries) e.key: [for (final x in e.value) [x.$1, x.$2]]
        }));
  }

  bool get isStale => lastRefresh == null || lastRefresh!.isAfter(DateTime.now()) ||
      DateTime.now().difference(lastRefresh!) > const Duration(hours: 12);

  final Map<String, int> _requestVersions = {};
  int _nextVersion = 0;

  Future<void> saveSettings() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('bid_settings_v1', jsonEncode(settings.toJson()));
  }

  Future<void> _savePrices() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('bid_prices_v1', jsonEncode(prices.map((k, v) => MapEntry(k, v.toJson()))));
    if (lastRefresh != null) {
      await p.setString('bid_last', lastRefresh!.toIso8601String());
    }
  }

  /// Bütün kataloqu tap.az-dan yenilə (paralel 4-4). Telefonda ~1-2 dəq.
  Future<int> refreshAll({void Function(int done, int total)? onProgress}) async {
    final versions = {for (final item in catalog) item.id: ++_nextVersion};
    _requestVersions.addAll(versions);
    var ok = 0;
    var done = 0;
    final iphones = catalog.where((e) => e.isIphone).toList();
    final others = catalog.where((e) => !e.isIphone).toList();
    // 1) iPhone-lar: Telefonlar kateqoriyasından son ~600 elan, modelə görə qruplaşdır
    try {
      final ads = <Listing>[];
      var complete = true;
      await Future.wait([
        TapAz.search(onlyPrivate: false, pages: 12, onPartial: (_) => complete = false).then(ads.addAll).catchError((_) { complete = false; }),
        Lalafo.search(pages: 8, onPartial: (_) => complete = false).then(ads.addAll).catchError((_) { complete = false; }),
      ]);
      for (final it in iphones) {
        final mp = _stats(it, ads.where((l) => _iphoneMatch(it, l.title)).toList(), trackingComplete: complete);
        if (mp != null && _requestVersions[it.id] == versions[it.id]) {
          _record(it, mp);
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
          if (mp != null && _requestVersions[it.id] == versions[it.id]) {
            _record(it, mp);
            ok++;
          }
        } catch (_) {}
        done++;
        onProgress?.call(done, catalog.length);
      }));
    }
    if (ok > 0) lastRefresh = DateTime.now();
    await _savePrices();
    await _saveTrack();
    return ok;
  }

  /// Tək model üçün canlı qiymət (2-3 san).
  Future<MarketPrice?> refreshOne(CatalogItem it) async {
    final version = ++_nextVersion;
    _requestVersions[it.id] = version;
    final mp = await fetchPrice(it);
    if (_requestVersions[it.id] != version) return prices[it.id];
    if (mp != null) {
      _record(it, mp);
      await _savePrices();
      await _saveTrack();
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
      nodes { title price updatedAt region path legacyResourceId shop { id } photo { url } }
      pageInfo { endCursor hasNextPage }
    }
  }
}''';

Future<List<Listing>> _search(String keywords, {int pages = 2, int? minPrice}) async {
  final out = <Listing>[];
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
      out.add(Listing(
        source: Source.tapaz,
        id: '${a['legacyResourceId']}',
        title: (a['title'] ?? '') as String,
        price: ((a['price'] ?? 0) as num).round(),
        url: 'https://tap.az${a['path'] ?? ''}',
        isShop: a['shop'] != null,
        city: (a['region'] ?? '') as String,
        updatedAt: DateTime.tryParse((a['updatedAt'] ?? '') as String),
        thumb: a['photo']?['url'] as String?,
      ));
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

MarketPrice? _stats(CatalogItem it, List<Listing> rows, {bool trackingComplete = false}) {
  final observed = {for (final l in rows) if (!it.isIphone || !isPhoneAccessory(l.title)) l.uid};
  final seen = <String>{};
    rows = rows.where((l) => l.price >= it.minPrice &&
        (!it.isIphone || !isPhoneAccessory(l.title)) && seen.add(l.uid)).toList();
  // Şəxsi satıcılar əsasdır; azdırsa mağazaları da qat
  var use = rows.where((l) => !l.isShop).toList();
  if (use.length < 4) use = rows;
  if (use.length < 3) return null;
  final sorted = use.map((l) => l.price).toList()..sort();
  // Kənar qiymətləri at: median-ın 0.55x-dən aşağı və 1.8x-dən yuxarı
  final m0 = _pct(sorted, .5);
  use = use.where((l) => l.price >= m0 * .55 && l.price <= m0 * 1.8).toList()
    ..sort((a, b) => a.price.compareTo(b.price));
  if (use.length < 3) return null;
  final prices = use.map((l) => l.price).toList();
  final median = _pct(prices, .5);
  for (final l in use) {
    l.median = median;
    l.modelKey = it.name;
  }
  return MarketPrice(
    median: median,
    low: _pct(prices, .25),
    count: use.length,
    updated: DateTime.now(),
    ads: use,
    observedIds: observed,
    trackingComplete: trackingComplete,
  );
}

Future<MarketPrice?> fetchPrice(CatalogItem it) async {
  final ads = <Listing>[];
  var complete = true;
  if (it.isIphone) {
    await Future.wait([
      TapAz.search(keywords: it.query, onlyPrivate: false, pages: 3, onPartial: (_) => complete = false).then(ads.addAll).catchError((_) { complete = false; }),
      Lalafo.keywordSearch(it.query, onPartial: (_) => complete = false).then(ads.addAll).catchError((_) { complete = false; }),
    ]);
    return _stats(it, ads.where((l) => _iphoneMatch(it, l.title)).toList(), trackingComplete: complete);
  }
  await Future.wait([
    _search(it.query, minPrice: it.minPrice).then(ads.addAll).catchError((_) { complete = false; }),
    Lalafo.keywordSearch(it.query, onPartial: (_) => complete = false).then(ads.addAll).catchError((_) { complete = false; }),
  ]);
  // lalafo başlıqları uzundur (təsvir də daxil) — yalnız əvvəlini yoxla
  return _stats(
      it,
      ads
          .where((l) => _matches(it, l.title.length > 90 ? l.title.substring(0, 90) : l.title))
          .toList(), trackingComplete: complete);
}

/// Sürətli axtarış: "14 pro 256", "mba m2", "ps5" kimi yazılışları tanıyır.
List<CatalogItem> searchCatalog(String q) {
  final s = q
      .toLowerCase()
      .replaceAllMapped(RegExp(r'(\d{2})\s*pm\b'), (m) => '${m[1]} pro max')
      .replaceAll('promax', 'pro max')
      .replaceAll('pm', 'pro max')
      .replaceAll('mba', 'macbook air')
      .replaceAll('mbp', 'macbook pro')
      .replaceAll('gb', '');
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


/// eBay (və ya istənilən) başlıqdan kataloq modelini tap.
CatalogItem? matchTitle(String title) {
  if (RegExp(r'\b(case only|empty box|box only|for parts|parts only|replica|icloud locked|activation locked|not working|replacement case|controller only)\b', caseSensitive: false).hasMatch(title)) return null;
  final pm = parseModel(title);
  if (pm != null && pm.storage.isNotEmpty) {
    for (final it in catalog) {
      if (it.isIphone && it.name == pm.key) return it;
    }
  }
  CatalogItem? best;
  var bestLen = 0;
  for (final it in catalog) {
    if (it.isIphone) continue;
    final t = ' ${title.toLowerCase()} ';
    var ok = true;
    for (final m in it.must) {
      if (!RegExp(m).hasMatch(t)) {
        ok = false;
        break;
      }
    }
    if (!ok) continue;
    for (final n in it.not) {
      if (RegExp('\\b${RegExp.escape(n)}\\b').hasMatch(t)) ok = false;
    }
    if (ok && it.must.length > bestLen) {
      best = it;
      bestLen = it.must.length;
    }
  }
  return best;
}

/// eBay linkindən başlığı çək (telefonun öz internetiylə).
Future<String?> fetchPageTitle(String url) async {
  try {
    final r = await http.get(Uri.parse(url.trim()), headers: {'user-agent': _ua}).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return null;
    final doc = html_parser.parse(utf8.decode(r.bodyBytes, allowMalformed: true));
    final t = doc.querySelector('meta[property="og:title"]')?.attributes['content'] ?? doc.querySelector('title')?.text;
    return t?.replaceAll(RegExp(r'\s*\|\s*eBay.*$'), '').trim();
  } catch (_) {
    return null;
  }
}
