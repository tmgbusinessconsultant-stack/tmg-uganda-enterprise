// F7 family: docs/families/F7.md
import 'package:flutter/material.dart';
import 'package:flutter/material.dart' as fl;

import '../../core/theme/app_theme.dart';
import '../../core/theme/tmg_components.dart';
import '../../services/governance/executive_governance_engine.dart';
import '../../services/offline/tmg_store.dart';
import '../ai_center/domain/document_permissions.dart';
import '../dashboard/widgets/boss_language_and_scorecard_console.dart';
import '../dashboard/widgets/commercial_marketplace_card.dart';
import '../dashboard/widgets/customer_success_adoption_card.dart';
import '../dashboard/widgets/enterprise_account_treasury_card.dart';
import '../dashboard/widgets/enterprise_accounting_ledger_card.dart';
import '../dashboard/widgets/enterprise_api_integration_hub_card.dart';
import '../dashboard/widgets/enterprise_architecture_console_card.dart';
import '../dashboard/widgets/enterprise_asset_lifecycle_card.dart';
import '../dashboard/widgets/enterprise_blueprint_editions_card.dart';
import '../dashboard/widgets/enterprise_crm_pipeline_card.dart';
import '../dashboard/widgets/enterprise_document_center_card.dart';
import '../dashboard/widgets/enterprise_dr_and_field_ops_card.dart';
import '../dashboard/widgets/enterprise_hr_workforce_card.dart';
import '../dashboard/widgets/enterprise_notification_center_card.dart';
import '../dashboard/widgets/enterprise_procurement_grn_card.dart';
import '../dashboard/widgets/enterprise_rbac_matrix_card.dart';
import '../dashboard/widgets/enterprise_retention_legal_hold_card.dart';
import '../dashboard/widgets/enterprise_security_mfa_card.dart';
import '../dashboard/widgets/enterprise_tasks_approvals_card.dart';
import '../dashboard/widgets/enterprise_workflow_automation_card.dart';
import '../dashboard/widgets/executive_360_ceo_dashboard_card.dart';
import '../dashboard/widgets/external_partner_portal_card.dart';
import '../dashboard/widgets/multi_branch_governance_command_card.dart';
import '../dashboard/widgets/p3_ai_governance_card.dart';
import '../dashboard/widgets/p4_ecosystem_marketplace_card.dart';
import '../dashboard/widgets/statutory_tax_reconciliation_card.dart';
import 'enterprise_sso_screen.dart';
import 'widgets/executive_governance_overview.dart';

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
  static const List<String> _sectionKeys = [
    'exec',
    'finance',
    'security',
    'all',
  ];

  late String _section = _sectionKeys.contains(widget.initialSection)
      ? widget.initialSection
      : 'exec';

  late Future<ExecutiveGovernanceSnapshot> _future =
      ExecutiveGovernanceEngine.evaluate(widget.store);

  void _reload() {
    setState(() {
      _future = ExecutiveGovernanceEngine.evaluate(widget.store);
    });
  }

  int get _selectedNavIndex {
    final idx = _sectionKeys.indexOf(_section);
    return idx < 0 ? 0 : idx;
  }

  @override
  Widget build(BuildContext context) {
    final actor = TmgUserContext.fromStore(widget.store);
    final role = actor.roleCode.trim().toUpperCase();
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

    return TmgAdaptiveShell(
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
      destinations: const [
        TmgNavDestination(
          label: 'Overview',
          icon: Icons.insights_outlined,
          selectedIcon: Icons.insights,
        ),
        TmgNavDestination(
          label: 'Finance & Ops',
          icon: Icons.account_balance_outlined,
          selectedIcon: Icons.account_balance,
        ),
        TmgNavDestination(
          label: 'Security & Risk',
          icon: Icons.shield_outlined,
          selectedIcon: Icons.shield,
        ),
        TmgNavDestination(
          label: 'All Modules',
          icon: Icons.apps_outlined,
          selectedIcon: Icons.apps,
        ),
      ],
      selectedIndex: _selectedNavIndex,
      onDestinationSelected: (idx) => setState(() {
        _section = _sectionKeys[idx];
      }),
      body: FutureBuilder<ExecutiveGovernanceSnapshot>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(TmgSpacing.md),
              child: TmgErrorState(
                message: 'Unable to load Business Governance snapshot.',
                onRetry: _reload,
              ),
            );
          }
          if (!snap.hasData) {
            return const TmgLoadingState(
              message: 'Evaluating enterprise governance snapshot...',
            );
          }

          final data = snap.data!;
          final biz = widget.store.activeBusiness;

          return ListView(
            padding: const EdgeInsets.all(TmgSpacing.md),
            children: [
              TmgEnterprisePageHeader(
                title: biz.businessName,
                subtitle:
                    'Executive Command Center • Role: ${actor.roleCode} • Currency: ${widget.store.currencyCode}',
                contextChips: [
                  TmgStatusBadge(
                    label: '${data.healthScore}/100 ${data.healthLabel}',
                    tone: data.healthScore >= 85
                        ? TmgBadgeTone.positive
                        : data.healthScore >= 65
                        ? TmgBadgeTone.warning
                        : TmgBadgeTone.negative,
                  ),
                ],
              ),
              const SizedBox(height: TmgSpacing.md),
              ExecutiveGovernanceOverview(
                store: widget.store,
                branchId: widget.branchId,
                data: data,
                onReload: _reload,
              ),
              const SizedBox(height: TmgSpacing.md),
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
                        const TmgSectionHeader(
                          title: 'Business Overview & Multi-Branch Governance',
                          subtitle: 'Executive 360 KPIs, branch scorecards & editions',
                        ),
                        const fl.SizedBox(height: 8),
                        Executive360CeoDashboardCard(
                          businessId: biz.id,
                          businessName: biz.businessName,
                          currencyCode: widget.store.currencyCode,
                          branches: biz.branches,
                        ),
                        const fl.SizedBox(height: 12),
                        MultiBranchGovernanceCommandCard(
                          businessId: biz.id,
                          branches: biz.branches,
                        ),
                        const fl.SizedBox(height: 12),
                        CustomerSuccessAdoptionCard(
                          businessId: biz.id,
                          businessName: biz.businessName,
                          branchCount: biz.branches.length,
                        ),
                        const fl.SizedBox(height: 12),
                        BossLanguageAndScorecardConsole(
                          businessId: biz.id,
                          bossName: biz.bossName,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseBlueprintEditionsCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                      ],
                      if (_section == 'all' || _section == 'finance') ...[
                        const TmgSectionHeader(
                          title:
                              'Financial Performance, Workforce & Operations',
                          subtitle: 'Ledger, statutory tax, procurement, HR & controlled documents',
                        ),
                        const fl.SizedBox(height: 8),
                        EnterpriseAccountTreasuryCard(
                          tenantId: biz.id,
                          accountId: 'EA-${biz.id}',
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseAccountingLedgerCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                          currencyCode: widget.store.currencyCode,
                          isDemo: biz.isDemo,
                          canManageAccounting:
                              widget.store.isOwnerRole ||
                              widget.store.isSupervisorRole,
                        ),
                        const fl.SizedBox(height: 12),
                        StatutoryTaxReconciliationCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                          currencyCode: widget.store.currencyCode,
                          grossTaxableSales: widget.store.records
                              .where((r) => r.businessId == biz.id)
                              .fold<double>(0, (s, r) => s + r.totalSalesUGX),
                          taxablePurchases: widget.store.records
                              .where((r) => r.businessId == biz.id)
                              .fold<double>(
                                0,
                                (s, r) => s + r.totalExpensesUGX,
                              ),
                          expectedBatchAmount: widget.store.receipts
                              .where((r) => r.businessId == biz.id)
                              .fold<double>(0, (s, r) => s + r.finalTotalUGX),
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseProcurementGrnCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseTasksApprovalsCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseHrWorkforceCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseCrmPipelineCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseAssetLifecycleCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        ExternalPartnerPortalCard(
                          businessId: biz.id,
                          currencyCode: widget.store.currencyCode,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseDocumentCenterCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                          currentUser: actor,
                          store: widget.store,
                        ),
                        const fl.SizedBox(height: 12),
                      ],
                      if (_section == 'all' || _section == 'security') ...[
                        const TmgSectionHeader(
                          title: 'Risk, Security & Enterprise Integrations',
                          subtitle: 'Corporate SSO, RBAC matrix, MFA, retention & disaster recovery',
                        ),
                        const fl.SizedBox(height: 8),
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
                          businessId: biz.id,
                          businessName: biz.businessName,
                          bossName: biz.bossName,
                          currencyCode: widget.store.currencyCode,
                          languageCode: biz.language,
                        ),
                        const fl.SizedBox(height: 12),
                        CommercialMarketplaceCard(
                          businessId: biz.id,
                          businessName: biz.businessName,
                          bossName: biz.bossName,
                        ),
                        const SizedBox(height: 12),
                        P3AiGovernanceCard(store: widget.store),
                        const SizedBox(height: 12),
                        P4EcosystemMarketplaceCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseWorkflowAutomationCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseRbacMatrixCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseNotificationCenterCard(businessId: biz.id),
                        const fl.SizedBox(height: 12),
                        EnterpriseSecurityMfaCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseApiIntegrationHubCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseRetentionLegalHoldCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
                        ),
                        const fl.SizedBox(height: 12),
                        EnterpriseDrAndFieldOpsCard(
                          businessId: biz.id,
                          bossName: biz.bossName,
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
}
