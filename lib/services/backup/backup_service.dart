import 'dart:convert';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';
import 'backup_models.dart';
import 'encrypted_backup_service.dart';
class BackupService {
  static Future<WorkspaceBackup> buildWorkspaceBackup(TmgStore store) async {
    final biz = store.activeBusiness;
    final bizMap = store.exportActiveBusinessMap();
    final catalogList = store.catalogItems.map((it) => {'id': it.id, 'businessId': it.businessId, 'branchId': it.branchId, 'name': it.name, 'category': it.category, 'costPriceUGX': it.costPriceUGX, 'sellingPriceUGX': it.sellingPriceUGX, 'trackStock': it.trackStock, 'stockQty': it.stockQty, 'reorderLevel': it.reorderLevel, 'unitsSold': it.unitsSold, 'supplierName': it.supplierName, 'supplierPhone': it.supplierPhone, 'barcode': it.barcode, 'batchNumber': it.batchNumber, 'expiryDate': it.expiryDate?.toIso8601String()}).toList();
    final workersList = <Map<String, dynamic>>[];
    for (final br in biz.branches) {
      for (final w in br.workers) {
        workersList.add({'id': w.id, 'name': w.name, 'branchId': br.id, 'pin': w.pin});
      }
    }
    final salesList = store.records.map((r) => {'id': r.id, 'businessId': r.businessId, 'branchId': r.branchId, 'date': r.date.toIso8601String(), 'totalSalesUGX': r.totalSalesUGX, 'totalExpensesUGX': r.totalExpensesUGX, 'isClosedDay': r.isClosedDay, 'closedReason': r.closedReason, 'closedPressedAt': r.closedPressedAt?.toIso8601String(), 'recordedByWorkerName': r.recordedByWorkerName}).toList();
    final payrollList = store.allPayslips.where((p) => p.businessId == biz.id).map((p) => p.toMap()).toList();
    final auditJsonRaw = await AuditLogService.exportAuditJson(businessId: biz.id);
    final auditList = List.from(jsonDecode(auditJsonRaw) as List);
    return WorkspaceBackup(version: WorkspaceBackup.currentVersion, exportedAt: DateTime.now().toIso8601String(), business: bizMap, catalog: catalogList, workers: workersList, sales: salesList, payroll: payrollList, settings: {'isGlobalMarket': store.isGlobalMarket, 'activeBusinessId': biz.id}, auditLogs: auditList);
  }
  static Future<String> exportWorkspaceJson(TmgStore store) async {
    final backup = await buildWorkspaceBackup(store);
    final jsonStr = jsonEncode(backup.toJson());
    await AuditLogService.record(actorRole: store.currentUserRole ?? 'BOSS', actorName: store.loggedInUserName.isEmpty ? store.activeBusiness.bossName : store.loggedInUserName, businessId: store.activeBusiness.id, action: AuditEvents.backupCreated, details: 'Exported workspace JSON (${backup.catalog.length} products, ${backup.workers.length} workers, ${backup.sales.length} sales).');
    return jsonStr;
  }
  static Future<String> createEncryptedBackupFileContent(TmgStore store) async {
    final backup = await buildWorkspaceBackup(store);
    final plainJson = jsonEncode(backup.toJson());
    final sealed = EncryptedBackupService.sealBackupEnvelope(plainJson);
    await AuditLogService.record(actorRole: store.currentUserRole ?? 'BOSS', actorName: store.loggedInUserName.isEmpty ? store.activeBusiness.bossName : store.loggedInUserName, businessId: store.activeBusiness.id, action: AuditEvents.backupCreated, details: 'Created encrypted .tmgbackup (${backup.catalog.length} products, ${backup.workers.length} workers, ${backup.sales.length} sales).');
    return sealed;
  }
}
