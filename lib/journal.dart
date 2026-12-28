/// Alış-satış jurnalı — real qazancı izləmək üçün.
library;

import 'dart:convert';
import 'storage_recovery.dart';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Deal {
  Deal({
    required this.id,
    required this.name,
    required this.buyAzn,
    this.costsAzn = 0,
    this.sellAzn,
    DateTime? boughtAt,
    this.soldAt,
    this.note = '',
  }) : boughtAt = boughtAt ?? DateTime.now();

  final String id;
  String name;

  /// Alış qiyməti (₼) — dollarla alınıbsa məzənnə ilə çevrilmiş
  double buyAzn;

  /// Kargo, gömrük, IMEI, təmir və s. (₼)
  double costsAzn;

  /// Satış qiyməti (₼); null = hələ satılmayıb
  double? sellAzn;
  DateTime boughtAt;
  DateTime? soldAt;
  String note;

  bool get sold => sellAzn != null;
  double get totalCost => buyAzn + costsAzn;
  double? get profit => sellAzn == null ? null : ((sellAzn! - totalCost) * 100).round() / 100;
  int get daysHeld => ((soldAt ?? DateTime.now()).difference(boughtAt).inHours / 24).ceil();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'buy': buyAzn,
        'costs': costsAzn,
        'sell': sellAzn,
        'boughtAt': boughtAt.toIso8601String(),
        'soldAt': soldAt?.toIso8601String(),
        'note': note,
      };

  static Deal fromJson(Map<String, dynamic> j) {
    final bought = DateTime.tryParse(j['boughtAt'] as String? ?? '');
    final sold = DateTime.tryParse(j['soldAt'] as String? ?? '');
    if (bought == null || (j['soldAt'] != null && sold == null) ||
        (sold != null && sold.isBefore(bought))) {
      throw const FormatException('Invalid journal date');
    }
    return Deal(
        id: j['id'] as String,
        name: j['name'] as String,
        buyAzn: (j['buy'] as num).toDouble(),
        costsAzn: (j['costs'] as num?)?.toDouble() ?? 0,
        sellAzn: (j['sell'] as num?)?.toDouble(),
        boughtAt: bought,
        soldAt: sold,
        note: (j['note'] as String?) ?? '',
      );
  }
}

class Journal extends ChangeNotifier {
  Journal._();
  static final Journal instance = Journal._();

  static const _key = 'journal_v1';
  final List<Deal> deals = [];
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_key);
    if (s != null) {
      try {
        final recovered = await readStoredList(p, _key, Deal.fromJson);
        final reserved = recovered.map((deal) => deal.id).toSet();
        final used = <String>{};
        for (final deal in recovered) {
          if (used.add(deal.id)) {
            deals.add(deal);
            continue;
          }
          if (!p.containsKey('${_key}_recovery')) {
            await p.setString('${_key}_recovery', s);
          }
          var suffix = 1;
          var id = '${deal.id}_recovered_$suffix';
          while (reserved.contains(id) || used.contains(id)) {
            id = '${deal.id}_recovered_${++suffix}';
          }
          used.add(id);
          deals.add(Deal.fromJson({...deal.toJson(), 'id': id}));
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> upsert(Deal d) async {
    final i = deals.indexWhere((e) => e.id == d.id);
    if (i < 0) {
      deals.insert(0, d);
    } else {
      deals[i] = d;
    }
    notifyListeners();
    await _save();
  }

  Future<void> remove(String id) async {
    deals.removeWhere((e) => e.id == id);
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode([for (final d in deals) d.toJson()]));
  }

  // ── Statistika ──
  Iterable<Deal> get inStock => deals.where((d) => !d.sold);
  Iterable<Deal> get closed => deals.where((d) => d.sold);

  double get stockValue => inStock.fold(0.0, (a, d) => a + d.totalCost);
  double get totalProfit => closed.fold(0.0, (a, d) => a + d.profit!);

  double profitIn(DateTime month) => closed
      .where((d) => d.soldAt != null && d.soldAt!.year == month.year && d.soldAt!.month == month.month)
      .fold(0.0, (a, d) => a + d.profit!);

  double get roiPct {
    final cost = closed.fold(0.0, (a, d) => a + d.totalCost);
    return cost == 0 ? 0 : totalProfit / cost * 100;
  }

  double get avgDays {
    final c = closed.toList();
    if (c.isEmpty) return 0;
    return c.fold(0, (a, d) => a + d.daysHeld) / c.length;
  }
}
