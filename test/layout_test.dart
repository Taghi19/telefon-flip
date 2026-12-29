import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/main.dart';
import 'package:telefon_flip/search_service.dart';
import 'package:telefon_flip/screens/avto_screen.dart';
import 'package:telefon_flip/screens/bina_screen.dart';
import 'package:telefon_flip/screens/product_screen.dart';
import 'package:telefon_flip/screens/search_screen.dart';
import 'package:telefon_flip/screens/settings_screen.dart';
import 'package:telefon_flip/ui.dart';
import 'package:telefon_flip/screens/collection_hubs.dart';

void main() {
  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.6)]) {
    testWidgets('three hubs preserve feature routes and theme at $width / $scale', (tester) async {
      SharedPreferences.setMockInitialValues({'bid_last': DateTime.now().toIso8601String()});
      FlutterSecureStorage.setMockInitialValues({});
      await Appearance.instance.restore();
      tester.view.physicalSize = Size(width, 812);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(TelefonFlipApp(discoveryLoader: () async => SearchResult([], 0, [])));
      await tester.pumpAndSettle();
      for (final (name, type) in [('Telefon', SearchScreen), ('Avto', AvtoScreen), ('Ev', BinaScreen), ('Digər', ProductScreen)]) {
        final button = find.text(name).first;
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.byType(type), findsOneWidget);
        expect(find.byType(BackButton), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: name);
      }
      await tester.tap(find.byTooltip('İzlədiklərim'));
      await tester.pumpAndSettle();
      expect(find.text('Telefon və digər məhsullar'), findsOneWidget);
      await tester.tap(find.byTooltip('Mənim'));
      await tester.pumpAndSettle();
      for (final name in ['Jurnal', 'Bid', 'Ayarlar']) {
        await tester.scrollUntilVisible(find.text(name), 220, scrollable: find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first);
        final button = find.text(name).first;
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.byType(BackButton), findsOneWidget);
        expect(tester.takeException(), isNull, reason: name);
        if (name == 'Ayarlar') {
          for (final (label, brightness) in [('İşıqlı', Brightness.light), ('Qaranlıq', Brightness.dark)]) {
            final option = find.text(label);
            await tester.ensureVisible(option);
            await tester.pumpAndSettle();
            await tester.tap(option);
            await tester.pumpAndSettle();
            expect(Theme.of(tester.element(find.byType(SettingsScreen))).brightness, brightness);
          }
        }
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}