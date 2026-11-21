import 'package:hive_flutter/hive_flutter.dart';
import '../../models/ai_history_item.dart';

class AiDocumentHistoryService {
  static const String boxName = 'ai_documents';
  static final List<String> _recentEvents = [];

  static List<String> get recentEvents => List.unmodifiable(_recentEvents);

  static void logEvent(String label) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    _recentEvents.insert(0, '$label — Today $hh:$mm');
    if (_recentEvents.length > 10) _recentEvents.removeLast();
  }

  static Future<Box<AiHistoryItem>> _ensureBox() async {
    if (!Hive.isAdapterRegistered(40)) {
      Hive.registerAdapter(AiHistoryItemAdapter());
    }
    if (Hive.isBoxOpen(boxName)) {
      return Hive.box<AiHistoryItem>(boxName);
    }
    return Hive.openBox<AiHistoryItem>(boxName);
  }

  static Future<AiHistoryItem> save({
    required String toolSlug,
    required String toolTitle,
    required String output,
    required String prompt,
    required bool usedLiveGemini,
    String currencyCode = 'USD',
  }) async {
    final box = await _ensureBox();
    final id = 'doc_${DateTime.now().microsecondsSinceEpoch}';
    final item = AiHistoryItem(
      id: id,
      toolSlug: toolSlug,
      toolTitle: toolTitle,
      output: output,
      prompt: prompt,
      usedLiveGemini: usedLiveGemini,
      favourite: false,
      createdAt: DateTime.now(),
      currencyCode: currencyCode,
    );
    await box.put(id, item);
    logEvent('$toolTitle Generated');
    return item;
  }

  static Future<List<AiHistoryItem>> all() async {
    final box = await _ensureBox();
    final items = box.values.toList();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  static Future<void> delete(String id) async {
    final box = await _ensureBox();
    await box.delete(id);
  }

  static Future<AiHistoryItem> toggleFavourite(AiHistoryItem item) async {
    final box = await _ensureBox();
    final updated = item.copyWith(favourite: !item.favourite);
    await box.put(updated.id, updated);
    return updated;
  }

  static Future<AiHistoryItem> rename(AiHistoryItem item, String newTitle) async {
    final clean = newTitle.trim();
    if (clean.isEmpty) return item;
    final box = await _ensureBox();
    final updated = item.copyWith(toolTitle: clean);
    await box.put(updated.id, updated);
    return updated;
  }

  static Future<AiHistoryItem> duplicate(AiHistoryItem item) async {
    final box = await _ensureBox();
    final newId = 'doc_${DateTime.now().microsecondsSinceEpoch}';
    final copy = item.copyWith(
      id: newId,
      toolTitle: '${item.toolTitle} (Copy)',
      createdAt: DateTime.now(),
    );
    await box.put(newId, copy);
    logEvent('${copy.toolTitle} Duplicated');
    return copy;
  }
}
