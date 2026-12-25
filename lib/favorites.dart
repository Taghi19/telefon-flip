/// Saxlanılan (favori) elanlar — telefonun yaddaşında.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'analysis.dart';
import 'recent.dart';

class SavedItem {
  SavedItem({required this.listing, required this.savedAt, required this.savedPrice, this.note = ''});

  final Listing listing;
  final DateTime savedAt;

  /// Saxlananda olan qiymət — sonra qiymət düşübsə göstərmək üçün.
  final int savedPrice;
  String note;

  Map<String, dynamic> toJson() => {
        'listing': listing.toJson(),
        'savedAt': savedAt.toIso8601String(),
        'savedPrice': savedPrice,
        'note': note,
      };

  static SavedItem fromJson(Map<String, dynamic> j) => SavedItem(
        listing: Listing.fromJson(j['listing'] as Map<String, dynamic>),
        savedAt: DateTime.tryParse((j['savedAt'] as String?) ?? '') ?? DateTime.now(),
        savedPrice: (j['savedPrice'] as num?)?.toInt() ?? 0,
        note: (j['note'] as String?) ?? '',
      );
}

class Favorites extends ChangeNotifier {
  Favorites._();
  static final Favorites instance = Favorites._();

  static const _key = 'saved_items_v1';
  final List<SavedItem> _items = [];
  bool _loaded = false;

  List<SavedItem> get items => List.unmodifiable(_items);
  int get count => _items.length;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_key);
    if (s != null) {
      try {
        final list = jsonDecode(s) as List;
        var failed = false;
        for (final row in list) {
          try {
            final saved = SavedItem.fromJson(row as Map<String, dynamic>);
            if (!isSaved(saved.listing)) _items.add(saved);
          } catch (_) {
            failed = true;
          }
        }
        if (failed) await p.setString('${_key}_recovery', s);
      } catch (_) {
        await p.setString('${_key}_recovery', s);
      }
    }
    notifyListeners();
  }

  bool isSaved(Listing l) => _items.any((e) => e.listing.uid == l.uid);

  Future<bool> toggle(Listing l) async {
    final i = _items.indexWhere((e) => e.listing.uid == l.uid);
    final nowSaved = i < 0;
    if (nowSaved) {
      _items.insert(0, SavedItem(listing: l, savedAt: DateTime.now(), savedPrice: l.price));
    } else {
      _items.removeAt(i);
    }
    notifyListeners();
    await _persist();
    return nowSaved;
  }

  Future<void> remove(String uid) async {
    _items.removeWhere((e) => e.listing.uid == uid);
    notifyListeners();
    await _persist();
  }

  Future<void> insertAt(int index, SavedItem item) async {
    if (isSaved(item.listing)) return;
    _items.insert(index.clamp(0, _items.length), item);
    notifyListeners();
    await _persist();
  }

  Future<void> setNote(String uid, String note) async {
    for (final e in _items) {
      if (e.listing.uid == uid) e.note = note;
    }
    notifyListeners();
    await _persist();
  }

  /// Axtarışda eyni elan yenidən gələndə qiyməti yenilə.
  Future<void> refreshFrom(List<Listing> fresh) async {
    await load();
    fresh = fresh.where((l) => l.price > 0).toList();
    phoneCompare.refreshFrom(fresh);
    var changed = false;
    for (var i = 0; i < _items.length; i++) {
      final old = _items[i];
      for (final f in fresh) {
        if (f.uid == old.listing.uid) {
          f.description ??= old.listing.description;
          if (f.photos.isEmpty) f.photos = List.of(old.listing.photos);
          f.sim ??= old.listing.sim;
          f.median ??= old.listing.median;
          f.modelKey ??= old.listing.modelKey;
          final keep = List<String>.from(f.warnings);
          final keepFlags = <String>{...f.redFlags,
            if (f.description == null || f.description!.trim().isEmpty) ...old.listing.redFlags};
          analyzeText(f);
          f.redFlags.addAll(keepFlags.where((flag) => !f.redFlags.contains(flag)));
          f.warnings.addAll(keep.where((w) => !f.warnings.contains(w)));
          scamCheck(f);
          _items[i] = SavedItem(listing: f, savedAt: old.savedAt, savedPrice: old.savedPrice, note: old.note);
          changed = true;
        }
      }
    }
    if (changed) {
      notifyListeners();
      await _persist();
    }
  }

  Future<void> _persist() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(_items.map((e) => e.toJson()).toList()));
  }
}
