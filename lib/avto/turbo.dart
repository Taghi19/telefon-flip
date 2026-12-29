/// turbo.az mənbəsi: marka/model kataloqu, axtarış (HTML) və elan detalları.
/// Sorğular birbaşa telefondan gedir — Azərbaycan IP-si ilə.
library;

import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'car_models.dart';

const _base = 'https://turbo.az';
const _ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
const _headers = {'user-agent': _ua, 'accept-language': 'az,en;q=0.8'};

class TurboAz {
  // ───────────── Kataloq ─────────────

  static List<CarMake>? _makes;
  static final _models = <String, List<CarModel>>{};

  static Future<String> _get(String pathOrUrl) async {
    final uri = Uri.parse(pathOrUrl.startsWith('http') ? pathOrUrl : '$_base$pathOrUrl');
    final r = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) throw Exception('turbo.az ${r.statusCode}');
    return utf8.decode(r.bodyBytes);
  }

  /// Bütün markalar (keşlənir)
  static Future<List<CarMake>> makes() async {
    if (_makes != null) return _makes!;
    final p = await SharedPreferences.getInstance();
    final cached = p.getString('turbo_makes_v1');
    if (cached != null) {
      _makes = [
        for (final e in jsonDecode(cached) as List) CarMake('${e[0]}', '${e[1]}'),
      ];
      return _makes!;
    }
    final doc = html.parse(await _get('/autos'));
    final list = <CarMake>[
      for (final o in doc.querySelectorAll('select[name="q[make][]"] option'))
        if ((o.attributes['value'] ?? '').isNotEmpty) CarMake(o.attributes['value']!, o.text.trim()),
    ];
    if (list.isEmpty) throw Exception('turbo.az marka siyahısı oxunmadı');
    _makes = list;
    await p.setString('turbo_makes_v1', jsonEncode([for (final m in list) [m.id, m.name]]));
    return list;
  }

  /// Markanın modelləri (keşlənir). Qrup seçimləri ("A-Class") də daxildir.
  static Future<List<CarModel>> models(String makeId) async {
    if (_models[makeId] != null) return _models[makeId]!;
    final p = await SharedPreferences.getInstance();
    final key = 'turbo_models_v1_$makeId';
    final cached = p.getString(key);
    if (cached != null) {
      return _models[makeId] = [
        for (final e in jsonDecode(cached) as List) CarModel('${e[0]}', '${e[1]}'),
      ];
    }
    final doc = html.parse(await _get('/autos?q%5Bmake%5D%5B%5D=$makeId'));
    final list = <CarModel>[
      for (final o in doc.querySelectorAll('select[name="q[model][]"] option'))
        if ((o.attributes['value'] ?? '').isNotEmpty &&
            (o.attributes['class'] ?? '').split(' ').contains(makeId))
          CarModel(o.attributes['value']!, o.text.trim()),
    ];
    _models[makeId] = list;
    await p.setString(key, jsonEncode([for (final m in list) [m.id, m.name]]));
    return list;
  }

  // ───────────── Axtarış ─────────────

  static String searchPath(CarFilters f, int page) {
    final q = <String>[];
    void add(String k, Object? v) {
      if (v == null || '$v'.isEmpty) return;
      q.add('${Uri.encodeQueryComponent(k)}=${Uri.encodeQueryComponent('$v')}');
    }

    if (f.make != null) add('q[make][]', f.make!.id);
    for (final m in f.modelIds) {
      add('q[model][]', m);
    }
    add('q[year_from]', f.yearFrom);
    add('q[year_to]', f.yearTo);
    add('q[price_from]', f.priceFrom);
    add('q[price_to]', f.priceTo);
    add('q[currency]', 'azn');
    add('q[mileage_to]', f.mileageTo);
    if (f.notCrashed) add('q[crashed]', 0);
    if (f.notPainted) add('q[painted]', 0);
    add('q[sort]', 'date');
    if (page > 1) add('page', page);
    return '/autos?${q.join('&')}';
  }

  /// Bir səhifənin elanları (VIP bölmələri də daxil, təkrarlar atılır)
  static Future<List<CarListing>> searchPage(CarFilters f, int page) async {
    final doc = html.parse(await _get(searchPath(f, page)));
    final out = <CarListing>[];
    final seen = <String>{};
    for (final c in doc.querySelectorAll('.products-i')) {
      final l = _parseCard(c);
      if (l != null && seen.add(l.id)) out.add(l);
    }
    return out;
  }

  static CarListing? _parseCard(dom.Element c) {
    final href = c.querySelector('.products-i__link')?.attributes['href'] ?? '';
    if (!href.startsWith('/autos/')) return null;
    final id = c.attributes['data-ad-id'] ?? RegExp(r'/autos/(\d+)').firstMatch(href)?.group(1);
    if (id == null) return null;

    final priceText = c.querySelector('.products-i__price')?.text.trim() ?? '';
    final price = _aznPrice(priceText) ?? 0;
    if (price == 0) return null;

    final attrs = c.querySelector('.products-i__attributes')?.text ?? '';
    final year = int.tryParse(RegExp(r'\b(19|20)\d{2}\b').firstMatch(attrs)?.group(0) ?? '');
    final engine = double.tryParse((RegExp(r'(\d+(?:[.,]\d+)?)\s*L\b', caseSensitive: false)
        .firstMatch(attrs)?.group(1) ?? '').replaceAll(',', '.'));
    final distance = RegExp(r'(\d[\d\s\u00a0\u202f.,]*)\s*(km|mil)\b', caseSensitive: false).firstMatch(attrs);
    final value = distance == null ? null : _number(distance.group(1)!);
    final km = value == null ? null : (value * (distance!.group(2)!.toLowerCase() == 'mil' ? 1.609344 : 1)).round();

    final dt = c.querySelector('.products-i__datetime')?.text.trim() ?? '';
    final comma = dt.indexOf(',');
    final city = comma > 0 ? dt.substring(0, comma).trim() : '';
    final labels = c.querySelectorAll('.products-i__label').map((e) => e.text.trim()).toList();
    final cls = (c.attributes['class'] ?? '').split(' ');

    return CarListing(
      id: id,
      url: '$_base$href',
      title: c.querySelector('.products-i__name')?.text.trim() ?? '',
      price: price,
      approxPrice: priceText.contains('≈'),
      city: city,
      dateText: comma > 0 ? dt.substring(comma + 1).trim() : dt,
      updatedAt: _parseDate(dt),
      thumb: c.querySelector('.products-i__top img')?.attributes['src'],
      year: year,
      engineL: engine,
      mileageKm: km,
      isSalon: cls.contains('salon') || labels.any((x) => x == 'Salon' || x == 'Rəsmi'),
      toOrder: labels.contains('Sifarişlə') || city == 'Sifarişlə',
      hasVinLabel: labels.contains('VIN'),
    );
  }

  // Read one localized amount, never concatenate separate amounts or units.
  static double? _number(String raw) {
    var text = raw.trim().replaceAll(RegExp(r'[\s\u00a0\u202f]'), '');
    if (!RegExp(r'^\d+(?:[.,]\d+)*$').hasMatch(text)) return null;
    final decimal = RegExp(r'[.,]\d{1,2}$').firstMatch(text);
    if (decimal != null) {
      final whole = text.substring(0, decimal.start);
      if (!RegExp(r'^(?:\d+|\d{1,3}(?:[.,]\d{3})+)$').hasMatch(whole)) return null;
      text = '${whole.replaceAll(RegExp(r'[.,]'), '')}.${text.substring(decimal.start + 1)}';
    } else {
      if (!RegExp(r'^(?:\d+|\d{1,3}(?:[.,]\d{3})+)$').hasMatch(text)) return null;
      text = text.replaceAll(RegExp(r'[.,]'), '');
    }
    final value = double.tryParse(text);
    return value != null && value.isFinite && value <= 1e12 ? value : null;
  }

  static int? _aznPrice(String text) {
    final match = RegExp(r'([+-]?\d[\d\s\u00a0\u202f.,]*)\s*(?:₼|AZN\b)', caseSensitive: false).firstMatch(text);
    if (match == null || match.group(1)!.startsWith('-')) return null;
    final value = _number(match.group(1)!);
    return value != null && value > 0 ? value.round() : null;
  }

  /// "bugün 14:07", "dünən 16:15", "05.12.2026 10:30"
  static DateTime? _parseDate(String s) {
    final now = DateTime.now();
    final hm = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(s);
    final h = int.tryParse(hm?.group(1) ?? '') ?? 0;
    final m = int.tryParse(hm?.group(2) ?? '') ?? 0;
    if (s.contains('bugün')) return DateTime(now.year, now.month, now.day, h, m);
    if (s.contains('dünən')) {
      final y = now.subtract(const Duration(days: 1));
      return DateTime(y.year, y.month, y.day, h, m);
    }
    final d = RegExp(r'(\d{2})\.(\d{2})\.(\d{4})').firstMatch(s);
    if (d != null) {
      return DateTime(int.parse(d.group(3)!), int.parse(d.group(2)!), int.parse(d.group(1)!), h, m);
    }
    return null;
  }

  // ───────────── Detal ─────────────

  static final _fullImg = RegExp(r'https://turbo\.azstatic\.com/uploads/full/[^"\x27\s\\<>&]+');

  static Future<void> loadDetails(CarListing l) async {
    final body = await _get(l.url);
    final doc = html.parse(body);
    if (doc.querySelector('.product-properties__i') == null &&
        doc.querySelector('.product-description__content') == null &&
        doc.querySelector('.product-price__i') == null) {
      throw const FormatException('Elanın detalları oxunmadı');
    }

    l.props = {
      for (final p in doc.querySelectorAll('.product-properties__i'))
        (p.querySelector('.product-properties__i-name')?.text.trim() ?? ''):
            (p.querySelector('.product-properties__i-value')?.text.trim() ?? ''),
    }..remove('');

    l.description = doc.querySelector('.product-description__content')?.text.trim();
    l.vin = doc.querySelector('.product-vin__title .js-copy-text')?.text.trim();
    if (l.vin == null || l.vin!.isEmpty) {
      l.vin = RegExp(r'\b[A-HJ-NPR-Z0-9]{17}\b').firstMatch(l.description ?? '')?.group(0);
    }
    l.extras = doc.querySelectorAll('.product-extras__i').map((e) => e.text.trim()).toList();
    l.labels = doc.querySelectorAll('.product-labels__i').map((e) => e.text.trim()).toList();
    l.owner = doc.querySelector('.product-owner__info-name')?.text.trim();
    for (final s in doc.querySelectorAll('.product-statistics__i-text')) {
      final t = s.text;
      if (t.contains('Baxış')) l.views = int.tryParse(t.replaceAll(RegExp(r'[^\d]'), ''));
    }

    final photos = <String>[];
    for (final m in _fullImg.allMatches(body)) {
      final u = m.group(0)!;
      if (!photos.contains(u)) photos.add(u);
    }
    l.photos = photos;

    // Detal səhifəsindəki qiymət AZN-dirsə, onu götür (kartdakı köhnə ola bilər)
    final p = doc.querySelector('.product-price__i--bold')?.text ?? '';
    final v = _aznPrice(p);
    if (v != null && v > 0) l.price = v;
    l.detailsLoaded = true;
  }
}
