// F1 family: docs/families/F1.md
import '../partners/post_partner_job_sheet.dart';
import '../../core/localization/language_governance_engine.dart';
import '../../services/analytics/dashboard_intelligence_engine.dart';
import '../../services/analytics/enterprise_effectiveness_scorecard.dart';
import '../../widgets/dashboard_intelligence_approval_sheet.dart';
import '../platform_v2/presentation/subscription_upgrade_dialog.dart';
import '../platform_v2/presentation/billing_center_screen.dart';
import '../../models/catalog_item_model.dart';
import '../../models/pos_receipt_model.dart';
import '../../services/search/global_enterprise_search_service.dart';
import '../../services/security/device_session_service.dart';
import '../platform_v2/presentation/executive_quick_hub_card.dart';
import '../water/water_customer_list_screen.dart';
import '../../core/utils/currency_service.dart';
import '../settings/data_management_screen.dart';
import '../sectors/industry_modules_screen.dart';
import '../sectors/pharmacy_workspace_screen.dart';
import '../sectors/restaurant_workspace_screen.dart';
import '../sectors/school_workspace_screen.dart';
import '../sectors/fuel_workspace_screen.dart';
import '../sectors/agriculture_workspace_screen.dart';
import '../sectors/logistics_workspace_screen.dart';
import '../sectors/service_workspace_screen.dart';
import '../sectors/trade_workspace_screen.dart';
import '../sacco/sacco_management_screen.dart';
import '../rentals/rental_management_screen.dart';
import '../operations/business_operations_screen.dart';
import '../enterprise/bos_enterprise_workspace_screen.dart';
import '../enterprise/executive_governance_center_screen.dart';
import '../enterprise/multi_branch_command_center_screen.dart';
import '../enterprise/enterprise_reporting_hub_screen.dart';
import '../enterprise/ai_executive_copilot_screen.dart';
import '../enterprise/scheduled_executive_digests_screen.dart';
import '../enterprise/external_api_webhooks_screen.dart';
import '../enterprise/role_delegation_screen.dart';
import '../enterprise/enterprise_forecasting_screen.dart';
import '../../services/procurement/procurement_engine.dart';
import '../../services/assets/asset_maintenance_engine.dart';
import '../../services/customers/crm_pipeline_engine.dart';
import '../../services/governance/approval_workflow_engine.dart';

import 'package:flutter/material.dart';

import '../../widgets/tmg_pin_field.dart';

import 'package:share_plus/share_plus.dart';

import '../../core/constants/business_types.dart';
import '../../core/constants/bos_architecture.dart';
import '../../services/analytics/performance_inspector_engine.dart';
import '../../services/analytics/retail_kpi_engine.dart';
import '../../services/analytics/water_kpi_engine.dart';
import '../../services/analytics/pharmacy_kpi_engine.dart';
import '../../services/analytics/restaurant_kpi_engine.dart';
import '../../services/analytics/hardware_kpi_engine.dart';
import '../../services/analytics/sacco_kpi_engine.dart';
import '../../services/analytics/service_kpi_engine.dart';
import '../../services/analytics/rental_kpi_engine.dart';
import '../../services/analytics/school_kpi_engine.dart';
import '../../services/analytics/fuel_kpi_engine.dart';
import '../../services/analytics/agriculture_kpi_engine.dart';
import '../../services/analytics/logistics_kpi_engine.dart';
import '../../services/analytics/closed_loop_workflow_engine.dart';
import '../../core/theme/app_theme.dart';
import '../../services/security/enterprise_rbac_engine.dart';
import '../../services/security/enterprise_role_lifecycle_service.dart';
import '../../core/theme/tmg_components.dart';
import '../../widgets/boss_enterprise_bi_and_docs_card.dart';
import '../../models/business_model.dart';
import '../../models/daily_record_model.dart';
import '../../models/message_model.dart';
import '../../services/exports/consulting_export_service.dart';
import '../../services/offline/alert_engine.dart';
import '../../services/accounts/enterprise_account_ledger_service.dart';
import '../../services/offline/tmg_store.dart';
import '../retail/pos_receipts_customers_sheet.dart';
import '../../widgets/power_bi_chart.dart';
import '../../widgets/tmg_chat_box.dart';

import '../../widgets/tmg_messenger.dart';

part 'boss_dashboard_sections.dart';

class BossDashboardScreen extends StatefulWidget {
  final TmgStore store;
  const BossDashboardScreen({super.key, required this.store});
  @override
  State<BossDashboardScreen> createState() => _BossDashboardScreenState();
}

class _BossDashboardScreenState extends State<BossDashboardScreen> {
  final DateTime _dashboardOpenedAt = DateTime.now();
  bool _loggedDashboardOpen = false;
  @override
  void dispose() {
    DashboardTelemetryEngine.recordSessionDuration(
      businessId: widget.store.activeBusiness.id,
      branchId: _selectedBranchId,
      actorRole: 'BOSS',
      durationMs: DateTime.now().difference(_dashboardOpenedAt).inMilliseconds,
      interactionsCount: 1,
    );
    super.dispose();
  }

