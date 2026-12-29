// F7 family: docs/families/F7.md
import '../dashboard/widgets/commercial_marketplace_card.dart';
import '../dashboard/widgets/p3_ai_governance_card.dart';
import '../dashboard/widgets/p4_ecosystem_marketplace_card.dart';
import '../dashboard/widgets/customer_success_adoption_card.dart';
import '../dashboard/widgets/enterprise_blueprint_editions_card.dart';
import '../dashboard/widgets/enterprise_architecture_console_card.dart';
import '../dashboard/widgets/enterprise_dr_and_field_ops_card.dart';
import '../dashboard/widgets/enterprise_retention_legal_hold_card.dart';
import '../dashboard/widgets/enterprise_api_integration_hub_card.dart';
import '../dashboard/widgets/enterprise_security_mfa_card.dart';
import '../dashboard/widgets/executive_360_ceo_dashboard_card.dart';
import '../dashboard/widgets/enterprise_notification_center_card.dart';
import '../dashboard/widgets/enterprise_rbac_matrix_card.dart';
import '../dashboard/widgets/external_partner_portal_card.dart';
import '../dashboard/widgets/enterprise_asset_lifecycle_card.dart';
import '../dashboard/widgets/enterprise_crm_pipeline_card.dart';
import '../dashboard/widgets/enterprise_workflow_automation_card.dart';
import '../dashboard/widgets/enterprise_hr_workforce_card.dart';
import '../dashboard/widgets/enterprise_procurement_grn_card.dart';
import '../dashboard/widgets/enterprise_accounting_ledger_card.dart';
import '../dashboard/widgets/statutory_tax_reconciliation_card.dart';
import '../dashboard/widgets/enterprise_tasks_approvals_card.dart';
import '../dashboard/widgets/enterprise_document_center_card.dart';
import '../dashboard/widgets/multi_branch_governance_command_card.dart';

import 'package:flutter/material.dart' as fl;

import '../dashboard/widgets/boss_language_and_scorecard_console.dart';
import 'audit_compliance_dashboard_screen.dart';
import '../../services/firebase/enterprise_cloud_sync_service.dart';

import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/backup/backup_service.dart';
import '../../services/governance/executive_governance_engine.dart';
import '../../services/offline/tmg_store.dart';
import 'bos_enterprise_workspace_screen.dart';
import 'enterprise_sso_screen.dart';

import '../../widgets/tmg_messenger.dart';

class ExecutiveGovernanceCenterScreen extends StatefulWidget {
  final TmgStore store;
  final String branchId;
  final String initialSection;

  const ExecutiveGovernanceCenterScreen({
    super.key,
    required this.store,
    required this.branchId,
    this.initialSection = 'exec',
  });

  @override
  State<ExecutiveGovernanceCenterScreen> createState() =>
      _ExecutiveGovernanceCenterScreenState();
}

