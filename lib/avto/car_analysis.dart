/// Avto: bazar ortası, risk əlamətləri, qiymət tarixçəsi və axtarış.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'car_models.dart';
import 'car_store.dart';
import 'turbo.dart';

// ───────────────────────── Bazar ortası ─────────────────────────

double? _median(List<int> v) {
  if (v.isEmpty) return null;
  final s = [...v]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m].toDouble() : (s[m - 1] + s[m]) / 2;
}

/// Hər elan üçün: eyni ad (marka+model), ±1 il. Yürüş fərqi böyükdürsə
/// qiymət yürüşə görə kobud düzəldilir (hər 10 000 km ≈ 1.5%).
void computeMedians(List<CarListing> all) {
  final byName = <String, List<CarListing>>{};
  for (final l in all) {
    byName.putIfAbsent(l.nameKey, () => []).add(l);
  }
  for (final l in all) {
    final peers = byName[l.nameKey]!
        .where((o) => o.id != l.id && !o.toOrder)
        .where((o) => l.year != null && o.year != null && (o.year! - l.year!).abs() <= 1)
        .toList();
    if (peers.length < 3) {
      l.median = null;
      l.sampleSize = peers.length;
      continue;
    }
    final adjusted = <int>[];
    for (final o in peers) {
      var p = o.price.toDouble();
      if (l.mileageKm != null && o.mileageKm != null) {
        final diff = (o.mileageKm! - l.mileageKm!) / 10000; // o daha çox sürülübsə, l daha bahalı olmalıdır
        p = p * (1 + (diff * 0.015).clamp(-0.25, 0.25));
      }
      adjusted.add(p.round());
    }
    l.median = _median(adjusted);
    l.sampleSize = peers.length;
  }
}

// ───────────────────────── Risk əlamətləri ─────────────────────────

const _redWords = {
  'vurulub': 'Təsvirdə "vurulub"',
  'vuruğu var': 'Təsvirdə "vuruğu var"',
  'qəzalı': 'Təsvirdə "qəzalı"',
  'qezali': 'Təsvirdə "qəzalı"',
  'ehtiyat hissə': 'Ehtiyat hissə üçün satılır',
  'təmir tələb': 'Təmir tələb edir',
  'temir teleb': 'Təmir tələb edir',
  'mühərrik işləmir': 'Mühərrik işləmir',
  'motor işləmir': 'Mühərrik işləmir',
  'motor islemir': 'Mühərrik işləmir',
  'muherrik islemir': 'Mühərrik işləmir',
  'sürətlər qutusu işləmir': 'Sürətlər qutusu işləmir',
  'suretler qutusu islemir': 'Sürətlər qutusu işləmir',
  'airbag açılıb': 'Təhlükəsizlik yastığı açılıb',
  'airbag acilib': 'Təhlükəsizlik yastığı açılıb',
  'suya düşüb': 'Su basmış maşın',
  'suya dusub': 'Su basmış maşın',
  'двигатель не работает': 'Mühərrik işləmir',
  'не работает двигатель': 'Mühərrik işləmir',
  'yanıb': 'Təsvirdə "yanıb"',
  'su basıb': 'Su basmış maşın',
  'sənədsiz': 'Sənədsiz',
  'senedsiz': 'Sənədsiz',
  'həbsdə': 'Həbsdə / qadağada ola bilər',
};

const _warnWords = {
  'rənglənib': 'Rənglənmiş detal var',
  'rənglənmiş': 'Rənglənmiş detal var',
  'rengli': 'Rənglənmiş detal var',
  'rəng dəyib': 'Rənglənmiş detal var',
  'dəyişilib': 'Dəyişdirilmiş detal var',
  'kreditdədir': 'Kreditdədir — borc bağlanmalıdır',
  'kreditdə': 'Kreditdədir — borc bağlanmalıdır',
  'ilkin ödəniş': 'Kredit/ilkin ödəniş təklifi',
  'yürüş real deyil': 'Yürüş real deyil',
  'yürüşü bükülüb': 'Yürüş dəyişdirilib',
  'gömrüksüz': 'Gömrükdən keçməyib',
  'rastamojka': 'Gömrük məsələsi',
};

/// Kart + detal məlumatından risk əlamətləri
void analyzeCar(CarListing l) {
  final red = <String>{};
  final warn = <String>{};

  final cond = (l.condition ?? '').toLowerCase();
  if (cond.contains('vuruğu var') || cond.contains('vurulub')) red.add('turbo.az: vuruğu var');
  if (cond.contains('rənglənib')) warn.add('turbo.az: rənglənib');
  if (cond.contains('ehtiyat')) red.add('turbo.az: ehtiyat hissə üçün');

  final market = (l.market ?? '').toLowerCase();
  if (market.contains('amerika')) {
    warn.add('ABŞ bazarı — auksiondan (qəzalı) gəlmə ehtimalı yüksəkdir, VIN-i yoxla');
  } else if (market.contains('koreya')) {
    warn.add('Koreya bazarı — VIN tarixçəsini yoxla');
  }

  final text = '${l.title} ${l.description ?? ''}'.toLowerCase()
      .replaceAll(RegExp(r'(qəzalı|qezali|kreditdə|kreditde|vurulub|rənglənib|sənədsiz|su basıb|gömrüksüz|gomruksuz)\s+(deyil|deyiləm|deil|yoxdur)'), ' ');
  _redWords.forEach((k, v) {
    if (RegExp('(^|[^a-zəöüğıçşа-яё])${RegExp.escape(k)}').hasMatch(text)) red.add(v);
  });
  _warnWords.forEach((k, v) {
    if (text.contains(k)) warn.add(v);
  });
  if (l.labels.contains('Kredit')) warn.add('Kreditlə satılır (salon/bank şərtləri)');
  if (l.toOrder) warn.add('Sifarişlə — maşın hələ Azərbaycanda deyil');
  if (l.mileageKm != null && l.year != null) {
    final age = DateTime.now().year - l.year! + 1;
    final perYear = l.mileageKm! / age;
    if (age >= 5 && perYear < 5000) warn.add('Yürüş ilinə görə çox azdır (${perYear.round()} km/il) — bükülmüş ola bilər');
  }
  final d = l.discount;
  if (d != null && d > 0.35) {
    final pct = d >= .995 && d < 1 ? '99%-dən çox' : '${(d * 100).round()}%';
    warn.add('Bazardan $pct ucuz — çox ucuzdur, səbəbini soruş');
  }

  l.redFlags = red.toList();
  l.warnings = warn.toList();
}

