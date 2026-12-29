import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/models.dart';
import 'package:telefon_flip/screens/detail_screen.dart';
import 'package:telefon_flip/ui.dart';

void main() {
  for (final (palette, scale) in [(AppColors.day, 1.0), (AppColors.night, 1.0), (AppColors.day, 1.6)]) {
    testWidgets('listing shows verdict and understated prices, dark=${palette.dark}, scale=$scale', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final item = Listing(source: Source.lalafo, id: '42', title: 'iPhone 15 Pro',
        price: 960, isShop: false, url: '', description: 'Telefon')..median = 1200;
      await tester.pumpWidget(MaterialApp(theme: buildTheme(palette),
          home: DetailScreen(listing: item, heroTag: 'test', generic: true)));
      await tester.pumpAndSettle();
      expect(find.text('Sərfəli'), findsOneWidget);
      expect(find.textContaining('Bazardan 20% ucuz'), findsOneWidget);
      expect(find.text('240 ₼'), findsOneWidget);
      expect(tester.widget<Text>(find.text('960 ₼')).style!.fontSize, lessThan(AppFont.title));
      expect(find.text('Satıcıya keç'), findsOneWidget);
      await tester.tap(find.text('Saxla'));
      await tester.pumpAndSettle();
      expect(find.text('Saxlanılıb'), findsOneWidget);
      await tester.tap(find.text('Saxlanılıb'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
