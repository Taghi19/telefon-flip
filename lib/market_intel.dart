/// Bazar kəşfiyyatı: bots/market_bot.py-in GitHub-a yazdığı market.json-u oxuyur.
/// Real satış qiyməti, satılma sürəti, elan tarixçəsi, şəkil izi, satıcı siqnalları.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ModelMarket {
  ModelMarket(this.j);
  final Map<String, dynamic> j;

  int get active => (j['n'] as num?)?.toInt() ?? 0;

  /// Aktiv elanların ortası (şəxsi satıcılar)
  int? get ask => (j['ask'] as num?)?.toInt();

  /// Yox olan (satılan/silinən) elanların son qiyməti — ortası
  int? get sold => (j['sold'] as num?)?.toInt();
  int get soldN => (j['sold_n'] as num?)?.toInt() ?? 0;

  /// Orta satılma müddəti (gün)
  double? get days => (j['days'] as num?)?.toDouble();

  /// Bazardan ≥12% ucuz çıxan elanların yox olma müddəti (saat)
  double? get fastHours => (j['fast_h'] as num?)?.toDouble();
  int get fastN => (j['fast_n'] as num?)?.toInt() ?? 0;
}

class ListingIntel {
  ListingIntel(this.j);
  final Map<String, dynamic> j;

  /// Bot gördüyündən bəri neçə gündür satılır
  double? get days => (j['days'] as num?)?.toDouble();

  /// Qiymət tarixçəsi (sonuncu = indiki), yalnız endirim olubsa
  List<int> get drops => [for (final x in (j['drops'] as List? ?? const [])) (x as num).toInt()];

  /// Satıcının aktiv iPhone elanlarının sayı (≥3 olanda)
  int get sellerAds => (j['seller_n'] as num?)?.toInt() ?? 0;

  /// Eyni telefon əvvəl neçə dəfə yerləşdirilib və o vaxtkı qiymətlər
  int get relist => (j['relist'] as num?)?.toInt() ?? 0;
  List<int> get relistPrices => [for (final x in (j['relist_prices'] as List? ?? const [])) (x as num).toInt()];

  /// Şəkillər başqa (fərqli model/satıcı) neçə elanda da var
  int get dup => (j['dup'] as num?)?.toInt() ?? 0;
}

class MarketIntel extends ChangeNotifier {
  MarketIntel._();
  static final MarketIntel instance = MarketIntel._();

  @visibleForTesting
  void resetForTesting() {
    assert(!_loading && _flight == null);
    _data = const {};
    _fetched = null;
    error = null;
  }

  static const url = 'https://raw.githubusercontent.com/Taghi19/telefon-flip/data/market.json';
  static const _key = 'market_intel_v1';
  static const _ttl = Duration(minutes: 10);

  Map<String, dynamic> _data = const {};
  DateTime? _fetched;
  bool _loading = false;
  String? error;

  bool get hasData => _data.isNotEmpty;
  DateTime? get updated => DateTime.tryParse('${_data['updated'] ?? ''}')?.toLocal();
  DateTime? get since => DateTime.tryParse('${_data['since'] ?? ''}')?.toLocal();
  bool get bootstrapped => _data['bootstrapped'] == true;
  bool get loading => _loading;
  DateTime? get fetched => _fetched;
  int get modelCount => (_data['models'] as Map?)?.length ?? 0;
  int get signalCount => (_data['listings'] as Map?)?.length ?? 0;

  ModelMarket? model(String? key) {
    if (key == null) return null;
    final m = (_data['models'] as Map?)?[key];
    return m is Map<String, dynamic> ? ModelMarket(m) : null;
  }

  ListingIntel? listing(String uid) {
    final m = (_data['listings'] as Map?)?[uid];
    return m is Map<String, dynamic> ? ListingIntel(m) : null;
  }

  Map<String, dynamic> _validated(String raw) {
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic> || data['models'] is! Map || data['listings'] is! Map) {
      throw const FormatException('Bazar məlumatı natamamdır');
    }
    final time = DateTime.tryParse('${data['updated']}');
    if (time == null || time.isAfter(DateTime.now().add(const Duration(minutes: 5)))) {
      throw const FormatException('Yenilənmə vaxtı yanlışdır');
    }
    for (final group in ['models', 'listings']) {
      for (final row in (data[group] as Map).values) {
        if (row is! Map) throw const FormatException();
        for (final k in const ['n','ask','sold','sold_n','days','fast_h','fast_n','seller_n','relist','dup']) {
          final value = row[k];
          if (value != null && (value is! num || !value.isFinite || value < 0)) throw const FormatException();
        }
        for (final key in const ['drops','relist_prices']) {
          final list = row[key];
          if (list != null && (list is! List || list.any((x) => x is! num || !x.isFinite || x < 0))) {
            throw const FormatException();
          }
        }
      }
    }
    return data;
  }

  /// Keşdən dərhal yüklə, köhnədirsə arxada yenilə.
  Future<void>? _flight;
  Future<void> load({bool force = false}) =>
      _flight ??= _load(force: force).whenComplete(() => _flight = null);

  Future<void> _load({bool force = false}) async {
    if (_data.isEmpty) {
      final s = (await SharedPreferences.getInstance()).getString(_key);
      if (s != null) {
        try {
          _data = _validated(s);
          notifyListeners();
        } catch (_) {}
      }
    }
    if (_loading) return;
    if (!force && _fetched != null && DateTime.now().difference(_fetched!) < _ttl) return;
    _loading = true;
    try {
      final r = await http
          .get(Uri.parse('$url?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}'))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        final body = utf8.decode(r.bodyBytes);
        final incoming = _validated(body);
        final incomingTime = DateTime.parse('${incoming['updated']}');
        if (updated != null && incomingTime.isBefore(updated!)) {
          throw const FormatException('Köhnə bazar məlumatı');
        }
        if ((modelCount > 0 || signalCount > 0) &&
            (incoming['models'] as Map).isEmpty && (incoming['listings'] as Map).isEmpty) {
          throw const FormatException('Boş bazar məlumatı');
        }
        _data = incoming;
        _fetched = DateTime.now();
        error = null;
        await (await SharedPreferences.getInstance()).setString(_key, body);
      } else if (r.statusCode == 404) {
        error = 'Bot hələ məlumat dərc etməyib';
      } else {
        error = 'Server xətası (${r.statusCode})';
      }
    } catch (e) {
      error = 'Bazar məlumatı yüklənmədi';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }
}
