/// bina.az mənbəsi: axtarış (saytın öz GraphQL sorğusu), elan detalları (HTML),
/// rayon/metro siyahısı, sevimlilər və son baxılanlar.
/// Sorğular birbaşa telefondan gedir — Azərbaycan IP-si ilə.
library;

import 'dart:convert';
import '../storage_recovery.dart';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../avto/car_models.dart' show fmtNum;

const _base = 'https://bina.az';
const _ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

// ───────────────────────── Modellər ─────────────────────────

enum Deal { sale, rent, daily }

extension DealX on Deal {
  String get label => switch (this) { Deal.sale => 'Satış', Deal.rent => 'Kirayə', Deal.daily => 'Günlük' };
  String get suffix => switch (this) { Deal.sale => '', Deal.rent => '/ay', Deal.daily => '/gün' };
}

const binaCategories = <(String, String)>[
  ('1', 'Mənzil'),
  ('2', 'Yeni tikili'),
  ('3', 'Köhnə tikili'),
  ('5', 'Həyət evi'),
  ('7', 'Ofis'),
  ('10', 'Obyekt'),
  ('9', 'Torpaq'),
  ('8', 'Qaraj'),
];

const binaSorts = <(String, String)>[
  ('BUMPED_AT_DESC', 'Ən təzə'),
  ('PRICE_ASC', 'Ucuz'),
  ('PRICE_DESC', 'Bahalı'),
  ('AREA_DESC', 'Böyük'),
];

class BinaPlace {
  const BinaPlace(this.id, this.name, this.group);
  final String id;
  final String name;

  /// 1 metro, 2 rayon, 3 qəsəbə, 4 nişangah
  final int group;
}

class BinaFilters {
  Deal deal = Deal.sale;
  String categoryId = '1';
  String cityId = '1';
  String cityName = 'Bakı';
  Set<String> locationIds = {};
  Map<String, String> locationNames = {};
  Set<String> roomIds = {};
  int? priceFrom, priceTo, areaFrom, areaTo;
  bool? hasRepair; // null = fərqi yoxdur
  String sort = 'BUMPED_AT_DESC';

  Map<String, dynamic> toGraph() => {
        'cityId': cityId,
        'categoryId': categoryId,
        'leased': deal != Deal.sale,
        if (deal == Deal.daily) 'paidDaily': true,
        if (deal == Deal.rent) 'paidDaily': false,
        if (locationIds.isNotEmpty) 'locationIds': locationIds.toList(),
        if (roomIds.isNotEmpty) 'roomIds': roomIds.toList(),
        if (priceFrom != null) 'priceFrom': priceFrom,
        if (priceTo != null) 'priceTo': priceTo,
        if (areaFrom != null) 'areaFrom': areaFrom,
        if (areaTo != null) 'areaTo': areaTo,
        if (hasRepair != null) 'hasRepair': hasRepair,
      };

  Map<String, dynamic> toJson() => {
        'deal': deal.name,
        'cat': categoryId,
        'city': cityId,
        'cityName': cityName,
        'loc': locationNames,
        'rooms': roomIds.toList(),
        'pf': priceFrom,
        'pt': priceTo,
        'af': areaFrom,
        'at': areaTo,
        'rep': hasRepair,
        'sort': sort,
      };

