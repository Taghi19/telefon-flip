/// Model adının normallaşdırılması, orta qiymətlər və "tələ" filtrləri.
library;

import 'models.dart';

/// Başlanğıc orta qiymətlər (şəxsi satıcılar, AZN, 01.12.2026).
/// Axtarış zamanı real elanlardan median hesablanır, bu cədvəl yalnız
/// kifayət qədər məlumat olmayanda istifadə olunur.
const Map<String, int> seedMedians = {
  'iPhone 13 128GB': 540,
  'iPhone 13 256GB': 600,
  'iPhone 13 Pro 128GB': 600,
  'iPhone 13 Pro 256GB': 650,
  'iPhone 13 Pro Max 128GB': 600,
  'iPhone 13 Pro Max 256GB': 680,
  'iPhone 14 128GB': 690,
  'iPhone 14 256GB': 750,
  'iPhone 14 Plus 128GB': 650,
  'iPhone 14 Pro 128GB': 830,
  'iPhone 14 Pro 256GB': 920,
  'iPhone 14 Pro Max 128GB': 850,
  'iPhone 14 Pro Max 256GB': 900,
  'iPhone 15 128GB': 850,
  'iPhone 15 256GB': 950,
  'iPhone 15 Plus 128GB': 850,
  'iPhone 15 Pro 128GB': 1100,
  'iPhone 15 Pro 256GB': 1200,
  'iPhone 15 Pro Max 256GB': 1230,
  'iPhone 15 Pro Max 512GB': 1400,
  'iPhone 16 128GB': 1200,
  'iPhone 16 256GB': 1300,
  'iPhone 16 Pro 128GB': 1500,
  'iPhone 16 Pro 256GB': 1500,
  'iPhone 16 Pro Max 256GB': 1680,
  'iPhone 16 Pro Max 512GB': 1900,
  'iPhone 17 256GB': 2000,
  'iPhone 17 Pro 256GB': 2100,
  'iPhone 17 Pro 512GB': 2200,
  'iPhone 17 Pro Max 256GB': 2000,
  'iPhone 17 Pro Max 512GB': 2400,
  'iPhone Air 256GB': 1750,
  'iPhone 18 Pro 256GB': 2900,
  'iPhone 18 Pro Max 256GB': 3300,
};

/// Yeni (mağaza) qiymətləri — qiymeti.net, ən ucuz təklif.
const Map<String, int> newPrices = {
  'iPhone 14': 1650,
  'iPhone 15': 1528,
  'iPhone 16': 1799,
  'iPhone 16 Pro': 2649,
  'iPhone 17': 2159,
  'iPhone 17 Pro': 2549,
  'iPhone 17 Pro Max': 2799,
  'iPhone 18 Pro': 2999,
  'iPhone 18 Pro Max': 3549,
};

class ParsedModel {
  ParsedModel(this.generation, this.variant, this.storage);
  final String generation; // '13'..'18' və ya 'Air'
  final String variant; // '', 'Pro', 'Pro Max', 'Plus', 'mini', 'Air'
  final String storage; // '256GB' və ya ''

  String get key {
    if (generation == 'Air') return 'iPhone Air $storage'.trim();
    final v = variant.isEmpty ? '' : ' $variant';
    return 'iPhone $generation$v ${storage}'.trim();
  }

  String get family {
    if (generation == 'Air') return 'iPhone Air';
    return variant.isEmpty ? 'iPhone $generation' : 'iPhone $generation $variant';
  }
}

final _modelRe = RegExp(
    r'i\s?phone\s*(\d{2}|air)\s*(pro\s*max|pro|plus|mini|max|air|e)?',
    caseSensitive: false);
final _storageRe = RegExp(r'(\d{1,4})\s*(gb|tb)', caseSensitive: false);

