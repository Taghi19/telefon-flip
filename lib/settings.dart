/// Ayarlar və filtrlərin yadda saxlanması.
library;

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Tətbiqin versiyası (pubspec.yaml ilə eyni saxla).
const kAppVersion = '1.17.1';

class AppSettings {
  static const _secure = FlutterSecureStorage();

  static Future<String?> apiKey() => _secure.read(key: 'claude_api_key');
  static Future<void> setApiKey(String v) =>
      _secure.write(key: 'claude_api_key', value: v.trim());

  static Future<String> model() async {
    final value = (await SharedPreferences.getInstance()).getString('ai_model')?.trim();
    return value == null || value.isEmpty ? 'claude-sonnet-5-5' : value;
  }
  static Future<void> setModel(String v) async =>
      (await SharedPreferences.getInstance()).setString('ai_model', v.trim());

  static Future<int> pages() async =>
      ((await SharedPreferences.getInstance()).getInt('pages') ?? 4).clamp(1, 10);
  static Future<void> setPages(int v) async =>
      (await SharedPreferences.getInstance()).setInt('pages', v.clamp(1, 10));

  static Future<SearchFilters> loadFilters() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('filters');
    if (s == null) return SearchFilters();
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      Set<String> set(String k) => ((j[k] as List?) ?? const []).map((e) => '$e').toSet();
      return SearchFilters(
        sources: j['sources'] == null ? null : set('sources').map((e) => Source.values.byName(e)).toSet(),
        generations: j['generations'] == null ? null : set('generations'),
        variants: j['variants'] == null ? null : set('variants'),
        storages: set('storages'),
        minPrice: j['minPrice'] as int?,
        maxPrice: j['maxPrice'] as int?,
        minDiscount: (j['minDiscount'] as int?) ?? 15,
        onlyPrivate: (j['onlyPrivate'] as bool?) ?? true,
        hideRedFlags: (j['hideRedFlags'] as bool?) ?? true,
        maxAgeHours: (j['maxAgeHours'] as int?) ?? 48,
        keywords: (j['keywords'] as String?) ?? '',
      );
    } catch (_) {
      return SearchFilters();
    }
  }

  static Future<void> saveFilters(SearchFilters f) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'filters',
      jsonEncode({
        'sources': f.sources.map((e) => e.name).toList(),
        'generations': f.generations.toList(),
        'variants': f.variants.toList(),
        'storages': f.storages.toList(),
        'minPrice': f.minPrice,
        'maxPrice': f.maxPrice,
        'minDiscount': f.minDiscount,
        'onlyPrivate': f.onlyPrivate,
        'hideRedFlags': f.hideRedFlags,
        'maxAgeHours': f.maxAgeHours,
        'keywords': f.keywords,
      }),
    );
  }
}