  static BinaFilters fromJson(Map<String, dynamic> j) {
    final f = BinaFilters();
    f.deal = Deal.values.firstWhere((d) => d.name == j['deal'], orElse: () => Deal.sale);
    f.categoryId = '${j['cat'] ?? '1'}';
    f.cityId = '${j['city'] ?? '1'}';
    f.cityName = '${j['cityName'] ?? 'Bakı'}';
    f.locationNames = {for (final e in ((j['loc'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'};
    f.locationIds = f.locationNames.keys.toSet();
    f.roomIds = {for (final r in (j['rooms'] as List? ?? const [])) '$r'};
    int? n(Object? v) => (v as num?)?.toInt();
    f.priceFrom = n(j['pf']);
    f.priceTo = n(j['pt']);
    f.areaFrom = n(j['af']);
    f.areaTo = n(j['at']);
    f.hasRepair = j['rep'] as bool?;
    f.sort = '${j['sort'] ?? 'BUMPED_AT_DESC'}';
    return f;
  }
}

class HomeListing {
  HomeListing({
    required this.id,
    required this.path,
    required this.price,
    this.currency = 'AZN',
    this.rooms,
    this.area,
    this.areaUnits = 'm²',
    this.floor,
    this.floors,
    this.location = '',
    this.city = '',
    this.isLeased = false,
    this.isPaidDaily = false,
    this.hasRepair = false,
    this.hasBillOfSale = false,
    this.hasMortgage = false,
    this.agency,
    this.residence,
    this.isVipped = false,
    this.updatedAt,
    this.thumb,
  });

  final String id;
  final String path;
  int price;
  String currency;
  int? rooms;
  double? area;
  String areaUnits;
  int? floor, floors;
  String location;
  String city;
  bool isLeased, isPaidDaily, hasRepair, hasBillOfSale, hasMortgage, isVipped;
  /// Agentlik adı (vasitəçi) və ya yaşayış kompleksi adı
  String? agency;
  String? residence;
  DateTime? updatedAt;
  String? thumb;

  /// Dəqiq koordinatlar (elan açılanda yüklənir)
  double? lat, lng;

  // Detallardan
  String? h1;
  String? description;
  String? address;
  String? contactType;
  String? category;
  int? views;
  List<String> photos = [];

  String get url => '$_base$path';

  bool get hasCoords => lat != null && lng != null && lat!.abs() <= 90 && lng!.abs() <= 180;

  /// Google Maps linki: koordinat varsa dəqiq nöqtə, yoxsa ünvanla axtarış.
  String get mapsUrl {
    if (hasCoords) return 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
    final q = [address, location, city.isEmpty ? 'Bakı' : city].where((e) => (e ?? '').trim().isNotEmpty).join(', ');
    return 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}';
  }
  Deal get deal => !isLeased ? Deal.sale : (isPaidDaily ? Deal.daily : Deal.rent);
  String get cur => currency == 'AZN' ? '₼' : currency;
  String get priceText => '${fmtNum(price)} $cur${deal.suffix}';

  String get areaText => area == null ? '' : '${_num(area!)} $areaUnits';

  String get title => [
        if (rooms != null) '$rooms otaqlı',
        if (area != null) '${_num(area!)} $areaUnits',
        if (floor != null && floors != null) '$floor/$floors mərtəbə',
      ].join(' · ');

  String get subtitle => [location, if (city.isNotEmpty && city != 'Bakı') city].where((e) => e.isNotEmpty).join(', ');

  /// 1 m² qiyməti (yalnız satışda mənalıdır)
  int? get perM2 => (deal == Deal.sale && area != null && area! > 0 && const {'m²', 'm2', 'm^2'}.contains(areaUnits.trim().toLowerCase()))
      ? (price / area!).round()
      : null;

  String get dateText {
    final d = updatedAt;
    if (d == null) return '';
    final now = DateTime.now();
    final day = DateTime(d.year, d.month, d.day);
    final today = DateTime(now.year, now.month, now.day);
    final hm = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'bugün $hm';
    if (diff == 1) return 'dünən $hm';
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
  }

  static String _num(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  static HomeListing fromNode(Map<String, dynamic> n) {
    final area = n['area'] as Map?;
    final price = n['price'] as Map?;
    final loc = n['location'] as Map?;
    final city = n['city'] as Map?;
    final company = n['company'] as Map?;
    final preview = n['preview'] as Map?;
    return HomeListing(
      id: '${n['id']}',
      path: '${n['path'] ?? '/items/${n['id']}'}',
      price: (price?['total'] as num?)?.round() ?? 0,
      currency: '${price?['currency'] ?? 'AZN'}',
      rooms: (n['rooms'] as num?)?.toInt(),
      area: (area?['value'] as num?)?.toDouble(),
      areaUnits: '${area?['units'] ?? 'm²'}',
      floor: (n['floor'] as num?)?.toInt(),
      floors: (n['floors'] as num?)?.toInt(),
      location: '${loc?['fullName'] ?? loc?['name'] ?? ''}',
      city: '${city?['name'] ?? ''}',
      isLeased: n['isLeased'] == true,
      isPaidDaily: n['isPaidDaily'] == true,
      hasRepair: n['hasRepair'] == true,
      hasBillOfSale: n['hasBillOfSale'] == true,
      hasMortgage: n['hasMortgage'] == true,
      agency: company?['targetType'] == 'AGENCY' ? '${company!['name'] ?? ''}'.trim() : null,
      residence: company?['targetType'] == 'RESIDENCE' ? '${company!['name'] ?? ''}'.trim() : null,
      isVipped: n['isVipped'] == true,
      updatedAt: DateTime.tryParse('${n['updatedAt']}')?.toLocal(),
      thumb: (preview?['f460x345'] ?? preview?['thumbnail']) as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'path': path,
        'price': price,
        'cur': currency,
        'rooms': rooms,
        'area': area,
        'au': areaUnits,
        'fl': floor,
        'fls': floors,
        'loc': location,
        'city': city,
        'leased': isLeased,
        'daily': isPaidDaily,
        'rep': hasRepair,
        'bos': hasBillOfSale,
        'mort': hasMortgage,
        'ag': agency,
        'res': residence,
        'vip': isVipped,
        'upd': updatedAt?.toIso8601String(),
        'thumb': thumb,
        'lat': lat,
        'lng': lng,
      };

  static HomeListing fromJson(Map<String, dynamic> j) => HomeListing(
        id: '${j['id']}',
        path: '${j['path']}',
        price: (j['price'] as num?)?.toInt() ?? 0,
        currency: '${j['cur'] ?? 'AZN'}',
        rooms: (j['rooms'] as num?)?.toInt(),
        area: (j['area'] as num?)?.toDouble(),
        areaUnits: '${j['au'] ?? 'm²'}',
        floor: (j['fl'] as num?)?.toInt(),
        floors: (j['fls'] as num?)?.toInt(),
        location: '${j['loc'] ?? ''}',
        city: '${j['city'] ?? ''}',
        isLeased: j['leased'] == true,
        isPaidDaily: j['daily'] == true,
        hasRepair: j['rep'] == true,
        hasBillOfSale: j['bos'] == true,
        hasMortgage: j['mort'] == true,
        agency: j['ag'] as String?,
        residence: j['res'] as String?,
        isVipped: j['vip'] == true,
        updatedAt: DateTime.tryParse('${j['upd']}'),
        thumb: j['thumb'] as String?,
      )
        ..lat = (j['lat'] as num?)?.toDouble()
        ..lng = (j['lng'] as num?)?.toDouble();
}

class BinaPage {
  BinaPage(this.items, this.total, this.cursor, this.hasNext);
  final List<HomeListing> items;
  final int total;
  final String? cursor;
  final bool hasNext;
}

// ───────────────────────── API ─────────────────────────

class BinaAz {
  static const _searchQ = r'''
query SearchItems($first: Int, $filter: ItemFilter, $sort: ItemConnectionSort!, $cursor: String) {
  itemsConnection(first: $first, after: $cursor, filter: $filter, sort: $sort) {
    totalCount
    pageInfo { hasNextPage endCursor }
    edges { node {
      id area { value units } isLeased floor floors city { id name } location { id name fullName }
      hasMortgage price { total currency } company { id name targetType } isPaidDaily rooms hasBillOfSale
      hasRepair isVipped updatedAt path preview { thumbnail f460x345 }
    } }
  }
}''';

  static Future<BinaPage> search(BinaFilters f, {String? cursor, int first = 25}) async {
    final r = await http
        .post(
          Uri.parse('$_base/graphql'),
          headers: {
            'content-type': 'application/json',
            'accept': 'application/json',
            'user-agent': _ua,
            'origin': _base,
            'referer': '$_base/',
          },
          body: jsonEncode({
            'operationName': 'SearchItems',
            'query': _searchQ,
            'variables': {
              'first': first,
              'filter': f.toGraph(),
              'sort': f.sort,
              if (cursor != null) 'cursor': cursor,
            },
          }),
        )
        .timeout(const Duration(seconds: 25));
    if (r.statusCode == 429) throw Exception('bina.az: çox sorğu, bir az gözlə');
    if (r.statusCode != 200) throw Exception('bina.az ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final errs = j['errors'] as List?;
    final conn = (j['data'] as Map?)?['itemsConnection'] as Map?;
    if (conn == null) {
      throw Exception('bina.az: ${errs != null && errs.isNotEmpty ? (errs.first as Map)['message'] : 'boş cavab'}');
    }
    final items = <HomeListing>[];
    for (final e in (conn['edges'] as List? ?? const [])) {
      try {
        if (e is! Map || e['node'] is! Map) continue;
        final item = HomeListing.fromNode(Map<String, dynamic>.from(e['node'] as Map));
        if (!RegExp(r'^\d+$').hasMatch(item.id) || item.price <= 0) continue;
        items.add(item);
      } catch (_) {
        continue;
      }
    }
    final pi = conn['pageInfo'] as Map? ?? const {};
    return BinaPage(
      items,
      (conn['totalCount'] as num?)?.toInt() ?? items.length,
      pi['endCursor'] as String?,
      pi['hasNextPage'] == true && pi['endCursor'] is String &&
          (pi['endCursor'] as String).isNotEmpty && pi['endCursor'] != cursor,
    );
  }

  static final _nextData = RegExp(r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>', dotAll: true);

  static Future<Map<String, dynamic>> _apollo(String path) async {
    final r = await http.get(Uri.parse('$_base$path'), headers: {
      'user-agent': _ua,
      'accept': 'text/html,application/xhtml+xml',
      'accept-language': 'az,en;q=0.8',
    }).timeout(const Duration(seconds: 20));
    if (r.statusCode == 404 || r.statusCode == 410) throw Exception('Elan saytdan silinib');
    if (r.statusCode != 200) throw Exception('bina.az ${r.statusCode}');
    final m = _nextData.firstMatch(utf8.decode(r.bodyBytes));
    if (m == null) throw Exception('bina.az səhifəsi oxunmadı');
    final d = jsonDecode(m.group(1)!) as Map<String, dynamic>;
    return Map<String, dynamic>.from((d['props']?['pageProps']?['apolloState'] as Map?) ?? {});
  }

  /// Təsvir, ünvan, şəkillər, baxış sayı
  static Future<void> loadDetails(HomeListing l) async {
    Object? last;
    for (var attempt = 0; attempt < 3; attempt++) {
      if (attempt > 0) await Future.delayed(Duration(milliseconds: 800 * attempt));
      try {
        final st = await _apollo(l.path);
        final it = st['Item:${l.id}'] as Map?;
        if (it == null) throw Exception('elan məlumatı tapılmadı');
        l.h1 = it['h1'] as String?;
        l.description = '${it['description'] ?? ''}'.trim();
        l.address = it['address'] as String?;
        l.contactType = it['contactTypeName'] as String?;
        l.views = (it['views'] as num?)?.toInt();
        final cat = it['category'];
        if (cat is Map && cat['__ref'] != null) {
          l.category = (st['${cat['__ref']}'] as Map?)?['name'] as String?;
        }
        l.photos = [
          for (final p in (it['photos'] as List? ?? const []))
            if (p is Map && (p['f660x496'] ?? p['full']) != null) '${p['f660x496'] ?? p['full']}',
        ];
        final price = it['price'] as Map?;
        final total = (price?['total'] as num?)?.round();
        if (total != null && total > 0) {
          l.price = total;
          if (price?['currency'] is String) l.currency = price!['currency'] as String;
        }
        await _loadCoords(l);
        return;
      } catch (e) {
        last = e;
        if ('$e'.contains('silinib')) rethrow;
      }
    }
    throw last ?? Exception('bina.az detal');
  }

  /// Elanın dəqiq koordinatları (sayt xəritəni ayrıca sorğu ilə yükləyir).
  static Future<void> _loadCoords(HomeListing l) async {
    if (l.hasCoords) return;
    try {
      final r = await http
          .post(
            Uri.parse('$_base/graphql'),
            headers: {
              'content-type': 'application/json',
              'accept': 'application/json',
              'user-agent': _ua,
              'origin': _base,
              'referer': '$_base${l.path}',
            },
            body: jsonEncode({
              'query': r'query ItemCoords($id: ID!) { item(id: $id) { id latitude longitude } }',
              'variables': {'id': l.id},
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) return;
      final it = ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['data'] as Map?)?['item'] as Map?;
      final lat = (it?['latitude'] as num?)?.toDouble();
      final lng = (it?['longitude'] as num?)?.toDouble();
      if (lat != null && lng != null && lat != 0 && lng != 0) {
        l.lat = lat;
        l.lng = lng;
      }
    } catch (_) {
      // Koordinat olmasa ünvanla axtarış işləyir
    }
  }

  // ───── Şəhərlər və rayon/metro (keşlənir) ─────

  static List<(String, String)>? _cities;
  static List<BinaPlace>? _bakuPlaces;

  static Future<void> _loadPlaces() async {
    if (_cities != null && _bakuPlaces != null) return;
    final p = await SharedPreferences.getInstance();
    final cached = p.getString('bina_places_v1');
    if (cached != null) {
      try {
        final j = jsonDecode(cached) as Map<String, dynamic>;
        _cities = [for (final c in j['c'] as List) ('${c[0]}', '${c[1]}')];
        _bakuPlaces = [for (final l in j['l'] as List) BinaPlace('${l[0]}', '${l[1]}', (l[2] as num).toInt())];
        return;
      } catch (_) {}
    }
    final st = await _apollo('/baki/alqi-satqi/menziller');
    final cities = <(String, String)>[];
    final places = <BinaPlace>[];
    for (final v in st.values) {
      if (v is! Map) continue;
      if (v['__typename'] == 'City') cities.add(('${v['id']}', '${v['name']}'));
      if (v['__typename'] == 'Location' && '${v['slug'] ?? ''}'.startsWith('baki/')) {
        places.add(BinaPlace('${v['id']}', '${v['fullName'] ?? v['name']}',
            int.tryParse('${v['locationGroupId']}') ?? 9));
      }
    }
    if (cities.isEmpty) throw Exception('bina.az şəhər siyahısı oxunmadı');
    cities.sort((a, b) => a.$1 == '1' ? -1 : (b.$1 == '1' ? 1 : a.$2.compareTo(b.$2)));
    places.sort((a, b) => a.group != b.group ? a.group.compareTo(b.group) : a.name.compareTo(b.name));
    _cities = cities;
    _bakuPlaces = places;
    await p.setString(
        'bina_places_v1',
        jsonEncode({
          'c': [for (final c in cities) [c.$1, c.$2]],
          'l': [for (final l in places) [l.id, l.name, l.group]],
        }));
  }

  static Future<List<(String, String)>> cities() async {
    await _loadPlaces();
    return _cities!;
  }

  static Future<List<BinaPlace>> bakuPlaces() async {
    await _loadPlaces();
    return _bakuPlaces!;
  }
}

// ───────────────────────── Sevimlilər / son baxılanlar ─────────────────────────

class HomeStore extends ChangeNotifier {
  HomeStore._();
  static final HomeStore instance = HomeStore._();

  static const _favKey = 'home_favorites_v1';
  static const _recentKey = 'home_recent_v1';
  static const _maxRecent = 40;

  final List<HomeListing> _fav = [];
  final Map<String, int> _savedPrice = {};
  final Map<String, String> _savedCurrency = {};
  final Map<String, String> _savedDeal = {};
  final List<HomeListing> _recent = [];
  bool _loaded = false;

  List<HomeListing> get favorites => List.unmodifiable(_fav);
  List<HomeListing> get recent => List.unmodifiable(_recent);
  int? dropOf(HomeListing l) {
    final s = _savedPrice[l.id];
    return s != null && l.price > 0 && l.price < s &&
        _savedCurrency[l.id] == l.currency && _savedDeal[l.id] == l.deal.name ? s - l.price : null;
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    try {
      final f = p.getString(_favKey);
      if (f != null) {
        for (final e in await readStoredList(p, _favKey, (m) {
            HomeListing.fromJson(m['l'] as Map<String, dynamic>);
            if (m['p'] != null && m['p'] is! num) throw const FormatException();
            return m;
          })) {
          final m = e;
          final l = HomeListing.fromJson(m['l'] as Map<String, dynamic>);
          _fav.add(l);
          _savedPrice[l.id] = (m['p'] as num?)?.toInt() ?? l.price;
          _savedCurrency[l.id] = '${m['savedCurrency'] ?? l.currency}';
          _savedDeal[l.id] = '${m['savedDeal'] ?? l.deal.name}';
        }
      }
      final r = p.getString(_recentKey);
      if (r != null) {
        _recent.addAll(await readStoredList(p, _recentKey, HomeListing.fromJson));
      }
    } catch (_) {}
    notifyListeners();
  }

  bool isFavorite(String id) => _fav.any((e) => e.id == id);

  Future<bool> toggleFavorite(HomeListing l) async {
    await load();
    final i = _fav.indexWhere((e) => e.id == l.id);
    final nowSaved = i < 0;
    if (nowSaved) {
      _fav.insert(0, l);
      _savedPrice[l.id] = l.price;
      _savedCurrency[l.id] = l.currency;
      _savedDeal[l.id] = l.deal.name;
    } else {
      _fav.removeAt(i);
      _savedPrice.remove(l.id);
      _savedCurrency.remove(l.id);
      _savedDeal.remove(l.id);
    }
    notifyListeners();
    await _save();
    return nowSaved;
  }

  Future<void> addRecent(HomeListing l) async {
    await load();
    _recent.removeWhere((e) => e.id == l.id);
    _recent.insert(0, l);
    if (_recent.length > _maxRecent) _recent.removeRange(_maxRecent, _recent.length);
    notifyListeners();
    await _save();
  }

  Future<void> clearRecent() async {
    _recent.clear();
    notifyListeners();
    await _save();
  }

  /// Axtarışda eyni elan gələndə sevimlidəki qiyməti yenilə
  Future<void> refreshFrom(List<HomeListing> fresh) async {
    await load();
    final byId = {for (final l in fresh) l.id: l};
    var changed = false;
    for (var i = 0; i < _fav.length; i++) {
      final f = byId[_fav[i].id];
      if (f != null && f.price > 0) {
        final old = _fav[i];
        if (f.deal == old.deal) {
          f.description ??= old.description;
          f.address ??= old.address;
          f.lat ??= old.lat;
          f.lng ??= old.lng;
          if (f.photos.isEmpty) f.photos = List.of(old.photos);
        }
        _fav[i] = f;
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
      await _save();
    }
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _favKey, jsonEncode([for (final l in _fav) {
          'l': l.toJson(), 'p': _savedPrice[l.id] ?? l.price,
          'savedCurrency': _savedCurrency[l.id] ?? l.currency,
          'savedDeal': _savedDeal[l.id] ?? l.deal.name,
        }]));
    await p.setString(_recentKey, jsonEncode(_recent.map((e) => e.toJson()).toList()));
  }
}

String homeShareText(HomeListing l) => [
      l.title.isEmpty ? (l.h1 ?? 'bina.az elanı') : l.title,
      if (l.subtitle.isNotEmpty) l.subtitle,
      l.priceText,
      l.url,
    ].join('\n');
