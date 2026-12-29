import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class MarketingStudioLibraryStore {
  const MarketingStudioLibraryStore();
  factory MarketingStudioLibraryStore.defaultStore() =>
      const MarketingStudioLibraryStore();
  static const _kLib = 'tmg_studio_library';
  static const _kPre = 'tmg_studio_presets';

  Future<List<String>> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kLib);
      if (raw == null) return [];
      final d = jsonDecode(raw);
      return d is List ? d.map((e) => e.toString()).toList() : [];
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<String> items) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kLib, jsonEncode(items));
  }

  Future<Map<String, Map<String, Object>>> loadPresets() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kPre);
      if (raw == null) return {};
      final d = jsonDecode(raw);
      if (d is! Map) return {};
      return d.map(
        (k, v) => MapEntry(
          k.toString(),
          (v as Map).map((a, b) => MapEntry(a.toString(), b as Object)),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> savePresets(Map<String, Map<String, Object>> presets) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kPre, jsonEncode(presets));
  }

  Future<List<String>> add(String item) async {
    final items = await load();
    items.insert(0, item);
    await save(items);
    return items;
  }
}
