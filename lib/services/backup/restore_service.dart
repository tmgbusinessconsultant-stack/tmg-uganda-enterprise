import 'dart:convert';

import '../assets/asset_maintenance_engine.dart';
import '../customers/crm_pipeline_engine.dart';
import '../governance/approval_workflow_engine.dart';
import '../offline/tmg_store.dart';
import '../persistence/enterprise_persistence_service.dart';
import '../procurement/procurement_engine.dart';
import '../security/audit_log_service.dart';
import 'backup_models.dart';
import 'encrypted_backup_service.dart';
import 'restore_validation_service.dart';

class RestoreService {
  static void _restoreEnterpriseLayers(WorkspaceBackup backup) {
    if (backup.procurement.isNotEmpty) {
      final restoredPrs = <ProcurementRequisition>[];
      for (final raw in backup.procurement) {
        if (raw is Map) {
          final pr = ProcurementRequisition.fromMap(
            Map<String, dynamic>.from(raw),
          );
          restoredPrs.add(pr);
          EnterprisePersistenceService.saveProcurement(pr);
        }
      }
      ProcurementEngine.hydrateFromDisk(restoredPrs);
    }

    if (backup.assets.isNotEmpty || backup.maintenance.isNotEmpty) {
      final restoredAssets = <EnterpriseAsset>[];
      for (final raw in backup.assets) {
        if (raw is Map) {
          final asset = EnterpriseAsset.fromMap(Map<String, dynamic>.from(raw));
          restoredAssets.add(asset);
          EnterprisePersistenceService.saveAsset(asset);
        }
      }
      final restoredTickets = <MaintenanceTicket>[];
      for (final raw in backup.maintenance) {
        if (raw is Map) {
          final ticket = MaintenanceTicket.fromMap(
            Map<String, dynamic>.from(raw),
          );
          restoredTickets.add(ticket);
          EnterprisePersistenceService.saveMaintenanceTicket(ticket);
        }
      }
      AssetMaintenanceEngine.hydrateFromDisk(
        assets: restoredAssets,
        tickets: restoredTickets,
      );
    }
    if (backup.crm.isNotEmpty) {
      final restoredOpps = <CrmOpportunity>[];
      for (final raw in backup.crm) {
        if (raw is Map) {
          final opp = CrmOpportunity.fromMap(Map<String, dynamic>.from(raw));
          restoredOpps.add(opp);
          EnterprisePersistenceService.saveCrmOpportunity(opp);
        }
      }
      CrmPipelineEngine.hydrateFromDisk(restoredOpps);
    }
    if (backup.approvals.isNotEmpty) {
      final restoredAprs = <GovernanceApprovalRequest>[];
      for (final raw in backup.approvals) {
        if (raw is Map) {
          final apr = GovernanceApprovalRequest.fromMap(
            Map<String, dynamic>.from(raw),
          );
          restoredAprs.add(apr);
          EnterprisePersistenceService.saveApprovalRequest(apr);
        }
      }
      ApprovalWorkflowEngine.hydrateFromDisk(restoredAprs);
    }
  }

