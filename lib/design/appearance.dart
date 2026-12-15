import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Theme selection has its own key. Updating it never writes the search filters.
class Appearance extends ValueNotifier<ThemeMode> {
  Appearance._() : super(ThemeMode.dark);
  static final instance = Appearance._();
  static const _key = 'theme_mode_v1';

  Future<void> restore() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      value = preferences.getString(_key) == 'light' ? ThemeMode.light : ThemeMode.dark;
    } catch (_) {
      value = ThemeMode.dark;
    }
  }

  Future<bool> select(ThemeMode mode) async {
    if (mode == value) return true;
    final previous = value;
    value = mode;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (await preferences.setString(_key, mode.name)) return true;
    } catch (_) {
      // Keep the visible selection consistent with the saved setting.
    }
    if (value == mode) value = previous;
    return false;
  }
}
