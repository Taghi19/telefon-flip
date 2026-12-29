import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/price_input.dart';
import 'package:telefon_flip/product_search.dart';
import 'package:telefon_flip/bina/bina.dart';
import 'package:telefon_flip/deep_link.dart';
import 'package:telefon_flip/market_intel.dart';
import 'package:telefon_flip/ui.dart';
import 'package:telefon_flip/screens/product_screen.dart';

http.Response response(Object data) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('price sheet displays validation without applying invalid range',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(500, 2200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(
          theme: buildTheme(AppColors.night), home: const ProductScreen()));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'phone');
      await t.runAsync(() async {
        await t.testTextInput.receiveAction(TextInputAction.search);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pumpAndSettle();
      await t.drag(find.byType(ListView), const Offset(-600, 0));
      await t.pumpAndSettle();
      await t.tap(find.text('Qiymət'));
      await t.pumpAndSettle();
      final fields = find.descendant(
          of: find.byType(BottomSheet), matching: find.byType(TextField));
      await t.enterText(fields.first, '1 200,50');
      await t.tap(find.text('Tətbiq et'));
      await t.pumpAndSettle();
      expect(find.textContaining('Qiyməti tam manatla yaz'), findsOneWidget);
      await t.enterText(fields.first, '1 200');
      await t.enterText(fields.last, '1000');
      await t.tap(find.text('Tətbiq et'));
      await t.pumpAndSettle();
      expect(find.text('Minimum qiymət maksimumdan böyük ola bilməz.'),
          findsOneWidget);
      await t.enterText(fields.last, '2 000');
      await t.tap(find.text('Tətbiq et'));
      await t.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    },
        () => MockClient((_) async => response({
              'data': {
                'adSearch': {
                  'ads': {'nodes': []}
                }
              },
              'items': []
            })));
  });
  test('whole manat ranges preserve separators and reject invalid input', () {
    expect(parsePriceInput('1 200'), 1200);
    expect(parsePriceInput('1\u00a0200'), 1200);
    expect(priceRangeError('', ''), isNull);
    expect(priceRangeError('0', '1200'), isNull);
    for (final bad in [
      '1 200,50',
      '-500',
      '1200.50',
      '1,200',
      'NaN',
      '999999999999999999999999'
    ]) {
      expect(priceRangeError(bad, ''), isNotNull, reason: bad);
    }
    expect(priceRangeError('1900', '1000'), isNotNull);
  });
  test('one malformed Tap row leaves both valid rows', () async {
    final notes = <String>[];
    final rows = [
      {'legacyResourceId': 1, 'title': 'phone', 'price': 900},
      null,
      {'legacyResourceId': 2, 'title': 'phone', 'price': 1000}
    ];
    final result = await http.runWithClient(
        () => ProductSearch.tapaz('phone', pages: 1, onPartial: notes.add),
        () => MockClient((_) async => response({
              'data': {
                'adSearch': {
                  'ads': {'nodes': rows}
                }
              }
            })));
    expect(result.map((e) => e.id), ['1', '2']);
    expect(notes, isNotEmpty);
  });
  test('Bina bad numeric field cannot discard valid rows', () async {
    Map<String, dynamic> row(int id) => {
          'id': id,
          'price': {'total': 125000},
          'area': {'value': 80}
        };
    final rows = [
      row(1),
      {...row(2), 'price': []},
      row(3)
    ];
    final result = await http.runWithClient(
        () => BinaAz.search(BinaFilters(), cursor: 'same'),
        () => MockClient((_) async => response({
              'data': {
                'itemsConnection': {
                  'edges': [
                    for (final r in rows) {'node': r}
                  ],
                  'pageInfo': {'hasNextPage': true, 'endCursor': 'same'}
                }
              }
            })));
    expect(result.items.map((e) => e.id), ['1', '3']);
    expect(result.hasNext, isFalse);
  });
  test('old and empty bot snapshots preserve the latest persisted data',
      () async {
    SharedPreferences.setMockInitialValues({});
    final market = MarketIntel.instance;
    Map<String, dynamic> data(int age, int price) => {
          'updated':
              DateTime.now().subtract(Duration(days: age)).toIso8601String(),
          'models': {
            'm': {'ask': price}
          },
          'listings': {}
        };
    Future<void> send(Object value) => http.runWithClient(
        () => market.load(force: true),
        () => MockClient((_) async => response(value)));
    await send(data(0, 1200));
    final prefs = await SharedPreferences.getInstance(),
        saved = prefs.getString('market_intel_v1');
    await send(data(10, 800));
    expect(market.model('m')?.ask, 1200);
    expect(prefs.getString('market_intel_v1'), saved);
    await send({
      'updated': DateTime.now().toIso8601String(),
      'models': {},
      'listings': {}
    });
    expect(market.model('m')?.ask, 1200);
    expect(prefs.getString('market_intel_v1'), saved);
  });
  testWidgets('locked links wait and duplicate links create one route',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(500, 2200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    DeepLinks.setGateLocked(true);
    int calls = 0;
    final gate = Completer<http.Response>();
    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(
          navigatorKey: appNavigatorKey,
          theme: buildTheme(AppColors.night),
          home: const Scaffold(body: Text('root'))));
      final uri = Uri.parse('telefonflip://elan/lalafo/777');
      DeepLinks.open(uri);
      DeepLinks.open(uri);
      await t.pump(const Duration(seconds: 1));
      expect(calls, 0);
      expect(find.byType(DeepLinkScreen), findsNothing);
      DeepLinks.setGateLocked(false);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(calls, 1);
      DeepLinks.open(uri);
      await t.pump();
      expect(calls, 1);
      gate.complete(http.Response('', 410));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('root'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
        () => MockClient((_) async {
              calls++;
              return gate.future;
            }));
  });
}
