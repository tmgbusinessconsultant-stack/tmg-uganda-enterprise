import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tmg_components.dart';
import '../../../services/backup/backup_service.dart';
import '../../../services/firebase/enterprise_cloud_sync_service.dart';
import '../../../services/governance/executive_governance_engine.dart';
import '../../../services/offline/tmg_store.dart';
import '../../../widgets/tmg_messenger.dart';
import '../audit_compliance_dashboard_screen.dart';
import '../bos_enterprise_workspace_screen.dart';

/// TMG-038, TMG-040, TMG-041, TMG-042: Executive Command Overview & Responsive KPI Grid
class ExecutiveGovernanceOverview extends StatelessWidget {
  const ExecutiveGovernanceOverview({
    super.key,
    required this.store,
    required this.branchId,
    required this.data,
    required this.onReload,
  });

  final TmgStore store;
  final String branchId;
  final ExecutiveGovernanceSnapshot data;
  final VoidCallback onReload;

  String _fmtDate(DateTime? dt) {
    if (dt == null) return 'Never recorded';
    return DateFormat('dd MMM yyyy, HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final scoreColor = data.healthScore >= 85
        ? TmgColors.statusGreen
        : data.healthScore >= 65
        ? TmgColors.warning
        : TmgColors.statusRed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Executive Health & Priority Attention Card (TMG-038 & TMG-040)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(TmgSpacing.md),
          decoration: BoxDecoration(
            color: TmgColors.primaryNavy,
            borderRadius: TmgRadius.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'BUSINESS HEALTH SCORE',
                      style: TextStyle(
                        color: TmgColors.onBrandMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scoreColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${data.healthScore}/100 • ${data.healthLabel}',
                      style: const TextStyle(
                        color: TmgColors.onBrand,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Computed from pending governance approvals (${data.pendingApprovals}), overdue maintenance (${data.assetsDueService + data.activeBreakdowns}), backup recency, and cloud sync queue (${data.pendingSyncCount}).',
                style: const TextStyle(
                  color: TmgColors.onBrandMuted,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'What Needs My Attention Today:',
                style: TextStyle(
                  color: TmgColors.executiveGold,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              ...data.attentionToday.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '• ',
                        style: TextStyle(
                          color: TmgColors.onBrand,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          item,
                          style: const TextStyle(
                            color: TmgColors.onBrand,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: TmgSpacing.md),

        // 2. Responsive Operational KPI Cards (TMG-042)
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 500
                ? 2
                : 1;
            const gap = TmgSpacing.sm;
            final cardW = (constraints.maxWidth - (cols - 1) * gap) / cols;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: cardW,
                  child: _govKpiCard(
                    icon: Icons.shopping_bag,
                    title: 'Procurement',
                    line1: 'Open POs: ${data.openPurchaseOrders}',
                    line2: 'Supplier Delays: ${data.delayedDeliveries}',
                    accent: TmgColors.primaryNavy,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BosEnterpriseWorkspaceScreen(
                          store: store,
                          branchId: branchId,
                          initialTab: BosEnterpriseTab.procurement,
                        ),
                      ),
                    ).then((_) => onReload()),
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: _govKpiCard(
                    icon: Icons.precision_manufacturing,
                    title: 'Assets',
                    line1: 'Due Service: ${data.assetsDueService}',
                    line2: 'Breakdowns: ${data.activeBreakdowns}',
                    accent: TmgColors.warning,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BosEnterpriseWorkspaceScreen(
                          store: store,
                          branchId: branchId,
                          initialTab: BosEnterpriseTab.assets,
                        ),
                      ),
                    ).then((_) => onReload()),
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: _govKpiCard(
                    icon: Icons.filter_alt,
                    title: 'CRM Pipeline',
                    line1: 'Pipeline: ${store.formatMoney(data.pipelineValue)}',
                    line2:
                        'Conversion: ${data.conversionRatePercent.toStringAsFixed(0)}%',
                    accent: TmgColors.statusGreen,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BosEnterpriseWorkspaceScreen(
                          store: store,
                          branchId: branchId,
                          initialTab: BosEnterpriseTab.crm,
                        ),
                      ),
                    ).then((_) => onReload()),
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: _govKpiCard(
                    icon: Icons.verified_user,
                    title: 'Approvals',
                    line1: 'Pending: ${data.pendingApprovals}',
                    line2: 'Completed: ${data.decidedApprovals}',
                    accent: TmgColors.info,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BosEnterpriseWorkspaceScreen(
                          store: store,
                          branchId: branchId,
                          initialTab: BosEnterpriseTab.approvals,
                        ),
                      ),
                    ).then((_) => onReload()),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: TmgSpacing.md),

        // 3. Responsive Backup & Cloud Sync Governance Row (TMG-041 & TMG-042)
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 820;
            final itemW = twoCol
                ? (constraints.maxWidth - TmgSpacing.smd) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: TmgSpacing.smd,
              runSpacing: TmgSpacing.smd,
              children: [
                SizedBox(
                  width: itemW,
                  child: Container(
                    padding: const EdgeInsets.all(TmgSpacing.md),
                    decoration: BoxDecoration(
                      color: TmgColors.surface,
                      borderRadius: TmgRadius.card,
                      border: Border.all(color: TmgColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.backup,
                              size: 20,
                              color: TmgColors.primaryNavy,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'BACKUP & DISASTER RECOVERY STATUS',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            TmgStatusBadge(
                              label: data.lastBackupAt != null
                                  ? 'Snapshot Verified'
                                  : 'Backup Needed',
                              tone: data.lastBackupAt != null
                                  ? TmgBadgeTone.positive
                                  : TmgBadgeTone.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Last Backup Snapshot: ${_fmtDate(data.lastBackupAt)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          'Last Verified Restore Test: ${_fmtDate(data.lastRestoreAt)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: TmgColors.statusGreen,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: () async {
                            await BackupService.createEncryptedBackupFileContent(
                              store,
                            );
                            if (!context.mounted) return;
                            TmgMessenger.success(
                              context,
                              'Encrypted Workspace & Enterprise Backup Snapshot Created!',
                            );
                            onReload();
                          },
                          icon: const Icon(Icons.shield, size: 16),
                          label: const Text(
                            'Run Instant Encrypted Backup',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: itemW,
                  child: Container(
                    padding: const EdgeInsets.all(TmgSpacing.md),
                    decoration: BoxDecoration(
                      color: TmgColors.surface,
                      borderRadius: TmgRadius.card,
                      border: Border.all(color: TmgColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.fact_check,
                              size: 20,
                              color: TmgColors.primaryNavy,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'BUSINESS WORKSPACE HEALTH & AUDIT TRAIL',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            TmgStatusBadge(
                              label: data.storageHealthy
                                  ? 'Storage Verified'
                                  : 'Unverified',
                              tone: data.storageHealthy
                                  ? TmgBadgeTone.positive
                                  : TmgBadgeTone.negative,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Sync Queue: ${data.pendingSyncCount} pending • Local Storage: ${data.storageHealthy ? "VERIFIED ACTIVE" : "UNVERIFIED"} • Scope: ${store.activeBusiness.businessName}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () async {
                                final biz = store.activeBusiness;
                                final report =
                                    await EnterpriseCloudSyncService.pushPendingForBusiness(
                                      businessId: biz.id,
                                      actorName: biz.bossName,
                                    );
                                if (!context.mounted) return;
                                TmgMessenger.info(
                                  context,
                                  report.statusMessage,
                                );
                                onReload();
                              },
                              icon: const Icon(Icons.cloud_sync, size: 16),
                              label: const Text(
                                'Sync Enterprise Cloud Now',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: TmgColors.primaryNavy,
                                foregroundColor: TmgColors.onBrand,
                              ),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      AuditComplianceDashboardScreen(
                                        store: store,
                                      ),
                                ),
                              ).then((_) => onReload()),
                              icon: const Icon(Icons.policy, size: 16),
                              label: const Text(
                                'Open Full Audit & Compliance Center',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        if (data.recentAuditEntries.isEmpty)
                          const Text(
                            'No audit trail records logged yet.',
                            style: TextStyle(fontSize: 12),
                          )
                        else
                          ...data.recentAuditEntries.map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '[${DateFormat('HH:mm').format(e.timestamp)}] ${e.actorName} (${e.actorRole}) • ${e.action}: ${e.details}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _govKpiCard({
    required IconData icon,
    required String title,
    required String line1,
    required String line2,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Material(
      color: TmgColors.surface,
      borderRadius: TmgRadius.card,
      child: InkWell(
        onTap: onTap,
        borderRadius: TmgRadius.card,
        child: Container(
          padding: const EdgeInsets.all(TmgSpacing.smd),
          decoration: BoxDecoration(
            borderRadius: TmgRadius.card,
            border: Border.all(color: TmgColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                line1,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                line2,
                style: const TextStyle(
                  fontSize: 11,
                  color: TmgColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
