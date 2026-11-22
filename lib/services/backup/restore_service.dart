import 'dart:convert';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';
import 'backup_models.dart';
import 'encrypted_backup_service.dart';
import 'restore_validation_service.dart';
class RestoreService {
  static Future<String?> restoreFromBackup({required TmgStore store, required String rawBackupContent}) async {
    final actorRole = store.currentUserRole ?? 'BOSS';
    final actorName = store.loggedInUserName.isEmpty ? store.activeBusiness.bossName : store.loggedInUserName;
    final currentBizId = store.activeBusiness.id;
    await AuditLogService.record(actorRole: actorRole, actorName: actorName, businessId: currentBizId, action: AuditEvents.backupRestoreStarted, details: 'Started workspace backup validation & restore.');
    final validationError = RestoreValidationService.validateRawBackup(rawBackupContent);
    if (validationError != null) {
      await AuditLogService.record(actorRole: actorRole, actorName: actorName, businessId: currentBizId, action: AuditEvents.backupRestoreFailed, details: 'Restore aborted: $validationError');
      return validationError;
    }
    final rollbackJson = jsonEncode({
      'version': WorkspaceBackup.currentVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'business': store.exportActiveBusinessMap(),
      'catalog': store.catalogItems.map((it) => {'id': it.id, 'businessId': it.businessId, 'branchId': it.branchId, 'name': it.name, 'category': it.category, 'costPriceUGX': it.costPriceUGX, 'sellingPriceUGX': it.sellingPriceUGX, 'trackStock': it.trackStock, 'stockQty': it.stockQty, 'reorderLevel': it.reorderLevel, 'unitsSold': it.unitsSold}).toList(),
      'workers': [],
      'sales': store.records.map((r) => {'id': r.id, 'businessId': r.businessId, 'branchId': r.branchId, 'date': r.date.toIso8601String(), 'totalSalesUGX': r.totalSalesUGX, 'totalExpensesUGX': r.totalExpensesUGX, 'recordedByWorkerName': r.recordedByWorkerName}).toList(),
      'auditLogs': [],
    });
    try {
      String plainJson = rawBackupContent.trim();
      final outer = jsonDecode(plainJson) as Map<String, dynamic>;
      if (outer.containsKey('checksum') && outer.containsKey('payload')) {
        plainJson = EncryptedBackupService.unsealBackupEnvelope(plainJson);
      }
      final backup = WorkspaceBackup.fromJson(jsonDecode(plainJson) as Map<String, dynamic>);
      if (backup.version != WorkspaceBackup.currentVersion) return 'Unsupported backup version';
      store.clearWorkspace();
      store.restoreBusiness(backup.business);
      for (final item in backup.catalog) {
        if (item is Map) store.restoreCatalogItem(Map<String, dynamic>.from(item));
      }
      for (final worker in backup.workers) {
        if (worker is Map) store.restoreWorker(Map<String, dynamic>.from(worker));
      }
      for (final sale in backup.sales) {
        if (sale is Map) store.restoreSale(Map<String, dynamic>.from(sale));
      }
      await AuditLogService.record(actorRole: actorRole, actorName: actorName, businessId: store.activeBusiness.id, action: AuditEvents.backupRestoreCompleted, details: 'Restored backup (${backup.catalog.length} products, ${backup.workers.length} workers, ${backup.sales.length} sales).');
      return null;
    } catch (e) {
      try {
        final rb = WorkspaceBackup.fromJson(jsonDecode(rollbackJson) as Map<String, dynamic>);
        store.clearWorkspace();
        store.restoreBusiness(rb.business);
        for (final item in rb.catalog) {
          if (item is Map) store.restoreCatalogItem(Map<String, dynamic>.from(item));
        }
        for (final sale in rb.sales) {
          if (sale is Map) store.restoreSale(Map<String, dynamic>.from(sale));
        }
      } catch (_) {}
      await AuditLogService.record(actorRole: actorRole, actorName: actorName, businessId: currentBizId, action: AuditEvents.backupRestoreFailed, details: 'Restore error: $e');
      return 'Restore failed: $e';
    }
  }
}
