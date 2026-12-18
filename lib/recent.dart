/// Telefon: son baxılan elanlar və müqayisə siyahısı.
library;

import 'dart:convert';
import 'storage_recovery.dart';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class RecentPhones extends ChangeNotifier {
  RecentPhones._();
  static final RecentPhones instance = RecentPhones._();

  static const _key = 'phone_recent_v1';
  static const _max = 40;
  final List<Listing> _items = [];
  bool _loaded = false;

  List<Listing> get items => List.unmodifiable(_items);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final s = (await SharedPreferences.getInstance()).getString(_key);
    if (s != null) {
      try {
        _items.addAll(await readStoredList(await SharedPreferences.getInstance(), _key, Listing.fromJson));
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> add(Listing l) async {
    await load();
    _items.removeWhere((e) => e.uid == l.uid);
    _items.insert(0, l);
    if (_items.length > _max) _items.removeRange(_max, _items.length);
    notifyListeners();
    await _save();
  }

  Future<void> refresh(Listing listing) async {
    await load();
    final index = _items.indexWhere((item) => item.uid == listing.uid);
    if (index < 0) return;
    _items[index] = listing;
    notifyListeners();
    await _save();
  }
  Future<void> clear() async {
    _items.clear();
    notifyListeners();
    await _save();
  }

  Future<void> _save() async => (await SharedPreferences.getInstance())
      .setString(_key, jsonEncode(_items.map((e) => e.toJson()).toList()));
}

/// Müqayisə üçün seçilmiş elanlar (maks 3) — yalnız yaddaşda
class CompareList<T> extends ChangeNotifier {
  CompareList(this.idOf);
  final String Function(T) idOf;
  static const max = 3;
  final List<T> _items = [];

  List<T> get items => List.unmodifiable(_items);
  int get count => _items.length;
  bool contains(T x) => _items.any((e) => idOf(e) == idOf(x));

  /// true = əlavə olundu, false = çıxarıldı, null = dolu idi
  bool? toggle(T x) {
    final i = _items.indexWhere((e) => idOf(e) == idOf(x));
    if (i >= 0) {
      _items.removeAt(i);
      notifyListeners();
      return false;
    }
    if (_items.length >= max) return null;
    _items.add(x);
    notifyListeners();
    return true;
  }

  void refreshFrom(Iterable<T> fresh) {
    if (_items.isEmpty) return;
    final byId = {for (final item in fresh) idOf(item): item};
    var changed = false;
    for (var i = 0; i < _items.length; i++) {
      final key = idOf(_items[i]);
      if (byId.containsKey(key)) {
        _items[i] = byId[key] as T;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void remove(T x) {
    _items.removeWhere((e) => idOf(e) == idOf(x));
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }
}

final phoneCompare = CompareList<Listing>((l) => l.uid);

