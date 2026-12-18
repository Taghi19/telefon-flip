import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

Future<List<T>> readStoredList<T>(
  SharedPreferences prefs, String key,
  T Function(Map<String, dynamic>) decode,
) async {
  final source = prefs.getString(key);
  if (source == null) return [];
  final result = <T>[];
  var damaged = false;
  try {
    for (final row in jsonDecode(source) as List) {
      try {
        result.add(decode(row as Map<String, dynamic>));
      } catch (_) {
        damaged = true;
      }
    }
  } catch (_) {
    damaged = true;
  }
  if (damaged && !prefs.containsKey('${key}_recovery')) {
    await prefs.setString('${key}_recovery', source);
  }
  return result;
}
