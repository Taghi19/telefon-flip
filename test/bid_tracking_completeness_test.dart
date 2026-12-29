import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/bid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('unsupported TB capacity never falls back to 128 GB', () {
    expect(searchCatalog('iphone 15 pro 1tb'), isEmpty);
    expect(searchCatalog('15pm 256').first.name, 'iPhone 15 Pro Max 256GB');
  });
  test('partial feeds, outliers and returning ads cannot become false sales', () async {
    final item = catalog.firstWhere((e) => e.name == 'iPhone 15 Pro 256GB');
    final firstSeen = DateTime.now().subtract(const Duration(days: 2)).millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({'bid_track_v1': jsonEncode({item.id: {
      's': {for (final source in ['tapaz', 'lalafo']) for (var i = 1; i <= 3; i++) '$source:$i': firstSeen},
      'd': [2,2,2], // Legacy inferred sales remain stored, but are not confirmed sales.
    }})});
    final store = BidStore.instance;
    await store.load();
    expect(store.sellSpeed(item), isNull);
    final prefs = await SharedPreferences.getInstance();
    Map state() => (jsonDecode(prefs.getString('bid_track_v1')!) as Map)[item.id] as Map;
    Map row(int id, int price) => {'id': id, 'legacyResourceId': id, 'title': 'iPhone 15 Pro 256 GB', 'price': price};
    var phase = 0;
    await http.runWithClient(() async {
      for (phase = 0; phase <= 3; phase++) {
        final result = await store.refreshOne(item);
        expect(result, isNotNull, reason: 'phase $phase');
        if (phase == 2) {
          expect((state()['gone'] as Map).length, 3);
          expect(store.sellSpeed(item)?.$2, 3);
        } else {
          expect((state()['s'] as Map).length, 6);
          expect(state()['gone'], isEmpty);
          expect(store.sellSpeed(item), isNull);
        }
        expect(state()['d'], [2,2,2]);
      }
    }, () => MockClient((request) async {
      if (request.method == 'POST' && phase == 0) return http.Response('', 503);
      final rows = [for (var i = 1; i <= 3; i++) row(i, request.method == 'POST' && phase == 1 ? 170 : 1000 + i * 10)];
      final data = request.method == 'POST'
          ? {'data': {'adSearch': {'ads': {'nodes': phase == 2 ? [] : rows}}}}
          : {'items': request.url.queryParameters['page'] == '1' ? rows : []};
      return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
    }));
  });
}
