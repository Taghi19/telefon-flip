import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/ui.dart';

void main() {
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