  static Future<String?> restoreFromBackup({
    required TmgStore store,
    required String rawBackupContent,
  }) async {
    final actorRole = store.currentUserRole ?? 'BOSS';
    final actorName = store.loggedInUserName.isEmpty
        ? store.activeBusiness.bossName
        : store.loggedInUserName;
    final currentBizId = store.activeBusiness.id;
    await AuditLogService.record(
      actorRole: actorRole,
      actorName: actorName,
      businessId: currentBizId,
      action: AuditEvents.backupRestoreStarted,
      details: 'Started workspace backup validation & restore.',
    );
    final validationError = RestoreValidationService.validateRawBackup(
      rawBackupContent,
    );
    if (validationError != null) {
      await AuditLogService.record(
        actorRole: actorRole,
        actorName: actorName,
        businessId: currentBizId,
        action: AuditEvents.backupRestoreFailed,
        details: 'Restore aborted: $validationError',
      );
      return validationError;
    }
    final rollbackJson = jsonEncode({
      'version': WorkspaceBackup.currentVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'business': store.exportActiveBusinessMap(),
      'catalog': store.catalogItems
          .map(
            (it) => {
              'id': it.id,
              'businessId': it.businessId,
              'branchId': it.branchId,
              'name': it.name,
              'category': it.category,
              'costPriceUGX': it.costPriceUGX,
              'sellingPriceUGX': it.sellingPriceUGX,
              'trackStock': it.trackStock,
              'stockQty': it.stockQty,
              'reorderLevel': it.reorderLevel,
              'unitsSold': it.unitsSold,
            },
          )
          .toList(),
      'workers': [],
      'sales': store.records
          .map(
            (r) => {
              'id': r.id,
              'businessId': r.businessId,
              'branchId': r.branchId,
              'date': r.date.toIso8601String(),
              'totalSalesUGX': r.totalSalesUGX,
              'totalExpensesUGX': r.totalExpensesUGX,
              'recordedByWorkerName': r.recordedByWorkerName,
            },
          )
          .toList(),
      'procurement': ProcurementEngine.requisitionsForBusiness(currentBizId)
          .map((r) => r.toMap())
          .toList(),
      'assets': AssetMaintenanceEngine.assetsForBusiness(currentBizId)
          .map((a) => a.toMap())
          .toList(),
      'maintenance': AssetMaintenanceEngine.ticketsForBusiness(currentBizId)
          .map((t) => t.toMap())
          .toList(),
      'crm': CrmPipelineEngine.opportunitiesForBusiness(currentBizId)
          .map((o) => o.toMap())
          .toList(),
      'approvals': ApprovalWorkflowEngine.requestsForBusiness(currentBizId)
          .map((a) => a.toMap())
          .toList(),
      'auditLogs': [],
    });
    try {
      String plainJson = rawBackupContent.trim();
      final outer = jsonDecode(plainJson) as Map<String, dynamic>;
      if (outer.containsKey('checksum') && outer.containsKey('payload')) {
        plainJson = EncryptedBackupService.unsealBackupEnvelope(plainJson);
      }
      final backup = WorkspaceBackup.fromJson(
        jsonDecode(plainJson) as Map<String, dynamic>,
      );
      store.clearWorkspace();
      store.restoreBusiness(backup.business);
      for (final item in backup.catalog) {
        if (item is Map) {
          store.restoreCatalogItem(Map<String, dynamic>.from(item));
        }
      }
      for (final worker in backup.workers) {
        if (worker is Map) {
          store.restoreWorker(Map<String, dynamic>.from(worker));
        }
      }
      for (final sale in backup.sales) {
        if (sale is Map) store.restoreSale(Map<String, dynamic>.from(sale));
      }
      _restoreEnterpriseLayers(backup);
      await AuditLogService.record(
        actorRole: actorRole,
        actorName: actorName,
        businessId: store.activeBusiness.id,
        action: AuditEvents.backupRestoreCompleted,
        details:
            'Restored backup (${backup.catalog.length} products, ${backup.procurement.length} PR/POs, ${backup.assets.length} assets, ${backup.crm.length} CRM leads, ${backup.approvals.length} approvals).',
      );
      return null;
    } catch (e) {
      try {
        final rb = WorkspaceBackup.fromJson(
          jsonDecode(rollbackJson) as Map<String, dynamic>,
        );
        store.clearWorkspace();
        store.restoreBusiness(rb.business);
        for (final item in rb.catalog) {
          if (item is Map) {
            store.restoreCatalogItem(Map<String, dynamic>.from(item));
          }
        }
        for (final sale in rb.sales) {
          if (sale is Map) store.restoreSale(Map<String, dynamic>.from(sale));
        }
        _restoreEnterpriseLayers(rb);
      } catch (_) {}
      await AuditLogService.record(
        actorRole: actorRole,
        actorName: actorName,
        businessId: currentBizId,
        action: AuditEvents.backupRestoreFailed,
        details: 'Restore error: $e',
      );
      return 'Restore failed: $e';
    }
  }
}
