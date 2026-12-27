import 'dart:convert';
import 'dart:io';

class MarketingStudioLibraryStore {
  final File file;

  MarketingStudioLibraryStore(this.file);

  factory MarketingStudioLibraryStore.defaultStore() {
    return MarketingStudioLibraryStore(
      File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}tmg_studio_library.json',
      ),
    );
  }

  Future<List<String>> load() async {
    try {
      if (!await file.exists()) return [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return [];
      return decoded.map((e) => e.toString()).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<String> items) async {
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(items), flush: true);
  }

  File get _presetFile =>
      File(file.path.replaceAll('tmg_studio_library', 'tmg_studio_presets'));

  Future<Map<String, Map<String, Object>>> loadPresets() async {
    try {
      if (!await _presetFile.exists()) return {};
      final decoded = jsonDecode(await _presetFile.readAsString());
      if (decoded is! Map) return {};
      return decoded.map(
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
    await _presetFile.parent.create(recursive: true);
    await _presetFile.writeAsString(jsonEncode(presets), flush: true);
  }

  Future<List<String>> add(String item) async {
    final items = await load();
    items.insert(0, item);
    await save(items);
    return items;
  }
}
