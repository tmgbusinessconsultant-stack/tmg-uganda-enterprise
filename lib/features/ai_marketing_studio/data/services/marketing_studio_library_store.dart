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

  Future<List<String>> add(String item) async {
    final items = await load();
    items.insert(0, item);
    await save(items);
    return items;
  }
}
