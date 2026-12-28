import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Isolates malformed entries, including entries inside nested collections.
class StoredDecoder {
  bool damaged = false;

  Map<String, T> map<T>(dynamic value, T Function(dynamic) decode) {
    final result = <String, T>{};
    if (value is! Map<String, dynamic>) {
      damaged = true;
      return result;
    }
    for (final entry in value.entries) {
      try {
        result[entry.key] = decode(entry.value);
      } catch (_) {
        damaged = true;
      }
    }
    return result;
  }

  List<T> list<T>(dynamic value, T Function(dynamic) decode) {
    final result = <T>[];
    if (value is! List) {
      damaged = true;
      return result;
    }
    for (final entry in value) {
      try {
        result.add(decode(entry));
      } catch (_) {
        damaged = true;
      }
    }
    return result;
  }
}

Future<void> recoverStoredValue(SharedPreferences prefs, String key,
    void Function(dynamic value, StoredDecoder decoder) decode) async {
  final source = prefs.getString(key);
  if (source == null) return;
  final decoder = StoredDecoder();
  try {
    decode(jsonDecode(source), decoder);
  } catch (_) {
    decoder.damaged = true;
  }
  if (decoder.damaged && !prefs.containsKey('${key}_recovery')) {
    await prefs.setString('${key}_recovery', source);
  }
}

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