class _ExecutiveGovernanceCenterScreenState
    extends State<ExecutiveGovernanceCenterScreen> {
  late String _section = widget.initialSection;
  late Future<ExecutiveGovernanceSnapshot> _future =
      ExecutiveGovernanceEngine.evaluate(widget.store);

  void _reload() {
    setState(() {
      _future = ExecutiveGovernanceEngine.evaluate(widget.store);
    });
  }

  String _fmtDate(DateTime? dt) {
    if (dt == null) return 'Never recorded';
    return DateFormat('dd MMM yyyy, HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final role = (widget.store.currentUserRole ?? '').trim().toUpperCase();
    final canAccessGovernance = const {
      'ADMIN',
      'BOSS',
      'OWNER',
      'MANAGER',
      'SUPERVISOR',
    }.contains(role);
    if (!canAccessGovernance) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: TmgColors.primaryNavy,
          foregroundColor: TmgColors.onBrand,
          title: const Text('Executive Governance Center'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Access Restricted: Business Owner or Authorized Manager permissions are required to view Executive Governance.',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Executive Governance Center',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Governance Snapshot',
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
        ],
      ),
      body: FutureBuilder<ExecutiveGovernanceSnapshot>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: TmgColors.statusRed,
                      size: 36,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Unable to load Business Governance snapshot.',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data!;
          final scoreColor = data.healthScore >= 85
              ? TmgColors.statusGreen
              : data.healthScore >= 65
              ? TmgColors.warning
              : TmgColors.statusRed;

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Card(
                color: TmgColors.primaryNavy,
                child: Padding(
                  padding: const EdgeInsets.all(16),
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
                              '${data.healthScore}/100 \u2022 ${data.healthLabel}',
                              style: const TextStyle(
                                color: TmgColors.onBrand,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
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
                                '\u2022 ',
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
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _govCard(
                      icon: Icons.shopping_bag,
                      title: 'Procurement',
                      line1: 'Open POs: ${data.openPurchaseOrders}',
                      line2: 'Supplier Delays: ${data.delayedDeliveries}',
                      accent: TmgColors.primaryNavy,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BosEnterpriseWorkspaceScreen(
                            store: widget.store,
                            branchId: widget.branchId,
                            initialTab: BosEnterpriseTab.procurement,
                          ),
                        ),
                      ).then((_) => _reload()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _govCard(
                      icon: Icons.precision_manufacturing,
                      title: 'Assets',
                      line1: 'Due Service: ${data.assetsDueService}',
                      line2: 'Breakdowns: ${data.activeBreakdowns}',
                      accent: TmgColors.warning,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BosEnterpriseWorkspaceScreen(
                            store: widget.store,
                            branchId: widget.branchId,
                            initialTab: BosEnterpriseTab.assets,
                          ),
                        ),
                      ).then((_) => _reload()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _govCard(
                      icon: Icons.filter_alt,
                      title: 'CRM Pipeline',
                      line1:
                          'Pipeline: ${widget.store.formatMoney(data.pipelineValue)}',
                      line2:
                          'Conversion: ${data.conversionRatePercent.toStringAsFixed(0)}%',
                      accent: TmgColors.statusGreen,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BosEnterpriseWorkspaceScreen(
                            store: widget.store,
                            branchId: widget.branchId,
                            initialTab: BosEnterpriseTab.crm,
                          ),
                        ),
                      ).then((_) => _reload()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _govCard(
                      icon: Icons.verified_user,
                      title: 'Approvals',
                      line1: 'Pending: ${data.pendingApprovals}',
                      line2: 'Completed: ${data.decidedApprovals}',
                      accent: TmgColors.info,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BosEnterpriseWorkspaceScreen(
                            store: widget.store,
                            branchId: widget.branchId,
                            initialTab: BosEnterpriseTab.approvals,
                          ),
                        ),
                      ).then((_) => _reload()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.backup,
                            size: 20,
                            color: TmgColors.primaryNavy,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'BACKUP & DISASTER RECOVERY STATUS',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Last Backup: ${_fmtDate(data.lastBackupAt)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        'Last Restore Test: ${_fmtDate(data.lastRestoreAt)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.statusGreen,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () async {
                          await BackupService.createEncryptedBackupFileContent(
                            widget.store,
                          );
                          if (!context.mounted) return;
                          TmgMessenger.success(
                            context,
                            'Encrypted Workspace & Enterprise Backup Snapshot Created!',
                          );
                          _reload();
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
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.fact_check,
                            size: 20,
                            color: TmgColors.primaryNavy,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'BUSINESS WORKSPACE HEALTH & AUDIT TRAIL',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Sync Queue: ${data.pendingSyncCount} pending \u2022 Local Storage: ${data.storageHealthy ? "VERIFIED ACTIVE" : "UNVERIFIED"} \u2022 Scope: ${widget.store.activeBusiness.businessName}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final biz = widget.store.activeBusiness;
                          final report =
                              await EnterpriseCloudSyncService.pushPendingForBusiness(
                                businessId: biz.id,
                                actorName: biz.bossName,
                              );
                          if (!context.mounted) return;
                          TmgMessenger.info(context, report.statusMessage);
                          _reload();
                        },
                        icon: const Icon(Icons.cloud_sync, size: 16),
                        label: const Text(
                          'Sync Enterprise Cloud Now',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 6),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AuditComplianceDashboardScreen(
                              store: widget.store,
                            ),
                          ),
                        ).then((_) => _reload()),
                        icon: const Icon(Icons.policy, size: 16),
                        label: const Text(
                          'Open Full Audit & Compliance Center',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const Divider(),
                      if (data.recentAuditEntries.isEmpty)
                        const Text(
                          'No audit trail records logged yet.',
                          style: TextStyle(fontSize: 12),
                        )
                      else
                        ...data.recentAuditEntries.map(
                          (e) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '[${DateFormat('HH:mm').format(e.timestamp)}] ${e.actorName} (${e.actorRole}) \u2022 ${e.action}: ${e.details}',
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
              const SizedBox(height: 12),
              fl.Localizations.override(
                context: context,
                delegates: const [
                  fl.DefaultMaterialLocalizations.delegate,
                  fl.DefaultWidgetsLocalizations.delegate,
                ],
                child: fl.Material(
                  type: fl.MaterialType.transparency,
                  child: fl.Column(
                    crossAxisAlignment: fl.CrossAxisAlignment.start,
                    children: [
                      fl.Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final tab in const [
                            ('exec', 'Overview & Branches'),
                            ('finance', 'Finance & Ops'),
                            ('security', 'Compliance & Security'),
                            ('all', 'All Business Modules'),
                          ])
                            fl.ChoiceChip(
                              label: fl.Text(
                                tab.$2,
                                style: const fl.TextStyle(
                                  fontSize: 12,
                                  fontWeight: fl.FontWeight.w600,
                                ),
                              ),
                              selected: _section == tab.$1,
                              onSelected: (_) =>
                                  setState(() => _section = tab.$1),
                            ),
                        ],
                      ),
                      const fl.SizedBox(height: 12),
                      if (_section == 'all' || _section == 'exec') ...[
                        Executive360CeoDashboardCard(
                          businessId: widget.store.activeBusiness.id,
                          businessName:
                              widget.store.activeBusiness.businessName,
                          currencyCode: widget.store.currencyCode,
                          branches: widget.store.activeBusiness.branches,
                        ),
                        const fl.SizedBox(height: 12),
                        MultiBranchGovernanceCommandCard(
                          businessId: widget.store.activeBusiness.id,
                          branches: widget.store.activeBusiness.branches,
                        ),
                        const fl.SizedBox(height: 12),
                        CustomerSuccessAdoptionCard(
                          businessId: widget.store.activeBusiness.id,
                          businessName:
                              widget.store.activeBusiness.businessName,
                          branchCount:
                              widget.store.activeBusiness.branches.length,
                        ),
                        const fl.SizedBox(height: 12),
                        BossLanguageAndScorecardConsole(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseBlueprintEditionsCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                      ],
                      if (_section == 'all' || _section == 'finance') ...[
                        EnterpriseAccountingLedgerCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        StatutoryTaxReconciliationCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                          currencyCode: widget.store.currencyCode,
                          grossTaxableSales: widget.store.records
                              .where(
                                (r) =>
                                    r.businessId ==
                                    widget.store.activeBusiness.id,
                              )
                              .fold<double>(0, (s, r) => s + r.totalSalesUGX),
                          taxablePurchases: widget.store.records
                              .where(
                                (r) =>
                                    r.businessId ==
                                    widget.store.activeBusiness.id,
                              )
                              .fold<double>(
                                0,
                                (s, r) => s + r.totalExpensesUGX,
                              ),
                          expectedBatchAmount: widget.store.receipts
                              .where(
                                (r) =>
                                    r.businessId ==
                                    widget.store.activeBusiness.id,
                              )
                              .fold<double>(0, (s, r) => s + r.finalTotalUGX),
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseProcurementGrnCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseTasksApprovalsCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseHrWorkforceCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseCrmPipelineCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseAssetLifecycleCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        ExternalPartnerPortalCard(
                          businessId: widget.store.activeBusiness.id,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseDocumentCenterCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                      ],
                      if (_section == 'all' || _section == 'security') ...[
                        Card(
                          child: ListTile(
                            leading: const fl.Icon(
                              fl.Icons.domain_outlined,
                              color: TmgColors.primaryNavy,
                            ),
                            title: const Text('Corporate SSO'),
                            subtitle: const Text('Enterprise SSO - DEMO'),
                            trailing: const fl.Icon(fl.Icons.chevron_right),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    EnterpriseSsoScreen(store: widget.store),
                              ),
                            ),
                          ),
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseArchitectureConsoleCard(
                          businessId: widget.store.activeBusiness.id,
                          businessName:
                              widget.store.activeBusiness.businessName,
                          bossName: widget.store.activeBusiness.bossName,
                          currencyCode: widget.store.currencyCode,
                          languageCode: widget.store.activeBusiness.language,
                        ),
                        const fl.SizedBox(height: 12),
                        CommercialMarketplaceCard(
                          businessId: widget.store.activeBusiness.id,
                          businessName:
                              widget.store.activeBusiness.businessName,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const SizedBox(height: 12),
                        P3AiGovernanceCard(store: widget.store),
                        const SizedBox(height: 12),
                        P4EcosystemMarketplaceCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseWorkflowAutomationCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseRbacMatrixCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseNotificationCenterCard(
                          businessId: widget.store.activeBusiness.id,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseSecurityMfaCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseApiIntegrationHubCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseRetentionLegalHoldCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseDrAndFieldOpsCard(
                          businessId: widget.store.activeBusiness.id,
                          bossName: widget.store.activeBusiness.bossName,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _govCard({
    required IconData icon,
    required String title,
    required String line1,
    required String line2,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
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
