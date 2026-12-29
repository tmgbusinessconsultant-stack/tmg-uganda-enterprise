import 'package:hive_flutter/hive_flutter.dart';

import '../firebase/enterprise_cloud_sync_service.dart';
import '../assets/asset_maintenance_engine.dart';
import '../customers/crm_pipeline_engine.dart';
import '../offline/tmg_store.dart';
import '../procurement/procurement_engine.dart';
import '../security/audit_log_service.dart';
import 'approval_workflow_engine.dart';

class ExecutiveGovernanceSnapshot {
  final int healthScore;
  final String healthLabel;
  final List<String> attentionToday;
  final int openPurchaseOrders;
  final int delayedDeliveries;
  final int totalAssets;
  final int assetsDueService;
  final int activeBreakdowns;
  final int openLeads;
  final double pipelineValue;
  final double conversionRatePercent;
  final int pendingApprovals;
  final int decidedApprovals;
  final DateTime? lastBackupAt;
  final DateTime? lastRestoreAt;
  final int pendingSyncCount;
  final bool storageHealthy;
  final List<AuditLogEntry> recentAuditEntries;

  const ExecutiveGovernanceSnapshot({
    required this.healthScore,
    required this.healthLabel,
    required this.attentionToday,
    required this.openPurchaseOrders,
    required this.delayedDeliveries,
    required this.totalAssets,
    required this.assetsDueService,
    required this.activeBreakdowns,
    required this.openLeads,
    required this.pipelineValue,
    required this.conversionRatePercent,
    required this.pendingApprovals,
    required this.decidedApprovals,
    required this.lastBackupAt,
    required this.lastRestoreAt,
    required this.pendingSyncCount,
    required this.storageHealthy,
    required this.recentAuditEntries,
  });
}

class ExecutiveGovernanceEngine {
  static Future<ExecutiveGovernanceSnapshot> evaluate(TmgStore store) async {
    final biz = store.activeBusiness;
    final now = DateTime.now();
    final prs = ProcurementEngine.requisitionsForBusiness(biz.id);
    final openPos = prs
        .where(
          (r) =>
              r.stage == ProcurementStage.pendingApproval ||
              r.stage == ProcurementStage.approved ||
              r.stage == ProcurementStage.poIssued,
        )
        .length;
    final delayed = store.supplierOrders
        .where(
          (o) =>
              o.companyId == biz.id &&
              o.status != 'DELIVERED' &&
              o.status != 'CANCELLED' &&
              now.isAfter(o.neededBy),
        )
        .length;
    final assets = AssetMaintenanceEngine.assetsForBusiness(biz.id);
    final dueService = assets.where((a) => a.isServiceOverdue).length;
    final breakdowns = assets
        .where(
          (a) =>
              a.status == AssetOperationalStatus.underMaintenance ||
              a.status == AssetOperationalStatus.outOfService,
        )
        .length;
    final leads = CrmPipelineEngine.opportunitiesForBusiness(biz.id);
    final openLeadsList = leads
        .where((l) => !l.isWon && l.stage != CrmLeadStage.lost)
        .toList();
    final pipelineVal = openLeadsList.fold<double>(
      0,
      (sum, l) => sum + l.estimatedValue,
    );
    final convRate = CrmPipelineEngine.conversionRatePercent(biz.id);
    final aprs = ApprovalWorkflowEngine.requestsForBusiness(biz.id);
    final pendingApr = aprs
        .where((a) => a.status == ApprovalDecisionStatus.pending)
        .length;
    final decidedApr = aprs.length - pendingApr;
    final allTenantEntries = await AuditLogService.all(businessId: biz.id);
    final auditEntries = allTenantEntries.where((e) {
      final roleUpper = e.actorRole.trim().toUpperCase();
      final actionUpper = e.action.trim().toUpperCase();
      final isPlatformGatewayEvent =
          roleUpper == 'SYSTEM' && actionUpper.startsWith('AI_GATEWAY_');
      return !isPlatformGatewayEvent;
    }).toList();
    DateTime? lastBackup;
    DateTime? lastRestore;
    for (final entry in auditEntries) {
      if (lastBackup == null && entry.action == AuditEvents.backupCreated) {
        lastBackup = entry.timestamp;
      }
      if (lastRestore == null &&
          entry.action == AuditEvents.backupRestoreCompleted) {
        lastRestore = entry.timestamp;
      }
      if (lastBackup != null && lastRestore != null) break;
    }
    int score = 100;
    final attention = <String>[];
    if (pendingApr > 0) {
      score -= (pendingApr * 8).clamp(8, 24);
      attention.add('$pendingApr governance approval(s) awaiting sign-off');
    }
    if (breakdowns > 0) {
      score -= (breakdowns * 10).clamp(10, 25);
      attention.add('$breakdowns asset(s) under maintenance or out of service');
    }
    if (dueService > 0) {
      score -= (dueService * 5).clamp(5, 15);
      attention.add('$dueService asset(s) overdue for scheduled maintenance');
    }
    if (delayed > 0) {
      score -= (delayed * 7).clamp(7, 21);
      attention.add('$delayed supplier delivery/deliveries past due date');
    }
    if (lastBackup == null || now.difference(lastBackup).inDays > 7) {
      score -= 10;
      attention.add(
        lastBackup == null
            ? 'No encrypted workspace backup recorded yet'
            : 'Last backup is older than 7 days',
      );
    }
    if (openLeadsList.isNotEmpty) {
      attention.add(
        '${openLeadsList.length} active CRM prospect(s) in pipeline',
      );
    }
    if (attention.isEmpty) {
      attention.add(
        'All governance, asset, backup & sync checks are optimal today.',
      );
    }
    final clampedScore = score.clamp(0, 100);
    final label = clampedScore >= 85
        ? 'Optimal Governance'
        : clampedScore >= 65
        ? 'Attention Needed'
        : 'Action Required';
    return ExecutiveGovernanceSnapshot(
      healthScore: clampedScore,
      healthLabel: label,
      attentionToday: attention,
      openPurchaseOrders: openPos,
      delayedDeliveries: delayed,
      totalAssets: assets.length,
      assetsDueService: dueService,
      activeBreakdowns: breakdowns,
      openLeads: openLeadsList.length,
      pipelineValue: pipelineVal,
      conversionRatePercent: convRate,
      pendingApprovals: pendingApr,
      decidedApprovals: decidedApr,
      lastBackupAt: lastBackup,
      lastRestoreAt: lastRestore,
      pendingSyncCount:
          store.pendingSyncCount +
          EnterpriseCloudSyncService.pendingCountForBusiness(biz.id),
      storageHealthy:
          Hive.isBoxOpen('tmg_enterprise_box_v1') ||
          Hive.isBoxOpen('tmg_audit_logs_v1'),
      recentAuditEntries: auditEntries.take(8).toList(),
    );
  }
}
