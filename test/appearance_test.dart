import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/ui.dart';
import 'package:telefon_flip/screens/settings_screen.dart';

void main() {
  testWidgets('theme picker updates the current route without losing its state', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await Appearance.instance.restore();
    final controller = TextEditingController(text: 'iPhone 15');
    addTearDown(controller.dispose);
    await tester.pumpWidget(ValueListenableBuilder<ThemeMode>(
      valueListenable: Appearance.instance,
      builder: (context, mode, child) => MaterialApp(
        theme: buildTheme(AppColors.day), darkTheme: buildTheme(AppColors.night),
        themeMode: mode, home: Scaffold(body: Column(children: [
          const ThemeChoice(), TextField(controller: controller),
        ])),
      ),
    ));
    Brightness brightness() => Theme.of(tester.element(find.byType(ThemeChoice))).brightness;
    expect(brightness(), Brightness.dark);
    await tester.tap(find.text('İşıqlı'));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.light);
    expect(find.text('iPhone 15'), findsOneWidget);
    await tester.tap(find.text('Qaranlıq'));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);
    expect(tester.takeException(), isNull);
  });

  test('dark default and persistent selection are isolated from filters', () async {
    SharedPreferences.setMockInitialValues({
      'car_filters_v2': 'car', 'bina_filters_v1': 'home', 'filters': 'phone',
    });
    final appearance = Appearance.instance;
    await appearance.restore();
    expect(appearance.value, ThemeMode.dark);
    expect(await appearance.select(ThemeMode.light), isTrue);
    appearance.value = ThemeMode.dark;
    await appearance.restore();
    expect(appearance.value, ThemeMode.light);
    expect(await appearance.select(ThemeMode.dark), isTrue);
    appearance.value = ThemeMode.light;
    await appearance.restore();
    expect(appearance.value, ThemeMode.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('filters'), 'phone');
    expect(prefs.getString('car_filters_v2'), 'car');
    expect(prefs.getString('bina_filters_v1'), 'home');
  });

  test('body text and action labels have sufficient contrast', () {
    for (final p in [AppColors.night, AppColors.day]) {
      final theme = buildTheme(p);
      expect(theme.brightness, p.dark ? Brightness.dark : Brightness.light);
      void check(Color fg, Color bg) {
        final a = fg.computeLuminance(), b = bg.computeLuminance();
        expect(((a > b ? a : b) + .05) / ((a > b ? b : a) + .05), greaterThanOrEqualTo(4.5));
      }
      for (final color in [p.text, p.muted, p.green, p.orange, p.red]) {
        check(color, p.bg1);
        check(color, p.card);
      }
      check(p.onGreen, p.primary);
    }
  });
}
