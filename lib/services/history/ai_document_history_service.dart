import 'package:hive_flutter/hive_flutter.dart';

import '../../models/ai_history_item.dart';

class AiDocumentHistoryService {
  static const String boxName = 'ai_documents';
  static String _activeBusinessId = '';

  static void setActiveBusinessId(String businessId) {
    _activeBusinessId = businessId.trim();
  }

  static void clearActiveContext() {
    _activeBusinessId = '';
  }

  static String _resolvedBoxName([String? businessId]) {
    final id = (businessId ?? _activeBusinessId).trim();
    return id.isEmpty ? '${boxName}_unscoped_guest' : '${boxName}_$id';
  }

  static final List<String> _recentEvents = [];

  static List<String> get recentEvents => List.unmodifiable(_recentEvents);

  static void logEvent(String label) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    _recentEvents.insert(0, '$label - Today $hh:$mm');
    if (_recentEvents.length > 10) _recentEvents.removeLast();
  }

  static Future<Box<AiHistoryItem>> _ensureBox([String? businessId]) async {
    if (!Hive.isAdapterRegistered(40)) {
      Hive.registerAdapter(AiHistoryItemAdapter());
    }
    final targetBox = _resolvedBoxName(businessId);
    if (Hive.isBoxOpen(targetBox)) {
      return Hive.box<AiHistoryItem>(targetBox);
    }
    return Hive.openBox<AiHistoryItem>(targetBox);
  }

  static Future<AiHistoryItem> save({
    required String toolSlug,
    required String toolTitle,
    required String output,
    required String prompt,
    required bool usedLiveGemini,
    String currencyCode = 'USD',
    String status = 'DRAFT',
    String? businessId,
  }) async {
    final box = await _ensureBox(businessId);
    final id = 'doc_${DateTime.now().microsecondsSinceEpoch}';
    final now = DateTime.now();
    final item = AiHistoryItem(
      id: id,
      toolSlug: toolSlug,
      toolTitle: toolTitle,
      output: output,
      prompt: prompt,
      usedLiveGemini: usedLiveGemini,
      favourite: false,
      createdAt: now,
      currencyCode: currencyCode,
      status: status,
      version: 1,
      updatedAt: now,
    );
    await box.put(id, item);
    logEvent('$toolTitle Generated (V1)');
    return item;
  }

  static Future<AiHistoryItem> updateContent(
    AiHistoryItem item,
    String newOutput, {
    String? newTitle,
    String? status,
    bool incrementVersion = false,
  }) async {
    final box = await _ensureBox();
    final nextVersion = incrementVersion ? item.version + 1 : item.version;
    final updated = item.copyWith(
      toolTitle: (newTitle != null && newTitle.trim().isNotEmpty)
          ? newTitle.trim()
          : item.toolTitle,
      output: newOutput,
      status: status ?? item.status,
      version: nextVersion,
      updatedAt: DateTime.now(),
    );
    await box.put(updated.id, updated);
    if (incrementVersion) {
      logEvent('${updated.toolTitle} Saved (V$nextVersion)');
    }
    return updated;
  }

  static Future<AiHistoryItem> setStatus(
    AiHistoryItem item,
    String newStatus,
  ) async {
    final box = await _ensureBox();
    final updated = item.copyWith(status: newStatus, updatedAt: DateTime.now());
    await box.put(updated.id, updated);
    logEvent('${updated.toolTitle} marked $newStatus');
    return updated;
  }

  static Future<List<AiHistoryItem>> all({String? businessId}) async {
    final box = await _ensureBox(businessId);
    final items = box.values.toList();
    items.sort((a, b) => b.effectiveUpdatedAt.compareTo(a.effectiveUpdatedAt));
    return items;
  }

  static Future<void> delete(String id) async {
    final box = await _ensureBox();
    await box.delete(id);
  }

  static Future<AiHistoryItem> toggleFavourite(AiHistoryItem item) async {
    final box = await _ensureBox();
    final updated = item.copyWith(
      favourite: !item.favourite,
      updatedAt: DateTime.now(),
    );
    await box.put(updated.id, updated);
    return updated;
  }

  static Future<AiHistoryItem> rename(
    AiHistoryItem item,
    String newTitle,
  ) async {
    final clean = newTitle.trim();
    if (clean.isEmpty) return item;
    final box = await _ensureBox();
    final updated = item.copyWith(toolTitle: clean, updatedAt: DateTime.now());
    await box.put(updated.id, updated);
    return updated;
  }

  static Future<AiHistoryItem> duplicate(AiHistoryItem item) async {
    final box = await _ensureBox();
    final newId = 'doc_${DateTime.now().microsecondsSinceEpoch}';
    final now = DateTime.now();
    final copy = item.copyWith(
      id: newId,
      toolTitle: '${item.toolTitle} (Copy)',
      createdAt: now,
      updatedAt: now,
      status: 'DRAFT',
      version: 1,
    );
    await box.put(newId, copy);
    logEvent('${copy.toolTitle} Duplicated');
    return copy;
  }
}
