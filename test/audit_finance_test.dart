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

for(final mode in ['base','high','up','down','azn']){    testWidgets(mode, (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      if (true) {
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
              mode=='down'||mode=='high'?'400':'100');
        }

        await start();
await tap(find.text('Davam'));
final input=find.byWidgetPredicate((w)=>w is TextField && w.decoration?.labelText=='Alış qiyməti');
if(mode=='up')await t.enterText(input,'400');
if(mode=='down')await t.enterText(input,'100');
if(mode=='azn'){await tap(find.widgetWithText(GlowChip,'₼').last);await t.enterText(input,'120');}
await t.pumpAndSettle();await tap(find.text('Yadda saxla'));
final d=j.deals.single;
final prefs=await SharedPreferences.getInstance();final saved=BidSettings.fromJson(jsonDecode(prefs.getString('bid_settings_v1')!));
final correct=d.buyAzn/saved.usdAzn+8.77;
print('DEAL $mode buyAZN=${d.buyAzn} costs=${d.costsAzn} used=${saved.usedThisMonth} expected=$correct');
expect(saved.usedThisMonth,closeTo(correct,.01));
}
});}}

