import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/bid.dart';
import 'package:telefon_flip/storage_recovery.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Bid salvages healthy models and nested rows after corrupt entries', () async {
    final today = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
    final item = catalog.first;
    final values = <String, String>{
      'bid_prices_v1': jsonEncode({
        'bad': false,
        'good': {'m': 1000, 'l': 900, 'c': 4, 'u': '2026-01-01', 'a': [false]},
      }),
      'bid_custom_v1': jsonEncode([
        false,
        CatalogItem.custom(name: 'Camera', kg: -1, phone: false).toJson(),
        CatalogItem.custom(name: 'Console', kg: 2, phone: false).toJson(),
      ]),
      'bid_hist_v1': jsonEncode({
        'bad': false,
        'good': [[today, 1100], false, [today - 1, 1000], [today + 1, 1200], [today, 1150]],
        'later': [[today, 500]],
      }),
      'bid_track_v1': jsonEncode({
        'bad': false,
        item.id: {'s': {'bad': false, 'tapaz:1': 1000},
          'd': [false, 2], 'gone': {'bad': false, 'a': 1, 'b': 2, 'c': 3}},
      }),
    };
    SharedPreferences.setMockInitialValues(values);
    final store = BidStore.instance;
    await store.load();
    expect(store.prices.keys, ['good']);
    expect(store.prices['good']!.ads, isEmpty);
    expect(store.custom.map((e) => e.query), ['console']);
    expect(store.history['good'], [(today - 1, 1000.0), (today, 1150.0)]);
    expect(store.history['later'], [(today, 500.0)]);
    expect(store.sellSpeed(item), (2.0, 3));
    final prefs = await SharedPreferences.getInstance();
    for (final entry in values.entries) {
      expect(prefs.getString('${entry.key}_recovery'), entry.value);
      expect(prefs.getString(entry.key), entry.value);
    }
  });

  test('recovery preserves first backup and does not back up healthy data', () async {
    SharedPreferences.setMockInitialValues({'sample': '[1,"bad",2]', 'sample_recovery': 'original', 'healthy': '[1,2]'});
    final prefs = await SharedPreferences.getInstance();
    var recovered = <int>[];
    await recoverStoredValue(prefs, 'sample', (value, decoder) {
      recovered = decoder.list(value, (entry) => entry as int);
    });
    expect(recovered, [1, 2]);
    expect(prefs.getString('sample_recovery'), 'original');
    await recoverStoredValue(prefs, 'healthy', (value, decoder) {
      recovered = decoder.list(value, (entry) => entry as int);
    });
    expect(prefs.containsKey('healthy_recovery'), isFalse);
  });
}