ParsedModel? parseModel(String title) {
  final t = title.replaceAll(',', ' ')
      .replaceAll(RegExp(r'pro[\s–—-]*max', caseSensitive: false), 'Pro Max')
      .replaceAll(RegExp(r'гб', caseSensitive: false), 'GB')
      .replaceAll(RegExp(r'тб', caseSensitive: false), 'TB');
  final m = _modelRe.firstMatch(t);
  if (m == null) return null;
  var gen = m.group(1)!;
  var variant = (m.group(2) ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (gen.toLowerCase() == 'air') {
    gen = 'Air';
    variant = 'Air';
  } else {
    variant = switch (variant) {
      'pro max' || 'promax' => 'Pro Max',
      'pro' => 'Pro',
      'plus' || 'max' => 'Plus',
      'mini' => 'mini',
      'air' => 'Air',
      'e' => 'e',
      _ => '',
    };
    if (variant == 'Air') gen = 'Air';
  }
  final s = _storageRe.firstMatch(t);
  var storage = s == null ? '' : '${s.group(1)}${s.group(2)!.toUpperCase()}';
  if (storage == '1024GB') storage = '1TB';
  if (storage == '2048GB') storage = '2TB';
  return ParsedModel(gen, variant, storage);
}

// ---------------- Tələ filtrləri ----------------

/// Bu ifadələr müsbətdir, yoxlamadan əvvəl mətndən silinir.
final _clean = RegExp(
  r'(dəyişəni|deyiseni|dəyişən|deyisen|deyişən|dəyisəni|deyseni)\s*(yox|yoxdu|yoxdur)'
  r'|kredit (deyil|deil|yoxdu|yoxdur)'
  r'|heç nə dəyişməyib|hec ne deyismeyib|dəyişməyib|deyismeyib|deyişmeyib'
  r'|təmirdə olmayıb|temirde olmayib|ustada olmayıb|ustada olmayib'
  r'|dəyişilməyib|deyisilmeyib'
  r'|(?:sınıq|siniq|qırıq|qiriq)\s+(?:deyil|deil)'
  r'|(?:çat|cat|xətt|xett|ləkə|leke)(?:lər|ler)?\s+(?:yoxdur|yoxdu|yox)'
  r'|icloud(?:-dan|dan)\s+(?:çıxılıb|cixilib)'
  r'|icloud\s+(?:problemi\s+)?(?:yoxdur|yoxdu|yox)'
  r'|face\s*id\s+yoxlanılıb\s+işləyir',
  caseSensitive: false,
);

/// [ad, regex] — tapılsa elan "qırmızı" sayılır.
final List<(String, RegExp)> _hard = [
  ('Hissə dəyişib', RegExp(r'əvəz|evez|dəyiş|deyiş|deyis|dəyis|dəyş|deyş|deyiw|dəyiw|deiş|deis|deiw')),
  ('Orijinal hissə qoyulub', RegExp(r'(ekran|batare|pil|kamera|arjinal|orijinal|orginal|original)\S*\s+(?!plonka|qoruyucu|zaşit|zasit|steklo|bron|şüşə|suse)(\S+\s+)?qoyulub')),
  ('Funksiya işləmir', RegExp(r'işləmir|islemir|işlemir|iwlemir|isləmir|face ?id (yox|getdi|gedib|işləmir)|face ?id ❌|true ?tone yox')),
  ('Sınıq / çat', RegExp(r'sınıq|siniq|sınıb|sinib|qırıq|qiriq|(^|\s)(çat|cat)(?!d[ıi]r)|çatl|catl|çat var')),
  ('Ekranda xətt/ləkə', RegExp(r'xət|xet|ləkə|leke|böyümür|boyumur')),
  ('iCloud / kilid', RegExp(r'icloud|kilidli|bilinmeyen|unknown part|naməlum')),
  ('Replika', RegExp(r'kopya|replika|dublikat|dubai|dubay')),
  ('Su zədəsi', RegExp(r'suya\s+düşüb|suya\s+dusub|su\s+basıb|su\s+basib')),
  ('Funksiya işləmir', RegExp(r'не\s+работает\s+(?:face\s*id|экран|камера)|(?:face\s*id|экран|камера)\s+не\s+работает')),
  ('Sınıq / çat', RegExp(r'разбит\w*\s+экран|экран\s+разбит')),
  ('Bəyansız / qeydiyyatsız', RegExp(r'bəyan(sız| olunmay| yox| edilməy)|beyan(siz| olunmay| yox| edilmey)|qeydiyyatsız|qeydiyyatsiz|qeydiyyat(ı)? yox|reqstrasiya yox|registrasiya yox|rüsum(u)? ödənməy|rusumu? odenmey')),
  ('Şəbəkə bloklu / kredit', RegExp(r'set(i|ı)? ba(g|ğ)lan|şəbəkə(si)? (yox|bağlı)|s[iı]m ?(lock|blok)|s[iı]m-?kart(a)? (bloklan|bağlı|bagli)|n[öo]mr[əe](si|s[iı]n)? (getmir|götürmür|goturmur)|deaktiv|kredit(dən|den|dedir|dədir|di|dı)|xa?r[iı]?c(də|de) (işlə|isle)|xarice ged')),
  ('ABŞ operator kilidi', RegExp(r'll/a|amerika (modeli|cihaz)|amerka|e ?sim(ler|lər)? ba(g|ğ)lan|t-?mobile|verizon|at&t')),
  ('Zavod deyil / ustada olub', RegExp(r'zavod de(i|y)l|usta(da)? (olub|açıb|acib)|ehtiyat hiss|yığma|yigma')),
];

final List<(String, RegExp)> _soft = [
  ('Kredit qeyd olunub', RegExp(r'kret|kredit')),
  ('Pil 80%-dən aşağı', RegExp(r'\b(?:pil|batareya|battery)(?:\s+(?:sağlamlığı|health|faizi))?\s*[:=-]?\s*%?\s*[0-7]?\d\b(?!\s*(?:ay|il|gün|gun))|\b[0-7]?\d\s*%?\s*pil\b')),
  ('Cızıq var', RegExp(r'(cızıq|ciziq|cizig|cızığ|czg)\w* var')),
  ('Barter istəyir', RegExp(r'barter var|yaln[ıi]z barter')),
  ('eSIM qeyd olunub', RegExp(r'e ?sim')),
];

final _good = RegExp(r'zavod|təmirdə olmay|temirde olmay|açılmay|acilmay|ideal|problemsiz|qutusu var|karobka');

void analyzeText(Listing l) {
  final text = '${l.title} ${l.description ?? ''}'.toLowerCase();
  final low = text.replaceAll(_clean, ' ');
  l.redFlags = [
    for (final (name, re) in _hard)
      if (re.hasMatch(low)) name,
  ];
  l.redFlags = l.redFlags.toSet().toList();
  final sim = (l.sim ?? '').toLowerCase();
  final isAir = l.modelKey?.contains('Air') ?? false;
  if (sim.startsWith('dual esim') && !isAir) {
    l.redFlags.add('Yalnız eSIM (ABŞ modeli)');
  }
  l.warnings = [
    for (final (name, re) in _soft)
      if (re.hasMatch(low) && !(name == 'eSIM qeyd olunub' && isAir)) name,
  ];
  if (l.redFlags.contains('Şəbəkə bloklu / kredit')) {
    l.warnings.remove('Kredit qeyd olunub');
  }
}

bool looksGood(Listing l) => _good.hasMatch((l.description ?? '').toLowerCase()
    .replaceAll(RegExp(r'zavod\s+(?:deyil|deil)'), ' '));

double _median(List<int> xs) {
  final s = [...xs]..sort();
  return s.isEmpty ? 0 : (s[(s.length - 1) ~/ 2] + s[s.length ~/ 2]) / 2;
}

bool isPhoneAccessory(String title) => RegExp(
  r'(?:^|\s)(?:qab[ıi]?|case|çexol|cexol|чехол|kabro|korpus|adapter|kabel|qoruyucu|ekran[ıi]?|displey|ehtiyat hissələri)(?:\s+sat[ıi]l[ıi]r)?\s*$',
  caseSensitive: false,
).hasMatch(title.trim());

/// Bütün elanlara model açarı və orta qiymət yazır.
/// Median yalnız şəxsi satıcıların elanlarından, kifayət qədər məlumat
/// varsa hesablanır (>= 6), yoxdursa başlanğıc cədvəldən götürülür.
void assignMedians(List<Listing> all) {
  final byKey = <String, List<int>>{};
  for (final l in all) {
    final pm = parseModel(l.title);
    l.modelKey = pm?.key;
    if (pm == null || isPhoneAccessory(l.title) || l.isShop || l.price < 150) continue;
    byKey.putIfAbsent(pm.key, () => []).add(l.price);
  }
  for (final l in all) {
    final k = l.modelKey;
    if (k == null) continue;
    final prices = byKey[k] ?? const [];
    final seed = seedMedians[k];
    if (prices.length >= 6) {
      final m = _median(prices);
      l.median = m;
    } else {
      l.median = seed?.toDouble();
    }
  }
}

bool matchesFilters(Listing l, SearchFilters f) {
  final pm = parseModel(l.title);
  if (pm == null || isPhoneAccessory(l.title)) return false;
  if (f.onlyPrivate && l.isShop) return false;
  if (f.minPrice != null && l.price < f.minPrice!) return false;
  if (f.maxPrice != null && l.price > f.maxPrice!) return false;
  if (l.price < 150) return false;
  final genOk = pm.generation == 'Air'
      ? f.generations.contains('17') && f.variants.contains('Air')
      : f.generations.contains(pm.generation) && f.variants.contains(pm.variant);
  if (!genOk) return false;
  if (f.storages.isNotEmpty && !f.storages.contains(pm.storage)) return false;
  if (f.keywords.trim().isNotEmpty) {
    final hay = '${l.title} ${l.description ?? ''}'.toLowerCase();
    for (final w in f.keywords.toLowerCase().split(RegExp(r'\s+'))) {
      if (w.isNotEmpty && !hay.contains(w)) return false;
    }
  }
  if (f.maxAgeHours > 0 && l.updatedAt != null) {
    if (DateTime.now().difference(l.updatedAt!) > Duration(hours: f.maxAgeHours)) {
      return false;
    }
  }
  final d = l.discount;
  if (f.minDiscount > 0 && (d == null || d * 100 + 1e-9 < f.minDiscount)) return false;
  return true;
}


/// Fırıldaq ehtimalı: bazardan çox ucuz + WhatsApp/şablon mətn.
void scamCheck(Listing l) {
  final d = l.discount;
  if (d == null) return;
  final t = '${l.title} ${l.description ?? ''}'.toLowerCase();
  final wa = RegExp(r'whats ?app|vats ?ap|vatsap|watsap|vatsapp|wp-?d[ae]|vatsapda|yalnız yaz|ancaq yaz|zəng etməyin|zeng etmeyin').hasMatch(t);
  const tpl = ['zavod', 'kredit deyil', 'problemi yox', 'prablemi yox', 'ideal', 'heç bir', 'hec bir', 'cızıq belə', 'ciziq bele', 'karobka', 'qutusu var'];
  final tplHits = tpl.where(t.contains).length;
  String? flag;
  if (d >= .5) {
    final pct = d >= .995 && d < 1 ? '99%-dən çox' : '${(d * 100).round()}%';
    flag = 'Fırıldaq ehtimalı: bazardan $pct ucuz';
  } else if (d >= .35 && (wa || tplHits >= 3)) {
    flag = 'Fırıldaq ehtimalı: çox ucuz + ${wa ? 'yalnız WhatsApp' : 'şablon mətn'}';
  }
  if (flag != null && !l.redFlags.any((r) => r.startsWith('Fırıldaq'))) l.redFlags.add(flag);
}
