import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/bid.dart';
import 'package:telefon_flip/screens/bid_screen.dart';
import 'package:telefon_flip/ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('deleted and recreated custom model rejects its previous request', () async {
    SharedPreferences.setMockInitialValues({});
    final store = BidStore.instance;
    final item = CatalogItem.custom(name: 'Nova Test', kg: 1, phone: false);
    await store.addCustom(item);
    final pending = Completer<http.Response>();
    final started = Completer<void>();
    final refresh = http.runWithClient(() => store.refreshOne(item), () => MockClient((_) async {
      if (!started.isCompleted) started.complete();
      return pending.future;
    }));
    await started.future;
    await store.removeCustom(item);
    await store.addCustom(CatalogItem.custom(name: 'Nova Test', kg: 4, phone: false));
    pending.complete(http.Response(jsonEncode({'data': {'adSearch': {'ads': {'nodes': [
      for (var i = 1; i <= 4; i++) {'legacyResourceId': i, 'title': 'Nova Test', 'price': 600 + i * 10}
    ]}}}, 'items': []}), 200));
    await refresh;
    expect(store.prices[item.id], isNull);
    expect(store.custom.singleWhere((e) => e.id == item.id).kg, 4);
  });
  test('failed HTTP page titles cannot select a product', () async {
    for (final status in [404, 503]) {
      expect(await http.runWithClient(() => fetchPageTitle('https://example.com/ad'), () => MockClient((_) async =>
        http.Response('<title>iPhone 15 Pro 256GB</title>', status))), isNull);
    }
  });
  test('metadata attribute order and HTML entities are decoded', () async {
    expect(await http.runWithClient(() => fetchPageTitle('https://example.com/ad'), () => MockClient((_) async =>
      http.Response('<meta content="iPhone &amp; case" property="og:title">', 200))), 'iPhone & case');
  });
  test('unsupported auction conditions do not select a working phone', () {
    for (final suffix in ['CASE ONLY', 'EMPTY BOX', 'FOR PARTS', 'Replica', 'iCloud Locked', 'NOT WORKING']) {
      expect(matchTitle('iPhone 15 Pro 256GB $suffix'), isNull, reason: suffix);
    }
    expect(matchTitle('iPhone 15 Pro 256GB Unlocked'), isNotNull);
  });
  for (final replacement in ['MacBook Air M2', '']) {
    testWidgets('late link leaves edited query "$replacement" unchanged', (t) async {
      SharedPreferences.setMockInitialValues({'bid_last': DateTime.now().toIso8601String()});
      BidStore.instance.lastRefresh = DateTime.now();
      t.view.physicalSize = const Size(500, 2200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final pending = Completer<http.Response>();
      await http.runWithClient(() async {
        await t.pumpWidget(MaterialApp(theme: buildTheme(AppColors.night), home: const BidScreen()));
        await t.pumpAndSettle();
        final field = find.byType(TextField).first;
        await t.enterText(field, 'https://example.com/old');
        await t.pump();
        await t.enterText(field, replacement);
        pending.complete(http.Response('<title>iPhone 15 Pro 256GB</title>', 200));
        await t.pumpAndSettle();
        expect(t.widget<TextField>(field).controller!.text, replacement);
      }, () => MockClient((_) => pending.future));
    });
  }
}
