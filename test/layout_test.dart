import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/main.dart';
import 'package:telefon_flip/ui.dart';

void main() {
  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.6)]) {
    testWidgets('all seven tabs and theme switching at width $width, scale $scale', (tester) async {
      SharedPreferences.setMockInitialValues({'bid_last': DateTime.now().toIso8601String()});
      FlutterSecureStorage.setMockInitialValues({});
      await Appearance.instance.restore();
      tester.view.physicalSize = Size(width, 812);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const TelefonFlipApp());
      await tester.pumpAndSettle();
      for (final name in ['Telefon', 'Axtar', 'Avto', 'Bina', 'Bid', 'Jurnal', 'Ayarlar']) {
        final button = find.byTooltip(name).last;
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: name);
      }
      for (final (label, brightness) in [('İşıqlı', Brightness.light), ('Qaranlıq', Brightness.dark)]) {
        final button = find.text(label);
        expect(button.hitTestable(), findsOneWidget);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(Theme.of(tester.element(button)).brightness, brightness);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
