import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:telefon_flip/market_intel.dart';
import 'package:telefon_flip/ui.dart';
import 'package:telefon_flip/screens/settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  final b = MarketIntel.instance;
  String payload(int minutes) => jsonEncode({
        'updated': DateTime.now()
            .toUtc()
            .subtract(Duration(minutes: minutes))
            .toIso8601String(),
        'models': {
          'demo': {'ask': 1200}
        },
        'listings': {
          'tapaz:1': {
            'drops': [1300, 1200]
          }
        }
      });
  int calls = 0;
  setUp(() {
    b.resetForTesting();
    SharedPreferences.setMockInitialValues({});
    calls = 0;
  });
  Future<void> send(String body, {int code = 200, bool force = true}) =>
      http.runWithClient(
          () => b.load(force: force),
          () => MockClient((r) async {
                calls++;
                return http.Response.bytes(utf8.encode(body), code);
              }));
  test('cache', () async {
    await send(payload(5));
    expect(b.model('demo')?.ask, 1200);
    expect(b.listing('tapaz:1')?.drops, [1300, 1200]);
    await send('{}', force: false);
    expect(calls, 1);
    await send(payload(6));
    expect(calls, 2);
  });
  for (final code in [404, 410, 429, 500, 503, 200]) {
    test('recover $code', () async {
      await send(payload(6));
      await send('not json', code: code);
      expect(b.error, isNotNull);
      expect(b.model('demo')?.ask, 1200);
      expect(b.loading, false);
      await send(payload(3));
      expect(b.error, isNull);
    });
  }
  for (final bad in [
    '{}',
    '{"models":[]}',
    '{"models":{"demo":{"ask":"1200"}}}',
    '{"error":"temporarily unavailable"}'
  ]) {
    test('schema $bad', () async {
      await send(payload(5));
      await send(bad);

      expect(b.model('demo')?.ask, 1200);
      expect(b.error, isNotNull);
    });
  }
  for (final age in [0, 15, 34, 36, 119, 121, 600, -1440, 9999]) {
    testWidgets('status $age', (t) async {
      await send(payload(age == 9999 ? 4 : age));
      if (age == 9999) await send('', code: 503);
      t.view.physicalSize = const Size(390, 3000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
          theme: buildTheme(AppColors.night), home: const SettingsScreen()));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      final states = [
        'İşləyir',
        'Gecikir',
        'Dayanıb',
        'Məlumat yoxdur',
        'Yenilənmədi'
      ].where((s) => find.text(s).evaluate().isNotEmpty).toList();

      expect(states.length, 1);
      if (age == -1440) {
        expect(states.first, 'Yenilənmədi');
      } else if (age == 9999) {
        expect(states.first, 'Yenilənmədi');
        expect(find.textContaining('503'), findsWidgets);
      } else {
        expect(
            states.first,
            age <= 35
                ? 'İşləyir'
                : age <= 120
                    ? 'Gecikir'
                    : 'Dayanıb');
      }
    });
  }
}