// ───────────────────────── Qiymət tarixçəsi ─────────────────────────

/// id → [[gün, qiymət], ...] — hər axtarışda yenilənir
class CarPriceHistory {
  CarPriceHistory._();
  static final instance = CarPriceHistory._();
  static const _key = 'car_prices_v1';
  static const _max = 4000;

  Map<String, List<List<int>>> _data = {};
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final s = (await SharedPreferences.getInstance()).getString(_key);
    if (s == null) return;
    try {
      final decoded = jsonDecode(s) as Map;
      for (final entry in decoded.entries) {
        final rows = <List<int>>[];
        if (entry.value is List) {
          for (final row in entry.value as List) {
            if (row is List && row.length >= 2 &&
                row[0] is int && row[1] is int && row[1] > 0 &&
                row[0] <= _day(DateTime.now())) {
              rows.add([row[0] as int, row[1] as int]);
            }
          }
        }
        rows.sort((a, b) => a[0].compareTo(b[0]));
        if (rows.isNotEmpty) _data['${entry.key}'] = rows;
      }
      final prefs = await SharedPreferences.getInstance();
      if (!prefs.containsKey('${_key}_recovery')) {
        await prefs.setString('${_key}_recovery', s);
      }    } catch (_) {}
  }

  static int _day(DateTime t) => t.millisecondsSinceEpoch ~/ 86400000;

  List<List<int>> of(String id) => _data[id] ?? const [];

  bool get isEmpty => _data.isEmpty;

  /// Yeni qiyməti yazır və elanın previousPrice/firstSeen sahələrini doldurur
  void record(CarListing l) {
    final today = _day(DateTime.now());
    final h = _data.putIfAbsent(l.id, () => []);
    if (h.isEmpty || h.last[1] != l.price) h.add([today, l.price]);
    final maxPrev = h.take(h.length - 1).fold<int>(0, (m, e) => e[1] > m ? e[1] : m);
    l.previousPrice = h.length > 1 ? h[h.length - 2][1] : null;
    l.peakPrice = maxPrev > l.price ? maxPrev : l.price;
    l.firstSeen = DateTime.fromMillisecondsSinceEpoch(h.first[0] * 86400000);
  }

  Future<void> save() async {
    _data.removeWhere((_, rows) => rows.isEmpty);
    if (_data.length > _max) {
      final keys = _data.keys.toList()
        ..sort((a, b) => _data[a]!.last[0].compareTo(_data[b]!.last[0]));
      for (final k in keys.take(_data.length - _max)) {
        _data.remove(k);
      }
    }
    await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(_data));
  }
}

// ───────────────────────── Axtarış ─────────────────────────

Future<CarSearchResult> searchCars(CarFilters f, {void Function(String)? onProgress}) async {
  final all = <String, CarListing>{};
  final errors = <String>[];
  for (var p = 1; p <= f.pages; p++) {
    onProgress?.call('turbo.az: səhifə $p/${f.pages}');
    try {
      final page = await TurboAz.searchPage(f, p);
      if (page.isEmpty) break;
      final before = all.length;
      for (final l in page) {
        all.putIfAbsent(l.id, () => l);
      }
      if (all.length == before) break; // yeni elan gəlmir — son səhifə
    } catch (e) {
      errors.add('Səhifə $p: ${'$e'.replaceFirst('Exception: ', '')}');
      break;
    }
  }

  final list = all.values.toList();
  onProgress?.call('Bazar ortası hesablanır...');
  computeMedians(list);
  final hist = CarPriceHistory.instance;
  await hist.load();
  final firstEver = hist.isEmpty; // ilk axtarışda hamısı "yeni" olmasın
  for (final l in list) {
    l.isNew = !firstEver && hist.of(l.id).isEmpty;
    hist.record(l);
    analyzeCar(l);
  }
  await hist.save();

  final filtered = list.where((l) {
    if (f.onlyPrivate && l.isSalon) return false;
    if (f.hideToOrder && l.toOrder) return false;
    if (f.minDiscount > 0) {
      final d = l.discount;
      // Bazar ortası bilinmədən faiz endirimini təsdiqləmək mümkün deyil.
      if (d == null) return false;
      if (d * 100 + 1e-9 < f.minDiscount) return false;
    }
    return true;
  }).toList();
  // Ucuzluq filtri varsa ən ucuzdan, yoxsa turbo.az-ın sırası (ən təzə yuxarıda)
  if (f.minDiscount > 0) filtered.sort((a, b) => (b.discount ?? -1).compareTo(a.discount ?? -1));
  await CarStore.instance.refreshFrom(list);

  return CarSearchResult(filtered, list.length, errors, sourceOrder: list.map((l) => l.id).toList());
}