  String _selectedBranchId = 'ALL';
  String _executiveTimeframe = 'MONTH';
  String _chatTargetKey = 'ALL';
  int _subTab = 0; // 0 = Overview & BI, 1 = Branches & Team, 2 = Chat & Billing

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    if (!_loggedDashboardOpen) {
      _loggedDashboardOpen = true;
      DashboardTelemetryEngine.recordDashboardOpen(
        businessId: biz.id,
        branchId: _selectedBranchId,
        actorRole: 'BOSS',
        sector: biz.businessType.name,
      );
    }
    final config =
        (BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!);
    final filteredRecords = _selectedBranchId == 'ALL'
        ? widget.store.records
        : widget.store.records
              .where((r) => r.branchId == _selectedBranchId)
              .toList();
    final branchItems = widget.store.itemsForBranch(_selectedBranchId);
    final financials = widget.store.reconciledFinancials(
      branchId: _selectedBranchId,
    );
    final totalSales = financials.netSales;
    final totalExpenses = financials.totalOperatingExpenses;
    final pendingMoMoCount = biz.momoPayments
        .where((p) => !p.isVerified && p.status != 'REJECTED')
        .length;

    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, viewportConstraints) {
          final body = Column(
            children: [
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: TmgColors.onBrand,
                  border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1440),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  constraints: const BoxConstraints(
                                    maxWidth: 165,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: TmgColors.primaryNavy,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    biz.isPersonal
                                        ? 'PERSONAL WALLET'
                                        : config.shortLabel.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: TmgColors.accentGold,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 320,
                                  ),
                                  child: Text(
                                    biz.isPersonal
                                        ? biz.bossName
                                        : '${biz.businessName} \u2022 ${config.ownerHomeTitle}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: TmgColors.primaryNavy,
                                    ),
                                  ),
                                ),
                                if (!biz.isPersonal && biz.branches.length > 1)
                                  Container(
                                    height: 26,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: const Color(0xFFCBD5E1),
                                      ),
                                    ),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 210,
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          isDense: true,
                                          isExpanded: true,
                                          value:
                                              _selectedBranchId == 'ALL' ||
                                                  biz.branches.any(
                                                    (b) =>
                                                        b.id ==
                                                        _selectedBranchId,
                                                  )
                                              ? _selectedBranchId
                                              : 'ALL',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: TmgColors.primaryNavy,
                                          ),
                                          items: [
                                            DropdownMenuItem(
                                              value: 'ALL',
                                              child: Text(
                                                'All ${config.branchLabel}s',
                                              ),
                                            ),
                                            ...biz.branches.map(
                                              (br) => DropdownMenuItem(
                                                value: br.id,
                                                child: Text(
                                                  br.name,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                          ],
                                          onChanged: (v) {
                                            if (v != null) {
                                              setState(
                                                () => _selectedBranchId = v,
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: TmgColors.background,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  child: InkWell(
                                    onTap: () =>
                                        ExecutiveQuickHubCard.openCurrencySheet(
                                          context,
                                          () => setState(() {}),
                                        ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          biz.currencyCode,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: TmgColors.primaryNavy,
                                          ),
                                        ),
                                        const Icon(
                                          Icons.keyboard_arrow_down,
                                          size: 14,
                                          color: TmgColors.primaryNavy,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!biz.isPersonal)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: _buildSectorPosAndTreasuryPulse(
                              biz,
                              config,
                              totalSales,
                            ),
                          ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () {
                                  DashboardTelemetryEngine.recordSearchUsage(
                                    businessId: widget.store.activeBusiness.id,
                                    branchId: _selectedBranchId,
                                    actorRole: 'BOSS',
                                    query: 'open_search',
                                    resultCount: 1,
                                  );
                                  _openGlobalEnterpriseSearch(context);
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: TmgColors.bgLight,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: TmgColors.border),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.search,
                                        size: 16,
                                        color: TmgColors.primaryNavy,
                                      ),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Search customers, stock, receipts',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: TmgColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Stack(
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton.outlined(
                                      onPressed: () async {
                                        final activeBiz =
                                            widget.store.activeBusiness;
                                        DashboardTelemetryEngine.recordCardClick(
                                          businessId: activeBiz.id,
                                          branchId: _selectedBranchId,
                                          actorRole: 'BOSS',
                                          widgetId:
                                              'dashboard_intelligence_sheet',
                                        );
                                        final snap =
                                            await EnterpriseEffectivenessScorecard.evaluate(
                                              activeBiz.id,
                                            );
                                        if (!context.mounted) return;
                                        showModalBottomSheet(
                                          context: context,
                                          isScrollControlled: true,
                                          builder: (_) => Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                      16,
                                                      14,
                                                      16,
                                                      0,
                                                    ),
                                                child: Text(
                                                  'Effectiveness: Layout ${snap.layoutAcceptancePercent}% \u2022 AR ${snap.arabicAdoptionPercent}% \u2022 Self-Heal ${snap.selfHealingSuccessPercent}%',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        TmgColors.primaryNavy,
                                                  ),
                                                ),
                                              ),
                                              DashboardIntelligenceApprovalSheet(
                                                businessId: activeBiz.id,
                                                targetRole: 'BOSS',
                                                actorName: activeBiz.bossName,
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.auto_awesome,
                                        size: 20,
                                        color: TmgColors.primaryNavy,
                                      ),
                                      tooltip: 'AI Layout & Effectiveness',
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton.outlined(
                                      onPressed: () =>
                                          _openNotificationHub(context),
                                      icon: const Icon(
                                        Icons.notifications_active_outlined,
                                        size: 20,
                                        color: TmgColors.primaryNavy,
                                      ),
                                      tooltip: 'Notification Center',
                                    ),
                                  ],
                                ),
                                if (widget.store.unreadNotificationCount > 0)
                                  Positioned(
                                    right: 6,
                                    top: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: TmgColors.statusRed,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '${widget.store.unreadNotificationCount}',
                                        style: const TextStyle(
                                          color: TmgColors.onBrand,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Builder(
                          builder: (context) {
                            final activeTab = biz.isPersonal && _subTab == 1
                                ? 0
                                : _subTab;
                            final tabs = biz.isPersonal
                                ? const [
                                    (
                                      value: 0,
                                      label: 'My Wallet',
                                      icon: Icons.account_balance_wallet,
                                    ),
                                    (
                                      value: 2,
                                      label: 'Coach & Plan',
                                      icon: Icons.auto_awesome,
                                    ),
                                  ]
                                : const [
                                    (
                                      value: 0,
                                      label: 'Overview',
                                      icon: Icons.insights,
                                    ),
                                    (
                                      value: 3,
                                      label: 'Suite',
                                      icon: Icons.grid_view_rounded,
                                    ),
                                    (
                                      value: 1,
                                      label: 'Team',
                                      icon: Icons.groups,
                                    ),
                                    (
                                      value: 2,
                                      label: 'Chat',
                                      icon: Icons.forum,
                                    ),
                                  ];
                            return Align(
                              alignment: Alignment.centerLeft,
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: tabs.map((t) {
                                    final selected = activeTab == t.value;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ChoiceChip(
                                        avatar: Icon(
                                          t.icon,
                                          size: 16,
                                          color: selected
                                              ? TmgColors.onBrand
                                              : TmgColors.primaryNavy,
                                        ),
                                        label: Text(
                                          t.label,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: selected
                                                ? TmgColors.onBrand
                                                : TmgColors.primaryNavy,
                                          ),
                                        ),
                                        selected: selected,
                                        selectedColor: TmgColors.primaryNavy,
                                        backgroundColor: TmgColors.bgLight,
                                        visualDensity: VisualDensity.compact,
                                        onSelected: (_) =>
                                            setState(() => _subTab = t.value),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1440),
                    child: ListView(
                      padding: EdgeInsets.all(
                        MediaQuery.sizeOf(context).width >= 840 ? 24 : 16,
                      ),
                      children: [
                        if (biz.isPersonal) ...[
                          _buildPersonalWorkspaceHub(
                            context,
                            biz,
                            totalSales,
                            totalExpenses,
                          ),
                          const SizedBox(height: 10),
                        ] else
                          ExecutiveQuickHubCard(
                            store: widget.store,
                            selectedBranchId: _selectedBranchId,
                            onSelectBranch: (id) =>
                                setState(() => _selectedBranchId = id),
                            onOpenBranchesTab: () =>
                                setState(() => _subTab = 1),
                            onCurrencyChanged: () => setState(() {}),
                            showHeader: false,
                            showActions: _subTab != 0,
                          ),
                        if (widget.store.shouldShowBroadcastAdFor(biz.id))
                          Card(
                            color: TmgColors.primaryNavy,
                            child: ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.campaign,
                                color: TmgColors.accentGold,
                              ),
                              title: Text(
                                'TMG PLATFORM ANNOUNCEMENT',
                                style: TextStyle(
                                  color: TmgColors.executiveGold,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                              subtitle: Text(
                                widget.store.clientBroadcastAd,
                                style: const TextStyle(
                                  color: TmgColors.onBrand,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: IconButton(
                                tooltip: 'Dismiss announcement',
                                icon: const Icon(
                                  Icons.close,
                                  color: TmgColors.onBrandMuted,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    widget.store.dismissBroadcastAdFor(biz.id),
                              ),
                            ),
                          ),
                        if (biz.hasActivePriceNotice)
                          Card(
                            color: TmgColors.warningSurface,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.campaign,
                                    color: TmgColors.warning,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      biz.pendingPriceNotice!,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (!biz.isBlocked &&
                            widget.store.recentlyUnlockedBusinessIds.contains(
                              biz.id,
                            ))
                          Card(
                            color: TmgColors.statusGreen,
                            child: ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.lock_open,
                                color: TmgColors.onBrand,
                              ),
                              title: const Text(
                                'ACCOUNT UNLOCKED BY TMG ADMIN',
                                style: TextStyle(
                                  color: TmgColors.onBrand,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                              subtitle: Text(
                                'Full POS sales & branch operations have been restored. Thank you for partnering with TMG!',
                                style: TextStyle(
                                  color: TmgColors.onBrand,
                                  fontSize: 11,
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: TmgColors.onBrand,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    widget.store.dismissUnlockNotice(biz.id),
                              ),
                            ),
                          ),
                        if (biz.isBlocked)
                          Card(
                            color: TmgColors.statusRed,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      widget.store.isGlobalMarket
                                          ? 'SHOP BLOCKED: Pay TMG balance via PayPal / Card to unlock sales entry.'
                                          : 'SHOP BLOCKED: Pay TMG balance via MTN MoMo to unlock sales entry.',
                                      style: TextStyle(
                                        color: TmgColors.onBrand,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TmgColors.surface,
                                      foregroundColor: TmgColors.statusRed,
                                    ),
                                    onPressed: () =>
                                        _showSubmitMoMoDialog(context, biz),
                                    child: Text('Pay / Unlock'),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // SUB-TAB 0: OVERVIEW, SALES & PROFIT ANALYTICS
                        if (_subTab == 0) ...[
                          if (BosGovernanceGuard.isModuleAllowed(
                            biz.businessType,
                            'water',
                          ))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TmgColors.primaryNavy,
                                  foregroundColor: TmgColors.onBrand,
                                ),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => WaterCustomerListScreen(
                                      store: widget.store,
                                      defaultBranchId: _selectedBranchId,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.water_drop, size: 16),
                                label: Text(
                                  'Water Utility (${widget.store.waterCustomersForActiveCompany().length})',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),

                          Builder(
                            builder: (context) {
                              final selectedBranchName =
                                  _selectedBranchId == 'ALL'
                                  ? 'All Branches (${biz.branches.length})'
                                  : biz.branches
                                        .where((b) => b.id == _selectedBranchId)
                                        .map((b) => b.name)
                                        .fold<String>(
                                          'Selected Branch',
                                          (_, name) => name,
                                        );
                              final periodDays = switch (_executiveTimeframe) {
                                'TODAY' => 1,
                                'WEEK' => 7,
                                'YEAR' => 365,
                                _ => 30,
                              };
                              final periodShortLabel =
                                  switch (_executiveTimeframe) {
                                    'TODAY' => 'Today',
                                    'WEEK' => '7D',
                                    'YEAR' => '1Y',
                                    _ => '30D',
                                  };
                              final now30 = DateTime.now();
                              final d30 = now30.subtract(
                                Duration(days: periodDays),
                              );
                              final d60 = now30.subtract(
                                Duration(days: periodDays * 2),
                              );
                              final cur = widget.store.reconciledFinancials(
                                branchId: _selectedBranchId,
                                from: d30,
                                to: now30,
                              );
                              final prev = widget.store.reconciledFinancials(
                                branchId: _selectedBranchId,
                                from: d60,
                                to: d30,
                              );
                              String delta(
                                double c,
                                double p, {
                                bool invert = false,
                              }) {
                                if (p == 0) {
                                  return c == 0
                                      ? 'No change vs prior $periodShortLabel'
                                      : 'New vs prior $periodShortLabel';
                                }
                                final pct = (c - p) / p.abs() * 100;
                                return '${pct >= 0 ? '\u25B2' : '\u25BC'} ${pct.abs().toStringAsFixed(1)}% vs prior $periodShortLabel';
                              }

                              final lowStock = branchItems
                                  .where((i) => i.isLowStock)
                                  .length;
                              bool? deltaGood(
                                double c,
                                double p, {
                                bool invert = false,
                              }) {
                                if (p == 0) return null;
                                final pct = (c - p) / p.abs() * 100;
                                return invert ? pct <= 0 : pct >= 0;
                              }

                              List<double> dailySpark(bool sales) {
                                final today = DateTime(
                                  now30.year,
                                  now30.month,
                                  now30.day,
                                );
                                return List.generate(14, (i) {
                                  final day = today.subtract(
                                    Duration(days: 13 - i),
                                  );
                                  return widget.store.records
                                      .where(
                                        (r) =>
                                            (_selectedBranchId == 'ALL' ||
                                                r.branchId ==
                                                    _selectedBranchId) &&
                                            r.date.year == day.year &&
                                            r.date.month == day.month &&
                                            r.date.day == day.day,
                                      )
                                      .fold<double>(
                                        0,
                                        (s, r) =>
                                            s +
                                            (sales
                                                ? r.totalSalesUGX
                                                : r.totalExpensesUGX),
                                      );
                                });
                              }

                              final cards = [
                                TmgKpiCard(
                                  label: 'SALES \u00B7 30D',
                                  value: TmgFormat.kpiMoney(
                                    widget.store.currencyCode,
                                    cur.netSales,
                                  ),
                                  deltaLabel: delta(
                                    cur.netSales,
                                    prev.netSales,
                                  ),
                                  deltaGood: deltaGood(
                                    cur.netSales,
                                    prev.netSales,
                                  ),
                                  sparkValues: dailySpark(true),
                                ),
                                TmgKpiCard(
                                  label: cur.hasCogsData
                                      ? 'OPERATING PROFIT \u00B7 30D'
                                      : 'PROFIT (NO COGS) \u00B7 30D',
                                  value: TmgFormat.kpiMoney(
                                    widget.store.currencyCode,
                                    cur.operatingProfit,
                                  ),
                                  deltaLabel: cur.hasCogsData
                                      ? delta(
                                          cur.operatingProfit,
                                          prev.operatingProfit,
                                        )
                                      : 'No POS cost data in period',
                                  deltaGood: cur.hasCogsData
                                      ? deltaGood(
                                          cur.operatingProfit,
                                          prev.operatingProfit,
                                        )
                                      : false,
                                ),
                                TmgKpiCard(
                                  label: 'EXPENSES \u00B7 30D',
                                  value: TmgFormat.kpiMoney(
                                    widget.store.currencyCode,
                                    cur.totalOperatingExpenses,
                                  ),
                                  deltaLabel: delta(
                                    cur.totalOperatingExpenses,
                                    prev.totalOperatingExpenses,
                                    invert: true,
                                  ),
                                  deltaGood: deltaGood(
                                    cur.totalOperatingExpenses,
                                    prev.totalOperatingExpenses,
                                    invert: true,
                                  ),
                                  sparkValues: dailySpark(false),
                                ),
                                if (biz.businessType == BusinessType.retail ||
                                    biz.businessType == BusinessType.custom)
                                  () {
                                    final rk = RetailKpiEngine.compute(
                                      branchItems,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'STOCKOUT RATE',
                                      value: pc(rk.stockoutRate),
                                      deltaLabel:
                                          '${rk.outOfStockSkus}/${rk.trackedSkus} SKUs out \u00B7 Sell-through ${pc(rk.sellThrough)}',
                                      deltaGood: rk.stockoutRate <= 0.02,
                                      valueColor: rk.stockoutRate > 0.02
                                          ? TmgColors.negative
                                          : TmgColors.positive,
                                    );
                                  }()
                                else if (biz.businessType ==
                                    BusinessType.logistics)
                                  () {
                                    final lk = LogisticsKpiEngine.compute(
                                      widget.store.receiptsForBranch(
                                        _selectedBranchId,
                                      ),
                                      operatingCost: cur.totalOperatingExpenses,
                                      trips: widget.store.trips,
                                      vehicles:
                                          widget.store.fleetVehicles.length,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'CONTRIBUTION MARGIN',
                                      value: pc(lk.contributionMargin),
                                      deltaLabel:
                                          'Rev/trip ${lk.revenuePerTrip.toStringAsFixed(0)} \u00B7 Cost ratio ${pc(lk.costRatio)}',
                                      deltaGood: lk.contributionMargin >= 0.3,
                                      valueColor: lk.contributionMargin >= 0.3
                                          ? TmgColors.positive
                                          : TmgColors.negative,
                                    );
                                  }()
                                else if (biz.businessType ==
                                    BusinessType.agriculture)
                                  () {
                                    final ak = AgricultureKpiEngine.compute(
                                      branchItems,
                                      plots: widget.store.farmPlots,
                                      records: widget.store.farmRecords,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'SPOILAGE EXPOSURE \u226490D',
                                      value: pc(ak.spoilageExposure),
                                      deltaLabel:
                                          'Margin ${pc(ak.grossMarginPct)} \u00B7 Stockout ${pc(ak.stockoutRate)}',
                                      deltaGood: ak.spoilageExposure <= 0.05,
                                      valueColor: ak.spoilageExposure > 0.05
                                          ? TmgColors.negative
                                          : TmgColors.positive,
                                    );
                                  }()
                                else if (biz.businessType == BusinessType.fuel)
                                  () {
                                    final fk = FuelKpiEngine.compute(
                                      branchItems,
                                      shifts: widget.store.fuelShifts,
                                      pumps: widget.store.fuelPumps,
                                      from: d30,
                                      to: now30,
                                    );
                                    return TmgKpiCard(
                                      label: 'MARGIN PER LITRE',
                                      value: fk.marginPerLitre.toStringAsFixed(
                                        0,
                                      ),
                                      deltaLabel:
                                          '${fk.litresSold.toStringAsFixed(0)} L sold \u00B7 Cover ${fk.daysCover.toStringAsFixed(1)}d',
                                      deltaGood:
                                          fk.marginPerLitre > 0 &&
                                          fk.grossShortfallPct <= 0.005,
                                      valueColor: fk.marginPerLitre > 0
                                          ? TmgColors.positive
                                          : TmgColors.negative,
                                    );
                                  }()
                                else if (biz.businessType ==
                                    BusinessType.school)
                                  () {
                                    final ck = SchoolKpiEngine.compute(
                                      widget.store.schoolStudents,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'FEE COLLECTION RATE',
                                      value: pc(ck.collectionRate),
                                      deltaLabel:
                                          '${ck.students} students \u00B7 Fully paid ${pc(ck.fullyPaidShare)}',
                                      deltaGood: ck.collectionRate >= 0.9,
                                      valueColor: ck.collectionRate >= 0.9
                                          ? TmgColors.positive
                                          : TmgColors.negative,
                                    );
                                  }()
                                else if (biz.businessType ==
                                    BusinessType.rentals)
                                  () {
                                    final rk3 = RentalKpiEngine.compute(
                                      widget.store.rentalUnits,
                                      payments: widget.store.rentPayments,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'OCCUPANCY RATE',
                                      value: pc(rk3.occupancy),
                                      deltaLabel:
                                          '${rk3.occupied}/${rk3.units} units \u00B7 Collection ${pc(rk3.collectionRate)}',
                                      deltaGood: rk3.occupancy >= 0.9,
                                      valueColor: rk3.occupancy >= 0.9
                                          ? TmgColors.positive
                                          : TmgColors.negative,
                                    );
                                  }()
                                else if (biz.businessType ==
                                    BusinessType.service)
                                  () {
                                    final vk = ServiceKpiEngine.compute(
                                      widget.store.receiptsForBranch(
                                        _selectedBranchId,
                                      ),
                                      from: d30,
                                      to: now30,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label:
                                          'REPEAT CLIENT RATE \u00B7 30D JOBS',
                                      value: pc(vk.repeatRate),
                                      deltaLabel:
                                          'Avg ticket ${vk.avgTicket.toStringAsFixed(0)} \u00B7 ${vk.jobsPerDay.toStringAsFixed(1)} jobs/day',
                                      deltaGood: vk.repeatRate >= 0.4,
                                      valueColor: vk.repeatRate >= 0.4
                                          ? TmgColors.positive
                                          : TmgColors.negative,
                                    );
                                  }()
                                else if (biz.businessType == BusinessType.sacco)
                                  () {
                                    final sk = SaccoKpiEngine.compute(
                                      widget.store.saccoMembers,
                                      widget.store.saccoLoans,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'PAR30',
                                      value: pc(sk.par30),
                                      deltaLabel:
                                          'L/D ${pc(sk.loanToDeposit)} \u00B7 Liquidity ${pc(sk.liquidity)}',
                                      deltaGood: sk.par30 <= 0.05,
                                      valueColor: sk.par30 > 0.05
                                          ? TmgColors.negative
                                          : TmgColors.positive,
                                    );
                                  }()
                                else if (biz.businessType ==
                                    BusinessType.hardware)
                                  () {
                                    final hk = HardwareKpiEngine.compute(
                                      branchItems,
                                      widget.store.receiptsForBranch(
                                        _selectedBranchId,
                                      ),
                                      periodSales: cur.netSales,
                                      from: d30,
                                      to: now30,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'GMROI',
                                      value: hk.base.gmroi.toStringAsFixed(2),
                                      deltaLabel:
                                          'Turnover ${hk.base.turnover.toStringAsFixed(2)}x \u00B7 Dead ${pc(hk.deadStockShare)}',
                                      deltaGood: hk.base.gmroi >= 1,
                                      valueColor: hk.base.gmroi >= 1
                                          ? TmgColors.positive
                                          : TmgColors.negative,
                                    );
                                  }()
                                else if (biz.businessType ==
                                    BusinessType.restaurant)
                                  () {
                                    final rk2 = RestaurantKpiEngine.compute(
                                      netSales: cur.netSales,
                                      foodCost: cur.cogs,
                                      orders: widget.store
                                          .receiptsForBranch(_selectedBranchId)
                                          .where(
                                            (e) =>
                                                e.status ==
                                                    ReceiptStatus.completed &&
                                                !e.createdAt.isBefore(d30) &&
                                                !e.createdAt.isAfter(now30),
                                          )
                                          .length,
                                      labourCost: widget.store
                                          .payrollPaidBetween(d30, now30),
                                      wasteCost: widget.store.wasteCostBetween(
                                        d30,
                                        now30,
                                      ),
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'PRIME COST \u00B7 30D',
                                      value: cur.hasCogsData
                                          ? pc(rk2.primeCostPct)
                                          : 'No COGS',
                                      deltaLabel:
                                          'Food ${pc(rk2.foodCostPct)} (28-35%) \u00B7 Labour ${pc(rk2.labourPct)} (25-35%)',
                                      deltaGood: rk2.primeCostPct <= 0.65,
                                      valueColor: rk2.primeCostPct > 0.65
                                          ? TmgColors.negative
                                          : TmgColors.positive,
                                    );
                                  }()
                                else if (biz.businessType ==
                                    BusinessType.pharmacy)
                                  () {
                                    final pk = PharmacyKpiEngine.compute(
                                      branchItems,
                                      prescriptions: widget.store.prescriptions,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'EXPIRY EXPOSURE \u226490D',
                                      value: pc(pk.expiryExposure),
                                      deltaLabel:
                                          'Fill ${pk.fillRate == null ? 'no Rx yet' : pc(pk.fillRate!)} \u00B7 Stockout ${pc(pk.base.stockoutRate)}',
                                      deltaGood:
                                          pk.expiryExposure <= 0.05 &&
                                          pk.expiredShare == 0,
                                      valueColor: pk.expiryExposure > 0.05
                                          ? TmgColors.negative
                                          : TmgColors.positive,
                                    );
                                  }()
                                else if (biz.businessType == BusinessType.water)
                                  () {
                                    final wk = WaterKpiEngine.compute(
                                      widget.store.waterBillsForActiveCompany(),
                                      operatingCost: cur.totalOperatingExpenses,
                                      producedVolumeM3:
                                          widget.store.totalProducedVolumeM3 > 0
                                          ? widget.store.totalProducedVolumeM3
                                          : null,
                                    );
                                    String pc(double v) =>
                                        '${(v * 100).toStringAsFixed(1)}%';
                                    return TmgKpiCard(
                                      label: 'COLLECTION EFFICIENCY',
                                      value: pc(wk.collectionEfficiency),
                                      deltaLabel:
                                          'Overdue ${pc(wk.overdueShare)} \u00B7 Billed ${wk.billedVolumeM3.toStringAsFixed(1)} m3',
                                      deltaGood: wk.collectionEfficiency >= 0.9,
                                      valueColor: wk.collectionEfficiency >= 0.9
                                          ? TmgColors.positive
                                          : TmgColors.negative,
                                    );
                                  }()
                                else
                                  TmgKpiCard(
                                    label: 'LOW STOCK',
                                    value: '$lowStock',
                                    deltaLabel:
                                        'of ${branchItems.length} SKUs \u00B7 $pendingMoMoCount MoMo pending',
                                    deltaGood: lowStock == 0,
                                    valueColor: lowStock > 0
                                        ? TmgColors.negative
                                        : TmgColors.positive,
                                  ),
                              ];
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: TmgColors.onBrand,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: TmgColors.borderSubtle,
                                      ),
                                    ),
                                    child: Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 12,
                                      runSpacing: 6,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.verified_outlined,
                                              size: 16,
                                              color: TmgColors.executiveGreen,
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                'EXECUTIVE LEDGER \u2022 $selectedBranchName ($periodShortLabel)',
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: TmgColors.deepNavy,
                                                  letterSpacing: 0.3,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Wrap(
                                          key: const Key(
                                            'executive_timeframe_slicer',
                                          ),
                                          spacing: 4,
                                          runSpacing: 4,
                                          children:
                                              const [
                                                ('TODAY', 'Today'),
                                                ('WEEK', '7D'),
                                                ('MONTH', '30D'),
                                                ('YEAR', '1Y'),
                                              ].map((entry) {
                                                final selected =
                                                    _executiveTimeframe ==
                                                    entry.$1;
                                                return InkWell(
                                                  key: Key(
                                                    'exec_slicer_${entry.$1}',
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  onTap: () => setState(
                                                    () => _executiveTimeframe =
                                                        entry.$1,
                                                  ),
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 4,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: selected
                                                          ? TmgColors
                                                                .primaryNavy
                                                          : TmgColors.bgLight,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      entry.$2,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: selected
                                                            ? TmgColors.onBrand
                                                            : TmgColors
                                                                  .deepNavy,
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }).toList(),
                                        ),
                                        Text(
                                          'Last 30 days vs prior 30',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: TmgColors.textMuted,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final textScale = MediaQuery.textScalerOf(
                                        context,
                                      ).scale(1.0);
                                      final isDesktop =
                                          constraints.maxWidth >= 840;
                                      final isCompactPhone =
                                          constraints.maxWidth < 380 ||
                                          textScale > 1.25;
                                      if (isDesktop) {
                                        return Row(
                                          children: [
                                            for (
                                              int i = 0;
                                              i < cards.length;
                                              i++
                                            ) ...[
                                              if (i > 0)
                                                const SizedBox(width: 12),
                                              Expanded(child: cards[i]),
                                            ],
                                          ],
                                        );
                                      }
                                      if (isCompactPhone) {
                                        return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            for (
                                              int i = 0;
                                              i < cards.length;
                                              i++
                                            ) ...[
                                              if (i > 0)
                                                const SizedBox(height: 10),
                                              cards[i],
                                            ],
                                          ],
                                        );
                                      }
                                      return Column(
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(child: cards[0]),
                                              const SizedBox(width: 10),
                                              Expanded(child: cards[1]),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              Expanded(child: cards[2]),
                                              const SizedBox(width: 10),
                                              Expanded(child: cards[3]),
                                            ],
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          if (!biz.isPersonal)
                            ExecutiveQuickHubCard(
                              store: widget.store,
                              selectedBranchId: _selectedBranchId,
                              onSelectBranch: (id) =>
                                  setState(() => _selectedBranchId = id),
                              onOpenBranchesTab: () =>
                                  setState(() => _subTab = 1),
                              onCurrencyChanged: () => setState(() {}),
                              showHeader: false,
                            ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.only(
                                  top: 4,
                                  bottom: 6,
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.insights_rounded,
                                      size: 16,
                                      color: TmgColors.primaryNavy,
                                    ),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'BUSINESS PERFORMANCE & ANALYTICS',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: TmgColors.deepNavy,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PowerBiSuite(
                                store: widget.store,
                                branchId: _selectedBranchId,
                                initialTimeframe: _executiveTimeframe,
                                onTimeframeChanged: (tf) {
                                  if (_executiveTimeframe != tf) {
                                    setState(() => _executiveTimeframe = tf);
                                  }
                                },
                                hideDuplicateKpis: true,
                              ),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.only(
                                  top: 4,
                                  bottom: 6,
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.description_outlined,
                                      size: 16,
                                      color: TmgColors.accentGold,
                                    ),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'REPORTS & EXECUTIVE DOCUMENTS',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: TmgColors.deepNavy,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              BossEnterpriseBiAndDocsCard(
                                store: widget.store,
                                businessId: biz.id,
                                businessName: biz.businessName.trim().isNotEmpty
                                    ? biz.businessName.trim()
                                    : biz.bossName,
                                totalSales: totalSales,
                                totalExpenses: totalExpenses,
                                recordCount: filteredRecords.length,
                                workerCount: biz.branches.fold<int>(
                                  0,
                                  (s, br) => s + br.workers.length,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Builder(
                            builder: (ctx) {
                              final pendingPos =
                                  ProcurementEngine.requisitionsForBusiness(
                                        biz.id,
                                      )
                                      .where(
                                        (r) =>
                                            r.stage !=
                                                ProcurementStage
                                                    .invoicedAndPaid &&
                                            r.stage !=
                                                ProcurementStage.rejected,
                                      )
                                      .length;
                              final dueAssets =
                                  AssetMaintenanceEngine.assetsForBusiness(
                                        biz.id,
                                      )
                                      .where(
                                        (a) =>
                                            a.status !=
                                                AssetOperationalStatus
                                                    .operational ||
                                            a.isServiceOverdue,
                                      )
                                      .length;
                              final openLeads =
                                  CrmPipelineEngine.opportunitiesForBusiness(
                                        biz.id,
                                      )
                                      .where(
                                        (l) =>
                                            !l.isWon &&
                                            l.stage != CrmLeadStage.lost,
                                      )
                                      .length;
                              final waitingApprovals =
                                  ApprovalWorkflowEngine.requestsForBusiness(
                                        biz.id,
                                      )
                                      .where(
                                        (a) =>
                                            a.status ==
                                            ApprovalDecisionStatus.pending,
                                      )
                                      .length;
                              if (pendingPos +
                                      dueAssets +
                                      openLeads +
                                      waitingApprovals ==
                                  0) {
                                return const SizedBox.shrink();
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'ACTION REQUIRED TODAY',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        if (pendingPos > 0)
                                          ActionChip(
                                            avatar: const Icon(
                                              Icons.shopping_bag,
                                              size: 16,
                                              color: TmgColors.primaryNavy,
                                            ),
                                            label: Text(
                                              'Open Procurement: $pendingPos',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            onPressed: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    BosEnterpriseWorkspaceScreen(
                                                      store: widget.store,
                                                      branchId:
                                                          _selectedBranchId,
                                                      initialTab:
                                                          BosEnterpriseTab
                                                              .procurement,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        const SizedBox(width: 6),
                                        if (dueAssets > 0)
                                          ActionChip(
                                            avatar: const Icon(
                                              Icons.build_circle,
                                              size: 16,
                                              color: TmgColors.warning,
                                            ),
                                            label: Text(
                                              'Assets Due: $dueAssets',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            onPressed: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    BosEnterpriseWorkspaceScreen(
                                                      store: widget.store,
                                                      branchId:
                                                          _selectedBranchId,
                                                      initialTab:
                                                          BosEnterpriseTab
                                                              .assets,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        const SizedBox(width: 6),
                                        if (openLeads > 0)
                                          ActionChip(
                                            avatar: const Icon(
                                              Icons.filter_alt,
                                              size: 16,
                                              color: TmgColors.statusGreen,
                                            ),
                                            label: Text(
                                              'Open Leads: $openLeads',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            onPressed: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    BosEnterpriseWorkspaceScreen(
                                                      store: widget.store,
                                                      branchId:
                                                          _selectedBranchId,
                                                      initialTab:
                                                          BosEnterpriseTab.crm,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        const SizedBox(width: 6),
                                        if (waitingApprovals > 0)
                                          ActionChip(
                                            avatar: const Icon(
                                              Icons.verified_user,
                                              size: 16,
                                              color: TmgColors.info,
                                            ),
                                            label: Text(
                                              'Approvals Waiting: $waitingApprovals',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            onPressed: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    BosEnterpriseWorkspaceScreen(
                                                      store: widget.store,
                                                      branchId:
                                                          _selectedBranchId,
                                                      initialTab:
                                                          BosEnterpriseTab
                                                              .approvals,
                                                    ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          Builder(
                            builder: (ctx) {
                              final verdicts =
                                  PerformanceInspectorEngine.inspect(
                                    widget.store,
                                  );
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (verdicts.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.only(bottom: 6),
                                      child: Text(
                                        'No actions required today.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: TmgColors.textMuted,
                                        ),
                                      ),
                                    ),
                                  ...verdicts
                                      .take(2)
                                      .map(
                                        (v) => Card(
                                          color:
                                              v.severity ==
                                                  InspectorSeverity.critical
                                              ? TmgColors.negativeSurface
                                              : v.severity ==
                                                    InspectorSeverity.warning
                                              ? TmgColors.warningSurface
                                              : TmgColors.infoSurface,
                                          child: Padding(
                                            padding: const EdgeInsets.all(10),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Icon(
                                                      v.severity ==
                                                              InspectorSeverity
                                                                  .critical
                                                          ? Icons
                                                                .warning_amber_rounded
                                                          : v.severity ==
                                                                InspectorSeverity
                                                                    .warning
                                                          ? Icons.bolt
                                                          : Icons.auto_graph,
                                                      size: 20,
                                                      color:
                                                          TmgColors.primaryNavy,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Expanded(
                                                      child: Text(
                                                        v.headline,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 13,
                                                        ),
                                                      ),
                                                    ),
                                                    Text(
                                                      v.financialImpactLabel,
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: TmgColors
                                                            .statusGreen,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  v.recommendation,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        TmgColors.textPrimary,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Align(
                                                  alignment:
                                                      Alignment.centerRight,
                                                  child: ElevatedButton.icon(
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor:
                                                          TmgColors.primaryNavy,
                                                      foregroundColor:
                                                          TmgColors.onBrand,
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                            vertical: 8,
                                                          ),
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                    ),
                                                    onPressed: () {
                                                      final res =
                                                          ClosedLoopWorkflowEngine.executeVerdict(
                                                            widget.store,
                                                            v,
                                                          );
                                                      setState(() {});
                                                      showDialog(
                                                        context: context,
                                                        builder: (dCtx) => AlertDialog(
                                                          title: Text(
                                                            res.documentTitle,
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 14,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                ),
                                                          ),
                                                          content: SingleChildScrollView(
                                                            child: Text(
                                                              res.documentBody,
                                                              style:
                                                                  const TextStyle(
                                                                    fontFamily: 'monospace',
                                                                    fontSize:
                                                                        12,
                                                                  ),
                                                            ),
                                                          ),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                    dCtx,
                                                                  ),
                                                              child: const Text(
                                                                'Done',
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    },
                                                    icon: const Icon(
                                                      Icons.play_circle_fill,
                                                      size: 16,
                                                    ),
                                                    label: Text(
                                                      v.documentActionLabel,
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                ],
                              );
                            },
                          ),
                          if ((config.defaultTrackStock ||
                                  config.trackExpiry) &&
                              AlertEngine.evaluateAlerts(
                                business: biz,
                                records: filteredRecords,
                                items: branchItems,
                              ).isNotEmpty) ...[
                            const SizedBox(height: 12),
                            const Text(
                              'STOCK & EXPIRY ALERTS',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (AlertEngine.evaluateAlerts(
                              business: biz,
                              records: filteredRecords,
                              items: branchItems,
                            ).isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 6),
                                child: Text(
                                  'No stock or expiry alerts.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: TmgColors.textMuted,
                                  ),
                                ),
                              ),
                            ...AlertEngine.evaluateAlerts(
                                  business: biz,
                                  records: filteredRecords,
                                  items: branchItems,
                                )
                                .take(5)
                                .map(
                                  (a) => Card(
                                    color: a.severity == 'RED'
                                        ? TmgColors.negativeSurface
                                        : a.severity == 'YELLOW'
                                        ? TmgColors.warningSurface
                                        : TmgColors.infoSurface,
                                    child: ListTile(
                                      dense: true,
                                      leading: Icon(
                                        Icons.notifications_active,
                                        color: a.severity == 'RED'
                                            ? TmgColors.statusRed
                                            : TmgColors.accentGold,
                                      ),
                                      title: Text(
                                        a.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                      subtitle: Text(
                                        a.message,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ),
                                ),
                          ],
                        ],
                        // SUB-TAB 1: BRANCHES, STAFF PIN CONTROL & AUDIT LOG
                        // SUB-TAB 3: SUITE & OPERATIONS COMMAND CENTER (ALL 14 TOOLS ORGANIZED)
                        if (_subTab == 3) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  TmgColors.primaryNavy,
                                  Color(0xFF1E3A5F),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.grid_view_rounded,
                                  color: TmgColors.executiveGold,
                                  size: 24,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Executive Operations & Enterprise Suite',
                                        style: TextStyle(
                                          color: TmgColors.onBrand,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        '${biz.businessName} \u2022 All daily operations, BI reporting, governance & AI tools in one organized hub',
                                        style: const TextStyle(
                                          color: TmgColors.onBrandMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'CATEGORY 1: SALES, OPERATIONS & WORKSPACES',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: TmgColors.textSecondary,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.receipt_long,
                                  title: 'Receipts & Clients',
                                  subtitle:
                                      '${widget.store.receiptsForBranch(_selectedBranchId).length} receipts',
                                  color: TmgColors.primaryNavy,
                                  onTap: () => showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    builder: (_) =>
                                        PosReceiptsAndCustomersSheet(
                                          store: widget.store,
                                          branchId: _selectedBranchId,
                                        ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.business_center,
                                  title: 'Operations & HR',
                                  subtitle: 'Suppliers, Expenses, Payroll',
                                  color: TmgColors.positive,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => BusinessOperationsScreen(
                                        store: widget.store,
                                        branchId: _selectedBranchId,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.apps_rounded,
                                  title: '${config.title} Workspace',
                                  subtitle: SubSectorProfile.profilesForSector(
                                    biz.businessType,
                                  ).first.operationsTabLabel,
                                  color: TmgColors.info,
                                  onTap: () =>
                                      _openSectorWorkspace(context, biz),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.ios_share,
                                  title: 'Export & Share',
                                  subtitle: 'WhatsApp, PDF & Excel',
                                  color: TmgColors.statusGreen,
                                  onTap: () => _openModulesAndExportsSheet(
                                    context,
                                    biz,
                                    filteredRecords,
                                    branchItems,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'CATEGORY 2: ENTERPRISE, GOVERNANCE & REPORTING',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: TmgColors.textSecondary,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.account_tree_rounded,
                                  title: 'Enterprise BOS Suite',
                                  subtitle:
                                      'Procurement, Assets, CRM & Approvals',
                                  color: TmgColors.info,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          BosEnterpriseWorkspaceScreen(
                                            store: widget.store,
                                            branchId: _selectedBranchId,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.shield_outlined,
                                  title: 'Governance Center',
                                  subtitle: 'Health Score, Backup & Audit',
                                  color: TmgColors.textDark,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          ExecutiveGovernanceCenterScreen(
                                            store: widget.store,
                                            branchId: _selectedBranchId,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'BI, ANALYTICS & AI INTELLIGENCE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: TmgColors.textSecondary,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.hub_outlined,
                                  title: 'Multi-Branch Command Center',
                                  subtitle: 'Branch Health Matrix, Leaderboard & Stock Transfers',
                                  color: TmgColors.executiveGreen,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          MultiBranchCommandCenterScreen(
                                            store: widget.store,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.analytics_outlined,
                                  title: 'Enterprise Reporting Hub',
                                  subtitle: 'Board PDF, CSV, JSON & DOCX',
                                  color: TmgColors.primaryNavy,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          EnterpriseReportingHubScreen(
                                            store: widget.store,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'CATEGORY 3: AI, AUTOMATION & GROWTH',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: TmgColors.textSecondary,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.psychology_outlined,
                                  title: 'AI Executive Co-Pilot',
                                  subtitle: 'Board Briefings, Risk Alerts & Action Recommendations',
                                  color: TmgColors.primaryNavy,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => AiExecutiveCopilotScreen(
                                        store: widget.store,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.schedule_send_outlined,
                                  title: 'Scheduled Executive Digests',
                                  subtitle:
                                      'Daily/Weekly WhatsApp & Email Briefs',
                                  color: TmgColors.executiveGreen,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          ScheduledExecutiveDigestsScreen(
                                            store: widget.store,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'GOVERNANCE, RBAC & INTEGRATIONS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: TmgColors.textSecondary,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.webhook_outlined,
                                  title: 'External API & Webhooks',
                                  subtitle:
                                      'REST API Keys & HMAC-SHA256 Streams',
                                  color: TmgColors.textDark,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ExternalApiWebhooksScreen(
                                        store: widget.store,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.admin_panel_settings_outlined,
                                  title: 'Role Delegation & RBAC',
                                  subtitle: 'Acting Authority, Limits & Dual Sign-Off',
                                  color: TmgColors.warning,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RoleDelegationScreen(
                                        store: widget.store,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.trending_up_outlined,
                                  title: 'Enterprise Forecasting',
                                  subtitle: '30/60/90-Day Cashflow & Scenario Modeling',
                                  color: TmgColors.primaryNavy,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          EnterpriseForecastingScreen(
                                            store: widget.store,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _execActionTile(
                                  icon: Icons.local_shipping_outlined,
                                  title: 'Post Partner Job',
                                  subtitle:
                                      'Dispatch verified partners & deliveries',
                                  color: TmgColors.executiveGreen,
                                  onTap: () => showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    useSafeArea: true,
                                    builder: (_) => PostPartnerJobSheet(
                                      store: widget.store,
                                      defaultBranchId:
                                          _selectedBranchId == 'ALL'
                                          ? null
                                          : _selectedBranchId,
                                      applyDefaultPlatformFee: true,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_subTab == 1) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.primaryNavy,
                                    foregroundColor: TmgColors.onBrand,
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => DataManagementScreen(
                                          store: widget.store,
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.enhanced_encryption,
                                    size: 16,
                                    color: TmgColors.accentGold,
                                  ),
                                  label: const Text(
                                    'Data Management & Encrypted Backup',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: TmgColors.statusRed,
                                    side: const BorderSide(
                                      color: TmgColors.statusRed,
                                    ),
                                  ),
                                  onPressed: () {
                                    widget.store.logoutAllDevices();
                                  },
                                  icon: const Icon(Icons.logout, size: 16),
                                  label: const Text(
                                    'Logout All Devices',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: TmgColors.infoSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: TmgColors.primaryNavy.withValues(
                                  alpha: 0.25,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${biz.planName.toUpperCase()} QUOTA:',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: TmgColors.primaryNavy,
                                      ),
                                    ),
                                    Text(
                                      'Branches: ${biz.branches.length} / ${biz.maxBranchesAllowed == 999 ? "Unlimited" : biz.maxBranchesAllowed}  \u2022  Workers: ${biz.totalWorkerCount} / ${biz.maxWorkersAllowed == 999 ? "Unlimited" : biz.maxWorkersAllowed}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                if (biz.maxBranchesAllowed != 999 ||
                                    biz.maxWorkersAllowed != 999) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      if (biz.maxBranchesAllowed != 999)
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            child: LinearProgressIndicator(
                                              value:
                                                  (biz.branches.length /
                                                          biz.maxBranchesAllowed
                                                              .clamp(1, 999))
                                                      .clamp(0.05, 1.0),
                                              minHeight: 5,
                                              backgroundColor:
                                                  TmgColors.surface,
                                              color: TmgColors.primaryNavy,
                                            ),
                                          ),
                                        ),
                                      if (biz.maxBranchesAllowed != 999 &&
                                          biz.maxWorkersAllowed != 999)
                                        const SizedBox(width: 8),
                                      if (biz.maxWorkersAllowed != 999)
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            child: LinearProgressIndicator(
                                              value:
                                                  (biz.totalWorkerCount /
                                                          biz.maxWorkersAllowed
                                                              .clamp(1, 999))
                                                      .clamp(0.05, 1.0),
                                              minHeight: 5,
                                              backgroundColor:
                                                  TmgColors.surface,
                                              color: TmgColors.statusGreen,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.primaryNavy,
                                    foregroundColor: TmgColors.onBrand,
                                  ),
                                  onPressed: () =>
                                      _showAddBranchDialog(context),
                                  icon: const Icon(
                                    Icons.add_business,
                                    size: 20,
                                  ),
                                  label: Text('+ Add ${config.branchLabel}'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.statusGreen,
                                    foregroundColor: TmgColors.onBrand,
                                  ),
                                  onPressed: () =>
                                      _showAddWorkerDialog(context, biz),
                                  icon: const Icon(Icons.person_add, size: 20),
                                  label: Text('+ Add ${config.staffLabel}'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'STAFF ACCESS & PIN SECURITY (BOSS CONTROLLED)',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: TmgColors.textSecondary,
                            ),
                          ),
                          const Text(
                            'If a worker leaves or is dismissed, tap "Change PIN / Replace" to assign a new worker & PIN, or tap "Revoke" to remove access immediately.',
                            style: TextStyle(
                              fontSize: 11,
                              color: TmgColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...biz.branches.map(
                            (branch) => Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            branch.name,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        Chip(
                                          label: Text(
                                            '${branch.openTime} - ${branch.closeTime}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                            ),
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ],
                                    ),
                                    const Divider(),
                                    if (branch.workers.isEmpty)
                                      Text(
                                        'No ${config.staffLabel.toLowerCase()}s assigned yet. Tap "+ Add ${config.staffLabel}" above.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: TmgColors.textMuted,
                                        ),
                                      )
                                    else
                                      ...branch.workers.map(
                                        (w) => Container(
                                          margin: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: TmgColors.bgLight,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: TmgColors.border,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  CircleAvatar(
                                                    radius: 15,
                                                    backgroundColor:
                                                        w.role == 'SUPERVISOR'
                                                        ? TmgColors
                                                              .executiveGold
                                                        : TmgColors.primaryNavy,
                                                    child: Icon(
                                                      w.role == 'SUPERVISOR'
                                                          ? Icons.verified_user
                                                          : Icons.person,
                                                      color: TmgColors.onBrand,
                                                      size: 16,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          w.name,
                                                          style:
                                                              const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                fontSize: 14,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          height: 2,
                                                        ),
                                                        Text(
                                                          '${EnterpriseRole.fromCode(w.role).label.toUpperCase()} \u2022 ${EnterpriseRoleLifecycleService.recordForWorker(businessId: biz.id, workerId: w.id)?.department ?? EnterpriseRoleLifecycleService.defaultDepartmentForRole(EnterpriseRole.fromCode(w.role))}',
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            color: TmgColors
                                                                .statusGreen,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 6,
                                                children: [
                                                  OutlinedButton.icon(
                                                    onPressed: () =>
                                                        _showReplaceOrResetWorkerDialog(
                                                          context,
                                                          branch,
                                                          w,
                                                        ),
                                                    icon: const Icon(
                                                      Icons.key,
                                                      size: 14,
                                                    ),
                                                    label: const Text(
                                                      'Change PIN / Replace',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ),
                                                  OutlinedButton.icon(
                                                    style:
                                                        OutlinedButton.styleFrom(
                                                          foregroundColor:
                                                              TmgColors
                                                                  .statusRed,
                                                        ),
                                                    icon: const Icon(
                                                      Icons.person_remove,
                                                      size: 14,
                                                    ),
                                                    label: const Text(
                                                      'Revoke',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                    onPressed: () async {
                                                      await EnterpriseRoleLifecycleService.revokeEmployeeAssignmentAndSession(
                                                        store: widget.store,
                                                        targetBusinessId:
                                                            biz.id,
                                                        branchId: branch.id,
                                                        workerId: w.id,
                                                        workerName: w.name,
                                                      );
                                                      if (!context.mounted) {
                                                        return;
                                                      }
                                                      TmgMessenger.error(
                                                        context,
                                                        'Access revoked for ${w.name}. Their role & PIN are now invalid.',
                                                      );
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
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
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.devices_other,
                                        color: TmgColors.primaryNavy,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      const Expanded(
                                        child: Text(
                                          'ACTIVE DEVICES & SECURITY CENTER',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      FutureBuilder<String>(
                                        future:
                                            DeviceSessionService.getOrCreateDeviceId(),
                                        builder: (_, snap) => Text(
                                          snap.hasData
                                              ? 'This ID: ${snap.data!.substring(0, 10)}...'
                                              : '',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: TmgColors.textSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Monitor phones & browsers signed into your business. Tap Revoke to immediately lock out a lost or dismissed staff device.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: TmgColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  FutureBuilder<List<dynamic>>(
                                    future: Future.wait<dynamic>([
                                      DeviceSessionService.getOrCreateDeviceId(),
                                      DeviceSessionService.resolveLiveSessionTelemetry(),
                                    ]),
                                    builder: (context, devSnap) {
                                      final currentId = devSnap.hasData
                                          ? (devSnap.data![0] as String)
                                          : 'local_device';
                                      final telemetry = devSnap.hasData
                                          ? (devSnap.data![1]
                                                as Map<String, dynamic>)
                                          : const <String, dynamic>{};
                                      final agentLabel =
                                          (telemetry['clientAgent'] ?? '')
                                              .toString()
                                              .trim()
                                              .isNotEmpty
                                          ? telemetry['clientAgent']
                                                .toString()
                                                .trim()
                                          : DeviceSessionService.detectPlatformLabel();
                                      final ipLabel = (telemetry['ip'] ?? '')
                                          .toString()
                                          .trim();
                                      final liveLocation =
                                          DeviceSessionService.detectLocationSummary();
                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: TmgColors.bgLight,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: TmgColors.border,
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.verified_user,
                                                  color: TmgColors.statusGreen,
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        '$agentLabel (Current Session)',
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 13,
                                                        ),
                                                      ),
                                                      Text(
                                                        'Location: $liveLocation',
                                                        maxLines: 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color: TmgColors
                                                              .primaryNavy,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                      Text(
                                                        ipLabel.isNotEmpty &&
                                                                ipLabel !=
                                                                    'local'
                                                            ? 'Device ID: $currentId \u2022 IP: $ipLabel \u2022 TRUSTED'
                                                            : 'Device ID: $currentId \u2022 Status: TRUSTED',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color: TmgColors
                                                              .statusGreen,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          StreamBuilder<
                                            List<TrustedDeviceRecord>
                                          >(
                                            stream:
                                                DeviceSessionService.watchTrustedDevices(
                                                  biz.id,
                                                ),
                                            builder: (context, listSnap) {
                                              final remoteDevices =
                                                  (listSnap.data ??
                                                          const <
                                                            TrustedDeviceRecord
                                                          >[])
                                                      .where(
                                                        (d) =>
                                                            d.deviceId !=
                                                            currentId,
                                                      )
                                                      .toList();
                                              if (remoteDevices.isEmpty) {
                                                return const SizedBox.shrink();
                                              }
                                              return Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 8,
                                                ),
                                                child: Column(
                                                  children: remoteDevices.map((
                                                    dev,
                                                  ) {
                                                    return Container(
                                                      margin:
                                                          const EdgeInsets.only(
                                                            bottom: 6,
                                                          ),
                                                      padding:
                                                          const EdgeInsets.all(
                                                            10,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: dev.revoked
                                                            ? TmgColors
                                                                  .negativeSurface
                                                            : TmgColors.onBrand,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              10,
                                                            ),
                                                        border: Border.all(
                                                          color: dev.revoked
                                                              ? Colors
                                                                    .red
                                                                    .shade200
                                                              : TmgColors
                                                                    .border,
                                                        ),
                                                      ),
                                                      child: Row(
                                                        children: [
                                                          Icon(
                                                            dev.revoked
                                                                ? Icons.block
                                                                : Icons
                                                                      .devices_other,
                                                            color: dev.revoked
                                                                ? TmgColors
                                                                      .statusRed
                                                                : TmgColors
                                                                      .primaryNavy,
                                                            size: 20,
                                                          ),
                                                          const SizedBox(
                                                            width: 10,
                                                          ),
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  '${dev.platform} \u2022 ${dev.actorName} (${dev.actorRole})',
                                                                  style: const TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                    fontSize:
                                                                        12,
                                                                  ),
                                                                ),
                                                                Text(
                                                                  'ID: ${dev.deviceId} \u2022 ${dev.revoked ? 'REVOKED' : 'ACTIVE'}',
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        10.5,
                                                                    color:
                                                                        dev.revoked
                                                                        ? TmgColors
                                                                              .statusRed
                                                                        : Colors
                                                                              .black54,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          if (!dev.revoked)
                                                            TextButton(
                                                              onPressed: () async {
                                                                try {
                                                                  await DeviceSessionService.revokeDevice(
                                                                    businessId:
                                                                        biz.id,
                                                                    targetDeviceId:
                                                                        dev.deviceId,
                                                                    revokedBy:
                                                                        widget
                                                                            .store
                                                                            .loggedInUserName
                                                                            .isNotEmpty
                                                                        ? widget
                                                                              .store
                                                                              .loggedInUserName
                                                                        : biz.bossName,
                                                                  );
                                                                } catch (_) {}
                                                              },
                                                              child: const Text(
                                                                'Revoke',
                                                                style: TextStyle(
                                                                  color: TmgColors
                                                                      .statusRed,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  fontSize:
                                                                      11.5,
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    );
                                                  }).toList(),
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'DAILY ATTENDANCE & AUDIT LOG (GREEN / GREY / RED)',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...filteredRecords.map((rec) {
                            final status = rec.computedStatus;
                            final color = status == DayStatus.greenOpen
                                ? TmgColors.statusGreen
                                : status == DayStatus.greyClosedValid
                                ? TmgColors.statusGrey
                                : TmgColors.statusRed;
                            final label = status == DayStatus.greenOpen
                                ? 'GREEN \u2022 OPEN'
                                : status == DayStatus.greyClosedValid
                                ? 'GREY \u2022 CLOSED (${rec.closedReason})'
                                : 'RED \u2022 MISSING / NO REASON';
                            return Card(
                              child: ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  backgroundColor: color,
                                  radius: 10,
                                ),
                                title: Text(
                                  '${widget.store.formatMoney(rec.totalSalesUGX)} \u2022 Worker: ${rec.recordedByWorkerName}',
                                ),
                                subtitle: Text(
                                  label,
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                        // SUB-TAB 2: MULTIMEDIA CHAT & MOMO BILLING
                        if (_subTab == 2) ...[
                          Card(
                            color: TmgColors.infoSurface,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.account_balance_wallet,
                                        color: TmgColors.primaryNavy,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'SUBSCRIPTION: ${biz.planName} (${widget.store.formatMoney(biz.monthlyFeeUGX)}/mo)',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Paid: ${widget.store.formatMoney(biz.amountPaidUGX)} \u2022 Balance: ${widget.store.formatMoney(biz.balanceRemainingUGX)}${pendingMoMoCount > 0 ? " \u2022 $pendingMoMoCount receipt(s) pending" : ""}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                            if (biz.monthlyFeeUGX > 0) ...[
                                              const SizedBox(height: 6),
                                              ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                child: LinearProgressIndicator(
                                                  value:
                                                      (biz.amountPaidUGX /
                                                              biz.monthlyFeeUGX)
                                                          .clamp(0.05, 1.0),
                                                  minHeight: 5,
                                                  backgroundColor:
                                                      TmgColors.surface,
                                                  color:
                                                      biz.balanceRemainingUGX <=
                                                          0
                                                      ? TmgColors.statusGreen
                                                      : TmgColors.primaryNavy,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: () => Navigator.of(context)
                                            .push(
                                              MaterialPageRoute(
                                                builder: (ctx) =>
                                                    BillingCenterScreen(
                                                      store: widget.store,
                                                    ),
                                              ),
                                            ),
                                        icon: const Icon(
                                          Icons.receipt_long,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Invoices',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: TmgColors.accentGold,
                                          foregroundColor:
                                              TmgColors.textPrimary,
                                        ),
                                        onPressed: () =>
                                            _showSubmitMoMoDialog(context, biz),
                                        icon: const Icon(
                                          Icons.payments,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Pay / Upgrade',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (biz.momoPayments.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            ...[biz.momoPayments.first]
                                .where(
                                  (p) =>
                                      p.status != 'VERIFIED' ||
                                      p.verifiedAt == null ||
                                      DateTime.now()
                                              .difference(p.verifiedAt!)
                                              .inDays <
                                          7,
                                )
                                .map((p) {
                                  final isRejected = p.status == 'REJECTED';
                                  final isVerified =
                                      p.isVerified || p.status == 'VERIFIED';
                                  final badgeColor = isRejected
                                      ? TmgColors.statusRed
                                      : isVerified
                                      ? TmgColors.statusGreen
                                      : TmgColors.statusYellow;
                                  final statusLabel = isRejected
                                      ? 'FAILED / REJECTED'
                                      : isVerified
                                      ? 'VERIFIED & PAID'
                                      : 'PENDING ADMIN CHECK';
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    color: isRejected
                                        ? TmgColors.negativeSurface
                                        : isVerified
                                        ? TmgColors.activeSurface
                                        : TmgColors.warningSurface,
                                    child: ListTile(
                                      dense: true,
                                      leading: Icon(
                                        isRejected
                                            ? Icons.cancel
                                            : isVerified
                                            ? Icons.check_circle
                                            : Icons.hourglass_top,
                                        color: badgeColor,
                                      ),
                                      title: Text(
                                        'Ref: ${p.transactionRef} \u2022 ${widget.store.formatMoney(p.amountUGX)}${p.requestedPlanName != null ? " (${p.requestedPlanName})" : ""}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                      subtitle: Text(
                                        isRejected
                                            ? 'Status: $statusLabel \u2014 Invalid Transaction ID. Tap Pay / Upgrade to resubmit.'
                                            : isVerified
                                            ? 'Status: $statusLabel \u2014 Credited to your account.'
                                            : 'Status: $statusLabel \u2014 Will auto-activate once verified.',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: badgeColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                          ],
                          const SizedBox(height: 14),
                          Builder(
                            builder: (_) {
                              final targets = <DropdownMenuItem<String>>[
                                const DropdownMenuItem(
                                  value: 'ALL',
                                  child: Text(
                                    'Broadcast to All Branches & Workers',
                                  ),
                                ),
                              ];
                              for (final br in biz.branches) {
                                targets.add(
                                  DropdownMenuItem(
                                    value: '${br.id}|ALL',
                                    child: Text(
                                      'Branch Only: ${br.name} (All Staff)',
                                    ),
                                  ),
                                );
                                for (final w in br.workers) {
                                  targets.add(
                                    DropdownMenuItem(
                                      value: '${br.id}|${w.name}',
                                      child: Text(
                                        'Worker: ${w.name} (${br.name})',
                                      ),
                                    ),
                                  );
                                }
                              }
                              final validValue =
                                  targets.any((t) => t.value == _chatTargetKey)
                                  ? _chatTargetKey
                                  : 'ALL';
                              final parts = validValue.split('|');
                              final targetBranchId = parts[0];
                              final targetWorkerName = parts.length > 1
                                  ? parts[1]
                                  : 'ALL';
                              final senderLabel = targetWorkerName == 'ALL'
                                  ? biz.bossName
                                  : '${biz.bossName} \u2192 @$targetWorkerName';
                              final chatTitle = targetWorkerName == 'ALL'
                                  ? (targetBranchId == 'ALL'
                                        ? 'BOSS \u2194 ALL WORKERS CHAT'
                                        : 'BOSS \u2194 BRANCH CHAT')
                                  : 'DIRECT CHAT WITH $targetWorkerName';

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  DropdownButtonFormField<String>(
                                    initialValue: validValue,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText: 'Select Specific Worker or Branch to Message',
                                      prefixIcon: Icon(Icons.person_search),
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    items: targets,
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() => _chatTargetKey = v);
                                      }
                                    },
                                  ),
                                  TmgChatBox(
                                    store: widget.store,
                                    channel: MessageChannel.bossToWorker,
                                    branchId: targetBranchId,
                                    currentRole: 'BOSS',
                                    currentSenderName: senderLabel,
                                    title: chatTitle,
                                  ),
                                ],
                              );
                            },
                          ),
                          TmgChatBox(
                            store: widget.store,
                            channel: MessageChannel.adminToBoss,
                            branchId: 'ALL',
                            currentRole: 'BOSS',
                            currentSenderName: biz.bossName,
                            title: 'TMG ADMIN SUPPORT & CONSULTING CHAT',
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
          if (viewportConstraints.maxHeight < 310) {
            return SingleChildScrollView(
              child: SizedBox(height: 520, child: body),
            );
          }
          return body;
        },
      ),
    );
  }

  Widget _buildSectorPosAndTreasuryPulse(
    BusinessModel biz,
    BusinessTypeConfig config,
    double totalSales,
  ) {
    final completedReceipts = widget.store.receipts
        .where(
          (r) =>
              r.status == ReceiptStatus.completed &&
              (_selectedBranchId == 'ALL' || r.branchId == _selectedBranchId),
        )
        .length;
    final primaryAcct = EnterpriseAccountLedgerService.accountById(
      'acct_tenant_${biz.id}',
    );
    final treasuryAmount = primaryAcct == null
        ? totalSales
        : EnterpriseAccountLedgerService.projectBalance(
                tenantId: biz.id,
                accountId: primaryAcct.accountId,
              ).availableMinor /
              (primaryAcct.currencyCode == 'UGX' ||
                      primaryAcct.currencyCode == 'KES' ||
                      primaryAcct.currencyCode == 'RWF' ||
                      primaryAcct.currencyCode == 'TZS'
                  ? 1.0
                  : 100.0);
    final treasuryDisplay = widget.store.formatMoney(treasuryAmount);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.point_of_sale,
                size: 15,
                color: TmgColors.primaryNavy,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${config.terminalName}: $completedReceipts ${config.invoiceLabel}(s) \u2022 ${widget.store.customers.length} ${config.customerLabel}(s)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.primaryNavy,
                  ),
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                size: 15,
                color: TmgColors.statusGreen,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Ledger & Treasury (${biz.currencyCode}): $treasuryDisplay',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: TmgColors.statusGreen,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
