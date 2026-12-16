import 'dart:convert';
import 'package:telefon_flip/screens/bid_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/ui.dart';
import 'package:telefon_flip/bid.dart';
import 'package:telefon_flip/journal.dart';
import 'package:telefon_flip/screens/journal_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final j = Journal.instance;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    j.deals.clear();
  });

  for (final mode in [
    'empty',
    'zero',
    'negativeBuy',
    'negativeCost',
    'negativeSale',
    'space',
    'zeroSale',
    'badCost',
    'cancel',
    'normal',
    'retry'
  ]) {
    testWidgets(mode, (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      if (mode == 'normal' || mode == 'retry' || mode == 'cancel') {
        final b = BidStore.instance;
        await b.load();
        b.settings = BidSettings();
        b.lastRefresh = DateTime.now();
        for (final it in catalog) {
          b.prices[it.id] = MarketPrice(
              median: 900, low: 800, count: 5, updated: DateTime.now());
        }
        await t.pumpWidget(MaterialApp(
            theme: buildTheme(AppColors.night), home: const BidScreen()));
        await t.pumpAndSettle();
        if (searchCatalog('').isEmpty) {
          await t.enterText(find.byType(TextField).first, 'MacBook Air M1');
          await t.pumpAndSettle();
        }
        Future<void> start() async {
          await tap(find.text('Aldım → Jurnala yaz'));
          await t.enterText(
              find.descendant(
                  of: find.byType(AlertDialog),
                  matching: find.byType(TextField)),
              '100');
        }

        await start();
        if (mode == 'cancel') {
          await tap(find.text('Ləğv et'));
          expect(b.settings.usedThisMonth, 0);
          return;
        }
        await tap(find.text('Davam'));
        expect(find.text('Yeni alış'), findsOneWidget);
        if (mode == 'normal') {
          await tap(find.text('Yadda saxla'));
          print(b.settings.usedThisMonth);
          expect(j.deals.length, 1);
          expect(b.settings.usedThisMonth, 108.77);
          return;
        }
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        final once = b.settings.usedThisMonth;

        expect(j.deals, isEmpty);
        await start();
        await tap(find.text('Davam'));
        await tap(find.text('Yadda saxla'));
        final prefs = await SharedPreferences.getInstance();
        final saved = BidSettings.fromJson(
            jsonDecode(prefs.getString('bid_settings_v1')!));

        expect(j.deals.length, 1);
        expect(once, 0);
        expect(saved.usedThisMonth, closeTo(108.77, .001));
        return;
      }
      await t.pumpWidget(MaterialApp(
          theme: buildTheme(AppColors.night),
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      onPressed: () => openDealSheet(ctx),
                      child: const Text('go'))))));
      await tap(find.text('go'));
      Future<void> fill(int n, String v) async {
        await t.enterText(find.byType(TextField).at(n), v);
        await t.pumpAndSettle();
      }

      await fill(0, mode == 'empty' ? '  ' : 'Demo');
      await fill(
          1,
          mode == 'zero'
              ? '0'
              : mode == 'negativeBuy'
                  ? '-20'
                  : '100');
      await fill(
          2,
          mode == 'negativeCost'
              ? '-30'
              : mode == 'badCost'
                  ? '1..2'
                  : '10');
      await fill(
          3,
          mode == 'negativeSale'
              ? '-20'
              : mode == 'zeroSale'
                  ? '0'
                  : mode == 'space'
                      ? ' 150,50 '
                      : '150');
      await tap(find.text('Yadda saxla'));
      if (mode == 'space') {
        expect(j.totalProfit, 40.5);
      } else if (mode == 'zeroSale') {
        expect(j.totalProfit, -110);
      } else {
        expect(j.deals, isEmpty);
      }
    });
  }
}
