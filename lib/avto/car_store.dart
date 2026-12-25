/// Avto: sevimli maşınlar və son baxılan elanlar — telefonun yaddaşında.
library;

import 'dart:convert';
import '../storage_recovery.dart';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../recent.dart';
import 'car_models.dart';

class SavedCar {
  SavedCar({required this.car, required this.savedAt, required this.savedPrice});
  final CarListing car;
  final DateTime savedAt;

  /// Saxlananda olan qiymət — sonra endirilibsə göstərmək üçün
  final int savedPrice;

  int? get drop => car.price < savedPrice ? savedPrice - car.price : null;

  Map<String, dynamic> toJson() =>
      {'car': car.toJson(), 'at': savedAt.toIso8601String(), 'price': savedPrice};

  static SavedCar fromJson(Map<String, dynamic> j) => SavedCar(
        car: CarListing.fromJson(j['car'] as Map<String, dynamic>),
        savedAt: DateTime.tryParse('${j['at']}') ?? DateTime.now(),
        savedPrice: (j['price'] as num?)?.toInt() ?? 0,
      );
}

class CarStore extends ChangeNotifier {
  CarStore._();
  static final CarStore instance = CarStore._();

  static const _favKey = 'car_favorites_v1';
  static const _recentKey = 'car_recent_v1';
  static const _maxRecent = 40;

  final List<SavedCar> _fav = [];
  final List<CarListing> _recent = [];
  bool _loaded = false;

  List<SavedCar> get favorites => List.unmodifiable(_fav);
  List<CarListing> get recent => List.unmodifiable(_recent);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    try {
      final f = p.getString(_favKey);
      if (f != null) {
        _fav.addAll(await readStoredList(p, _favKey, SavedCar.fromJson));
      }
      final r = p.getString(_recentKey);
      if (r != null) {
        _recent.addAll(await readStoredList(p, _recentKey, CarListing.fromJson));
      }
    } catch (_) {}
    notifyListeners();
  }

  bool isFavorite(String id) => _fav.any((e) => e.car.id == id);

  Future<bool> toggleFavorite(CarListing l) async {
    await load();
    final i = _fav.indexWhere((e) => e.car.id == l.id);
    final nowSaved = i < 0;
    if (nowSaved) {
      _fav.insert(0, SavedCar(car: l, savedAt: DateTime.now(), savedPrice: l.price));
    } else {
      _fav.removeAt(i);
    }
    notifyListeners();
    await _save();
    return nowSaved;
  }

  Future<void> addRecent(CarListing l) async {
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

  /// Axtarışda eyni elan yenidən gələndə sevimlidəki qiyməti yenilə
  Future<void> refreshFrom(List<CarListing> fresh) async {
    carCompare.refreshFrom(fresh);
    await load();
    final byId = {for (final l in fresh) l.id: l};
    var changed = false;
    for (var i = 0; i < _fav.length; i++) {
      final f = byId[_fav[i].car.id];
      if (f != null) {
          _keepKnownDetails(f, _fav[i].car);
        _fav[i] = SavedCar(car: f, savedAt: _fav[i].savedAt, savedPrice: _fav[i].savedPrice);
        changed = true;
      }
    }
    for (var i = 0; i < _recent.length; i++) {
      final freshItem = byId[_recent[i].id];
      if (freshItem != null) {
          _keepKnownDetails(freshItem, _recent[i]);
        _recent[i] = freshItem;
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
      await _save();
    }
  }

  void _keepKnownDetails(CarListing fresh, CarListing old) {
    if (fresh.detailsLoaded) return;
    fresh.description ??= old.description;
    fresh.vin ??= old.vin;
    if (fresh.props.isEmpty) fresh.props = Map.of(old.props);
    if (fresh.photos.isEmpty) fresh.photos = List.of(old.photos);
    fresh.redFlags = {...old.redFlags, ...fresh.redFlags}.toList();
    fresh.warnings = {...old.warnings, ...fresh.warnings}.toList();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_favKey, jsonEncode(_fav.map((e) => e.toJson()).toList()));
    await p.setString(_recentKey, jsonEncode(_recent.map((e) => e.toJson()).toList()));
  }
}

/// Paylaşmaq üçün mətn
String carShareText(CarListing l) => [
      l.title,
      if (l.subtitle.isNotEmpty) l.subtitle,
      '${l.approxPrice ? '≈ ' : ''}${fmtNum(l.price)} ₼${l.city.isNotEmpty ? ' · ${l.city}' : ''}',
      l.url,
    ].join('\n');

/// Müqayisə üçün seçilmiş maşınlar (maks 3)
final carCompare = CompareList<CarListing>((l) => l.id);
