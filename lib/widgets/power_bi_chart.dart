import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/constants/business_types.dart';
import '../core/governance/tenant_data_context.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/currency_service.dart';
import '../features/dashboard/import/data_fabric_import_hub.dart';
import '../features/dashboard/widgets/ceo_cockpit_screen.dart';
import '../models/business_model.dart';
import '../models/pos_receipt_model.dart';
import '../services/analytics/bi_filter_context.dart';
import '../services/analytics/forecast_engine.dart';
import '../services/analytics/root_cause_engine.dart';
import '../services/analytics/tmg_ai_analyst.dart';
import '../services/graph/business_graph_engine.dart';
import '../services/offline/tmg_store.dart';
import '../services/security/audit_log_service.dart';

class PowerBiSuite extends StatefulWidget {
  final TmgStore store;
  final String branchId;
  final String initialTimeframe;
  final bool hideDuplicateKpis;
  final ValueChanged<String>? onTimeframeChanged;

  const PowerBiSuite({
    super.key,
    required this.store,
    this.branchId = 'ALL',
    this.initialTimeframe = 'WEEK',
    this.hideDuplicateKpis = false,
    this.onTimeframeChanged,
  });

  @override
  State<PowerBiSuite> createState() => _PowerBiSuiteState();
}

class _PowerBiSuiteState extends State<PowerBiSuite>
    with SingleTickerProviderStateMixin {
  static const List<String> _orderedModes = [
    'TREND',
    'FORECAST_AI2',
    'AI',
    'CATEGORIES',
    'BRANCHES',
    'STAFF',
    'PAYMENTS',
    'TOP_ITEMS',
    'SUPPLY_WATER',
  ];

  String get currencyCode => widget.store.currencyCode;
  String _viewMode = 'TREND';
  String _trendChartStyle = 'AREA';
  late String _timeframe = widget.initialTimeframe;
  final BiFilterContext _filterCtx = BiFilterContext();
  late final TabController _tabController;

  AiBusinessReport? _cachedReport;
  String _cachedSignature = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _orderedModes.length, vsync: this);
    _tabController.addListener(_onTabChanged);
    _filterCtx.addListener(_onFilterChanged);
  }

  @override
  void didUpdateWidget(covariant PowerBiSuite oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTimeframe != widget.initialTimeframe &&
        _timeframe != widget.initialTimeframe) {
      setState(() => _timeframe = widget.initialTimeframe);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _filterCtx.removeListener(_onFilterChanged);
    _filterCtx.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final nextMode = _orderedModes[_tabController.index];
    if (_viewMode != nextMode && mounted) {
      setState(() => _viewMode = nextMode);
    }
  }

  void _selectMode(String mode) {
    final idx = _orderedModes.indexOf(mode);
    if (idx >= 0 && _tabController.index != idx) {
      _tabController.animateTo(idx);
    }
    setState(() => _viewMode = mode);
  }

  void _onFilterChanged() {
    if (mounted) setState(() {});
  }

  bool get _canExportAndViewExecutiveBi {
    final role = (widget.store.currentUserRole ?? 'WORKER')
        .trim()
        .toUpperCase();
    return role == 'BOSS' ||
        role == 'ADMIN' ||
        role == 'SUPERVISOR' ||
        role == 'CEO';
  }

  String _actorDisplayName(BusinessModel biz) {
    final name = widget.store.loggedInUserName.trim();
    return name.isNotEmpty ? name : biz.bossName;
  }

  TenantDataContext _buildTenantContext(BusinessModel biz) {
    final curr = biz.currencyCode.trim().isEmpty
        ? 'USD'
        : biz.currencyCode.trim().toUpperCase();
    final resolvedCountry = biz.countryCode.trim().isNotEmpty
        ? biz.countryCode.trim().toUpperCase()
        : 'US';
    final resolvedRole = (widget.store.currentUserRole ?? 'WORKER')
        .trim()
        .toUpperCase();
    return TenantDataContext(
      businessId: biz.id,
      workspaceId: biz.id,
      branchScope: widget.branchId,
      countryCode: resolvedCountry,
      currencyCode: curr,
      actorRole: resolvedRole.isEmpty ? 'WORKER' : resolvedRole,
      featureFlags: IntelligenceFeatureFlags.forPlan(biz.planName),
    );
  }

  String buildGovernedExecutiveExportJson({
    required BusinessModel biz,
    required AiBusinessReport report,
    required int receiptCount,
  }) {
    if (!_canExportAndViewExecutiveBi) {
      throw StateError(
        'Access denied: Executive BI & Power BI exports require Boss or Supervisor authorization.',
      );
    }
    final actor = _actorDisplayName(biz);
    final role = (widget.store.currentUserRole ?? 'BOSS').trim().toUpperCase();
    final payload = <String, dynamic>{
      'schemaVersion': 'tmg.bi.export.v2',
      'exportedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'tenant': {
        'businessId': biz.id,
        'businessName': biz.businessName.trim().isNotEmpty
            ? biz.businessName.trim()
            : biz.bossName,
        'countryCode': biz.countryCode,
        'currencyCode': biz.currencyCode,
        'branchScope': widget.branchId,
      },
      'exportedBy': {'actorName': actor, 'actorRole': role},
      'metrics': {
        'grossRevenue': report.grossSalesUGX,
        'cogs': report.cogsUGX,
        'grossProfit': report.grossProfitUGX,
        'operatingExpenses': report.operatingExpensesUGX,
        'trueNetProfit': report.trueNetProfitUGX,
        'netMarginPercent': report.netMarginPercent,
        'healthScore': report.healthScore,
        'receiptCount': receiptCount,
      },
    };
    AuditLogService.record(
      actorRole: role,
      actorName: actor,
      businessId: biz.id,
      action: 'REPORT_EXPORTED',
      details:
          'Exported Power BI executive summary (${biz.currencyCode}) for branch scope ${widget.branchId} ($receiptCount receipts).',
    );
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  AiBusinessReport _getMemoizedReport(
    BusinessModel biz,
    List filteredRecords,
    List branchItems,
    List branchReceipts,
  ) {
    final tenantDatasets = BusinessGraphStore.datasetsFor(biz.id)
        .where((d) => d.businessId == biz.id)
        .toList();
    final salesSum = filteredRecords.fold<double>(
      0,
      (s, r) => s + ((r.totalSalesUGX as num?)?.toDouble() ?? 0.0),
    );
    final expSum = filteredRecords.fold<double>(
      0,
      (s, r) => s + ((r.totalExpensesUGX as num?)?.toDouble() ?? 0.0),
    );
    final latestReceiptIso = branchReceipts.isNotEmpty
        ? (branchReceipts.first.createdAt as DateTime).toIso8601String()
        : 'none';
    final scopedExpenses = widget.branchId == 'ALL'
        ? widget.store.expenses
        : widget.store.expenses
              .where((e) => e.branchId == widget.branchId)
              .toList();
    final catExpSum = scopedExpenses.fold<double>(0, (s, e) => s + e.amountUGX);
    final sig =
        '${biz.id}|${widget.branchId}|${filteredRecords.length}|${salesSum.toStringAsFixed(2)}|${expSum.toStringAsFixed(2)}|${catExpSum.toStringAsFixed(2)}|${branchItems.length}|${branchReceipts.length}|$latestReceiptIso|${widget.store.customers.length}|${tenantDatasets.length}|${_filterCtx.selectedBranch}|${_filterCtx.selectedCategory}';
    if (_cachedReport != null && _cachedSignature == sig) {
      return _cachedReport!;
    }
    _cachedSignature = sig;
    _cachedReport = TmgAiAnalyst.analyzeBusiness(
      business: biz,
      records: List.from(filteredRecords),
      items: List.from(branchItems),
      receipts: List.from(branchReceipts),
      customers: widget.store.customers,
      expenses: scopedExpenses,
    );
    return _cachedReport!;
  }

  void _openDataFabricSheet(TenantDataContext tenant) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(14),
          child: DataFabricImportHub(
            tenant: tenant,
            onDatasetCommitted: () {
              _cachedSignature = '';
              if (mounted) setState(() {});
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final config =
        BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    final tenant = _buildTenantContext(biz);

    final baseRecords = widget.branchId == 'ALL'
        ? widget.store.records
        : widget.store.records
              .where((r) => r.branchId == widget.branchId)
              .toList();
    final branchItems = widget.store.itemsForBranch(widget.branchId);
    final branchReceipts = widget.store.receiptsForBranch(widget.branchId);

    final branchIdByName = {for (final b in biz.branches) b.name: b.id};
    final activeBranchFilterId = _filterCtx.selectedBranch != null
        ? branchIdByName[_filterCtx.selectedBranch!]
        : null;

    final filteredRecords = activeBranchFilterId == null
        ? baseRecords
        : baseRecords.where((r) => r.branchId == activeBranchFilterId).toList();

    final filteredReceipts = branchReceipts.where((r) {
      if (activeBranchFilterId != null && r.branchId != activeBranchFilterId) {
        return false;
      }
      if (_filterCtx.selectedCategory != null &&
          !r.items.any(
            (it) =>
                _filterCtx.selectedCategory != null &&
                it.category.trim().toLowerCase() ==
                    _filterCtx.selectedCategory!.trim().toLowerCase(),
          )) {
        return false;
      }
      return true;
    }).toList();

    final aiReport = _getMemoizedReport(
      biz,
      filteredRecords,
      branchItems,
      filteredReceipts,
    );
    BusinessKnowledgeGraph? graph;
    tenant.assertValidBoundary();
    if (tenant.featureFlags.isEnabled(TmgIntelligenceFeature.businessGraph)) {
      try {
        graph = BusinessGraphEngine.buildGraph(
          tenant: tenant,
          business: biz,
          internalRecords: filteredRecords,
          internalItems: branchItems,
          internalReceipts: filteredReceipts,
          externalDatasets: BusinessGraphStore.datasetsFor(biz.id)
              .where((d) => d.businessId == biz.id)
              .toList(),
        );
      } catch (e, st) {
        debugPrint('PowerBiSuite graph build warning: $e\n$st');
        graph = null;
      }
    }

    final bizDisplayName = biz.businessName.trim().isNotEmpty
        ? biz.businessName.trim()
        : biz.bossName;

    final hasAnyTransactions =
        filteredRecords.isNotEmpty ||
        filteredReceipts.isNotEmpty ||
        widget.store.expenses.isNotEmpty;

    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!hasAnyTransactions)
            Container(
              key: const Key('powerbi_empty_state_banner'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: TmgColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.insights_outlined,
                    size: 20,
                    color: TmgColors.primaryNavy,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No transactions recorded yet for this scope. Complete a POS sale or shift record to populate live revenue, COGS & margin trends.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (!_canExportAndViewExecutiveBi)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 14,
                    color: TmgColors.primaryNavy,
                  ),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Executive BI & Exports require Boss or Supervisor access',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    TmgColors.primaryNavy,
                    TmgColors.primaryNavy.withValues(alpha: 0.90),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.insights_rounded,
                        color: TmgColors.accentGold,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'TMG EXECUTIVE BI \u2022 ${widget.branchId == 'ALL' ? 'ALL BRANCHES' : widget.branchId.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white54),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        onPressed: graph == null
                            ? null
                            : () => _openDataFabricSheet(tenant),
                        icon: const Icon(Icons.hub_rounded, size: 14),
                        label: Text(
                          (graph?.externalDatasetsLinked ?? 0) > 0
                              ? 'Data Fabric (${graph?.externalDatasetsLinked ?? 0} Linked)'
                              : 'Import Excel / CSV',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.accentGold,
                          foregroundColor: TmgColors.primaryNavy,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        onPressed: graph == null
                            ? null
                            : () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CeoCockpitScreen(
                                      tenant: tenant,
                                      businessName: bizDisplayName,
                                      graph: graph!,
                                      ownerPhone: biz.phone,
                                    ),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.radar_rounded, size: 14),
                        label: const Text(
                          'CEO Cockpit & Simulator',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          _buildExecutiveKpiStrip(aiReport, tenant, graph, filteredRecords),
          if (_filterCtx.hasActiveSlicers) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: TmgColors.accentGold),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.filter_alt,
                    size: 16,
                    color: TmgColors.primaryNavy,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Cross-Filter Active: ${[if (_filterCtx.selectedBranch != null) 'Branch: ${_filterCtx.selectedBranch}', if (_filterCtx.selectedCategory != null) 'Category: ${_filterCtx.selectedCategory}'].join(" \u2022 ")}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _filterCtx.clearAllSlicers,
                    child: const Text('Clear', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          _buildExecutiveTabBar(config, aiReport),
          const SizedBox(height: 12),
          if (_viewMode == 'TREND')
            _buildTrendView(filteredRecords)
          else if (_viewMode == 'FORECAST_AI2' && graph != null)
            _buildForecastAndRootCauseView(tenant, graph)
          else if (_viewMode == 'CATEGORIES')
            _buildCategoriesAndPnlView(config, aiReport)
          else if (_viewMode == 'STAFF')
            _buildStaffAndPeakHoursView(aiReport)
          else if (_viewMode == 'PAYMENTS')
            _buildPaymentMixView(filteredReceipts)
          else if (_viewMode == 'BRANCHES')
            _buildBranchRankingView(biz, widget.store.records)
          else if (_viewMode == 'TOP_ITEMS')
            _buildTopItemsView(config, branchItems)
          else if (_viewMode == 'SUPPLY_WATER')
            _buildSupplyAndWaterBiView(config)
          else
            _buildAiAdvisorView(aiReport),
        ],
      ),
    );
  }

  Widget _buildExecutiveTabBar(
    BusinessTypeConfig config,
    AiBusinessReport aiReport,
  ) {
    final tabs = [
      ('TREND', 'Overview \u2022 Sales vs Expenses', Icons.show_chart_rounded),
      ('FORECAST_AI2', 'Forecast & Root Cause', Icons.trending_up_rounded),
      ('AI', 'AI Insights (${aiReport.healthScore}/100)', Icons.auto_awesome),
      ('CATEGORIES', 'Categories & P&L', Icons.waterfall_chart_rounded),
      ('BRANCHES', 'Branches', Icons.storefront_rounded),
      ('STAFF', 'Staff & Peak Hours', Icons.groups_rounded),
      ('PAYMENTS', 'Payments', Icons.account_balance_wallet_rounded),
      ('TOP_ITEMS', 'Top ${config.itemLabel}s', Icons.star_rounded),
      (
        'SUPPLY_WATER',
        config.type.name == 'water' ? 'Supply & Water' : 'Supply & Delivery',
        Icons.local_shipping_rounded,
      ),
    ];
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Scroll tabs left',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 36),
            icon: const Icon(
              Icons.chevron_left_rounded,
              size: 20,
              color: TmgColors.primaryNavy,
            ),
            onPressed: () {
              final prev = (_tabController.index - 1).clamp(0, tabs.length - 1);
              _selectMode(_orderedModes[prev]);
            },
          ),
          Expanded(
            child: ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent,
                  Colors.black,
                  Colors.black,
                  Colors.transparent,
                ],
                stops: [0.0, 0.03, 0.97, 1.0],
              ).createShader(bounds),
              blendMode: BlendMode.dstIn,
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: TmgColors.primaryNavy,
                indicatorWeight: 3,
                labelColor: TmgColors.primaryNavy,
                unselectedLabelColor: Colors.black54,
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                onTap: (idx) => _selectMode(_orderedModes[idx]),
                tabs: tabs
                    .map(
                      (t) => Tab(
                        height: 36,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(t.$3, size: 16),
                            const SizedBox(width: 5),
                            Text(t.$2),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Scroll tabs right',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 36),
            icon: const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: TmgColors.primaryNavy,
            ),
            onPressed: () {
              final next = (_tabController.index + 1).clamp(0, tabs.length - 1);
              _selectMode(_orderedModes[next]);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildExecutiveKpiStrip(
    AiBusinessReport report,
    TenantDataContext tenant,
    BusinessKnowledgeGraph? graph,
    List filteredRecords,
  ) {
    final fc = graph != null
        ? ForecastEngine.generateForecast(tenant: tenant, graph: graph)
        : null;
    final f30 = fc?.horizon(30);
    final profitPositive = report.trueNetProfitUGX >= 0;
    final scoreColor = report.healthScore >= 80
        ? TmgColors.statusGreen
        : report.healthScore >= 60
        ? TmgColors.accentGold
        : TmgColors.statusRed;
    final sorted = List.from(filteredRecords)
      ..sort((a, b) => (a.date as DateTime).compareTo(b.date as DateTime));
    final salesSeries = sorted
        .map(
          (r) => r.isClosedDay
              ? 0.0
              : ((r.totalSalesUGX as num?)?.toDouble() ?? 0.0),
        )
        .toList();
    final profitSeries = sorted
        .map(
          (r) =>
              ((r.totalSalesUGX as num?)?.toDouble() ?? 0.0) -
              ((r.totalExpensesUGX as num?)?.toDouble() ?? 0.0),
        )
        .toList();
    String periodDeltaLabel(List series, String fallback) {
      if (series.length < 2) return fallback;
      final mid = series.length ~/ 2;
      final prev = series.sublist(0, mid).fold(0.0, (a, b) => a + b);
      final curr = series.sublist(mid).fold(0.0, (a, b) => a + b);
      if (prev <= 0) return fallback;
      final pct = ((curr - prev) / prev) * 100.0;
      return '${pct >= 0 ? "\u25B2 +" : "\u25BC "}${pct.toStringAsFixed(1)}% vs prior';
    }

    final revDelta = periodDeltaLabel(
      salesSeries,
      'Gross Margin ${report.grossMarginPercent.toStringAsFixed(1)}%',
    );
    final profDelta = periodDeltaLabel(
      profitSeries,
      '${profitPositive ? "\u25B2" : "\u25BC"} ${report.netMarginPercent.toStringAsFixed(1)}% Net',
    );
    final forecastSeries = f30 != null
        ? [report.grossSalesUGX, f30.projectedRevenue.amount]
        : [report.grossSalesUGX, report.projectedMonthlySalesUGX];
    final healthSeries = [
      (report.healthScore - 6).clamp(0, 100).toDouble(),
      (report.healthScore - 2).clamp(0, 100).toDouble(),
      report.healthScore.toDouble(),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;
        final cards = [
          if (!widget.hideDuplicateKpis)
            _largeExecutiveKpiCard(
              label: 'GROSS REVENUE',
              value: CurrencyService.format(report.grossSalesUGX, currencyCode),
              deltaBadge: revDelta,
              accentColor: TmgColors.primaryNavy,
              icon: Icons.payments_outlined,
              sparkline: salesSeries,
            ),
          if (!widget.hideDuplicateKpis)
            _largeExecutiveKpiCard(
              label: 'TRUE NET PROFIT',
              value: CurrencyService.format(
                report.trueNetProfitUGX,
                currencyCode,
              ),
              deltaBadge: profDelta,
              accentColor: profitPositive
                  ? TmgColors.statusGreen
                  : TmgColors.statusRed,
              icon: Icons.trending_up_rounded,
              sparkline: profitSeries,
            ),
          _largeExecutiveKpiCard(
            label: '30-DAY FORECAST',
            value: f30 != null
                ? f30.projectedRevenue.format()
                : CurrencyService.format(
                    report.projectedMonthlySalesUGX,
                    currencyCode,
                  ),
            deltaBadge: fc != null
                ? '${fc.evidence.confidencePercent}% Confidence \u2022 Projection'
                : 'Projected Run-Rate',
            accentColor: Colors.indigo,
            icon: Icons.auto_graph_rounded,
            sparkline: forecastSeries,
          ),
          _largeExecutiveKpiCard(
            label: 'EXECUTIVE HEALTH',
            value: '${report.healthScore}/100',
            deltaBadge: report.healthLabel,
            accentColor: scoreColor,
            icon: Icons.verified_outlined,
            sparkline: healthSeries,
          ),
        ];
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final isCompact = constraints.maxWidth < 380 || textScale > 1.25;
        if (isWide) {
          return Row(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i < cards.length - 1) const SizedBox(width: 8),
              ],
            ],
          );
        }
        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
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
                const SizedBox(width: 8),
                Expanded(child: cards[1]),
              ],
            ),
            if (cards.length > 2) const SizedBox(height: 8),
            if (cards.length > 2)
              Row(
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 8),
                  Expanded(child: cards[3]),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _largeExecutiveKpiCard({
    required String label,
    required String value,
    required String deltaBadge,
    required Color accentColor,
    required IconData icon,
    required List sparkline,
  }) {
    final cleanSparkline = sparkline
        .map((v) => (v is num && v.isFinite) ? v.toDouble() : 0.0)
        .toList();
    final pts = cleanSparkline.length >= 2
        ? cleanSparkline
        : [
            cleanSparkline.isNotEmpty ? cleanSparkline.first : 0.0,
            cleanSparkline.isNotEmpty ? cleanSparkline.first : 0.0,
          ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.black54,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Icon(icon, size: 16, color: accentColor),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: TmgColors.primaryNavy,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    deltaBadge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 44,
                height: 22,
                child: LineChart(
                  LineChartData(
                    gridData: const FlGridData(show: false),
                    titlesData: const FlTitlesData(show: false),
                    borderData: FlBorderData(show: false),
                    lineTouchData: const LineTouchData(enabled: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: List.generate(
                          pts.length,
                          (i) => FlSpot(i.toDouble(), pts[i]),
                        ),
                        isCurved: true,
                        color: accentColor,
                        barWidth: 2,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          color: accentColor.withValues(alpha: 0.14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildForecastAndRootCauseView(
    TenantDataContext tenant,
    BusinessKnowledgeGraph graph,
  ) {
    final rc = RootCauseEngine.analyze(tenant: tenant, graph: graph);
    final fc = ForecastEngine.generateForecast(tenant: tenant, graph: graph);
    final f30 = fc.horizon(30);
    final f90 = fc.horizon(90);
    final f365 = fc.horizon(365);
    final spreadRatio =
        ((100 - fc.evidence.confidencePercent).clamp(5, 45)) / 100.0;
    final revVals = [
      f30.projectedRevenue.amount,
      f90.projectedRevenue.amount,
      f365.projectedRevenue.amount,
    ];
    final upperSpots = List.generate(
      3,
      (i) => FlSpot(i.toDouble(), revVals[i] * (1.0 + spreadRatio)),
    );
    final midSpots = List.generate(3, (i) => FlSpot(i.toDouble(), revVals[i]));
    final lowerSpots = List.generate(
      3,
      (i) => FlSpot(
        i.toDouble(),
        (revVals[i] * (1.0 - spreadRatio)).clamp(0.0, double.infinity),
      ),
    );
    final profitSpots = [
      FlSpot(0, f30.projectedNetProfit.amount.clamp(0, double.infinity)),
      FlSpot(1, f90.projectedNetProfit.amount.clamp(0, double.infinity)),
      FlSpot(2, f365.projectedNetProfit.amount.clamp(0, double.infinity)),
    ];
    final fmt = NumberFormat.compact(locale: 'en_US');
    final maxBandVal = upperSpots.last.y;
    final maxForecastY = (maxBandVal > 0 ? maxBandVal : 1000.0) * 1.18;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: TmgColors.primaryNavy.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'PREDICTIVE REVENUE & CONFIDENCE BAND',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: TmgColors.statusGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Confidence ${fc.evidence.confidencePercent}% (\u00B1${(spreadRatio * 100).toStringAsFixed(0)}%)',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.statusGreen,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                children: [
                  _legendDot(TmgColors.primaryNavy, 'Projected Revenue'),
                  _legendDot(Colors.indigo.shade300, 'Confidence Band'),
                  _legendDot(TmgColors.statusGreen, 'Projected Profit'),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 160,
                child: LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: maxForecastY,
                    gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false,
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 44,
                          getTitlesWidget: (val, _) => Text(
                            fmt.format(val),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 1,
                          getTitlesWidget: (val, _) {
                            const labels = ['30 Days', '90 Days', '365 Days'];
                            final idx = val.toInt();
                            if (idx < 0 || idx >= labels.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                labels[idx],
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    betweenBarsData: [
                      BetweenBarsData(
                        fromIndex: 0,
                        toIndex: 2,
                        color: Colors.indigo.withValues(alpha: 0.16),
                      ),
                    ],
                    lineBarsData: [
                      LineChartBarData(
                        spots: upperSpots,
                        isCurved: true,
                        color: Colors.indigo.withValues(alpha: 0.45),
                        barWidth: 1.5,
                        dashArray: const [6, 4],
                        dotData: const FlDotData(show: false),
                      ),
                      LineChartBarData(
                        spots: midSpots,
                        isCurved: true,
                        color: TmgColors.primaryNavy,
                        barWidth: 3,
                        dotData: const FlDotData(show: true),
                      ),
                      LineChartBarData(
                        spots: lowerSpots,
                        isCurved: true,
                        color: Colors.indigo.withValues(alpha: 0.45),
                        barWidth: 1.5,
                        dashArray: const [6, 4],
                        dotData: const FlDotData(show: false),
                      ),
                      LineChartBarData(
                        spots: profitSpots,
                        isCurved: true,
                        color: TmgColors.statusGreen,
                        barWidth: 2.5,
                        dotData: const FlDotData(show: true),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _pnlRow(
                '30-Day Projected Revenue',
                f30.projectedRevenue.format(),
                TmgColors.primaryNavy,
                bold: true,
              ),
              _pnlRow(
                '30-Day Projected Net Profit',
                '${f30.projectedNetProfit.format()} (${f30.projectedNetMarginPercent}%)',
                TmgColors.statusGreen,
              ),
              _pnlRow(
                '90-Day Projected Revenue',
                f90.projectedRevenue.format(),
                Colors.black87,
              ),
              _pnlRow(
                '365-Day Annualized Run-Rate',
                f365.projectedRevenue.format(),
                TmgColors.primaryNavy,
                bold: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildRiskHeatMapGrid(rc.findings),
        const SizedBox(height: 10),
        const Text(
          'EXPLAINABLE ROOT-CAUSE & MARGIN LEAK AUDIT',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 6),
        if (rc.findings.isEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: TmgColors.statusGreen.withValues(alpha: 0.35),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: TmgColors.statusGreen,
                  size: 20,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No margin compression or negative-margin SKUs detected across your Business Knowledge Graph.',
                    style: TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                ),
              ],
            ),
          )
        else
          ...rc.findings.asMap().entries.map((entry) {
            final rank = entry.key + 1;
            final f = entry.value;
            final sevColor = rank == 1
                ? TmgColors.statusRed
                : rank == 2
                ? Colors.deepOrange
                : TmgColors.accentGold;
            final sevLabel = rank == 1
                ? 'HIGH'
                : rank == 2
                ? 'MEDIUM'
                : 'LOW';
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: sevColor.withValues(alpha: 0.4)),
              ),
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: sevColor,
                  child: Text(
                    '#$rank',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        f.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: sevColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        sevLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: sevColor,
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: Text(
                  '${f.evidence.toAuditSummary()}\nAction: ${f.recommendedAction}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildRiskHeatMapGrid(List findings) {
    const categories = ['Margin', 'Inventory', 'Expenses', 'Cashflow'];
    const severities = ['HIGH', 'MEDIUM', 'LOW'];
    String classifyCategory(RootCauseFinding f) {
      final text = '${f.title} ${f.evidence.explanation}'.toLowerCase();
      if (text.contains('stock') ||
          text.contains('sku') ||
          text.contains('inventory')) {
        return 'Inventory';
      }
      if (text.contains('expense') ||
          text.contains('opex') ||
          text.contains('cost')) {
        return 'Expenses';
      }
      if (text.contains('credit') ||
          text.contains('cash') ||
          text.contains('receivable')) {
        return 'Cashflow';
      }
      return 'Margin';
    }

    String classifySeverity(int rank, RootCauseFinding f) {
      if (rank == 0 || f.evidence.confidencePercent >= 85) return 'HIGH';
      if (rank == 1 || f.evidence.confidencePercent >= 70) return 'MEDIUM';
      return 'LOW';
    }

    final counts = <String, int>{};
    for (int i = 0; i < findings.length; i++) {
      final key =
          '${classifySeverity(i, findings[i])}|${classifyCategory(findings[i])}';
      counts[key] = (counts[key] ?? 0) + 1;
    }
    Color cellColor(String sev, int count) {
      if (count == 0) return Colors.grey.shade100;
      if (sev == 'HIGH') return TmgColors.statusRed.withValues(alpha: 0.85);
      if (sev == 'MEDIUM') return Colors.deepOrange.withValues(alpha: 0.78);
      return TmgColors.accentGold.withValues(alpha: 0.75);
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RISK HEAT MAP MATRIX (SEVERITY \u00D7 DOMAIN)',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 11,
              color: TmgColors.primaryNavy,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(width: 62),
              ...categories.map(
                (c) => Expanded(
                  child: Center(
                    child: Text(
                      c,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...severities.map(
            (sev) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 62,
                    child: Text(
                      sev,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: sev == 'HIGH'
                            ? TmgColors.statusRed
                            : sev == 'MEDIUM'
                            ? Colors.deepOrange
                            : TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                  ...categories.map((cat) {
                    final cnt = counts['$sev|$cat'] ?? 0;
                    return Expanded(
                      child: Container(
                        height: 26,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: cellColor(sev, cnt),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Center(
                          child: Text(
                            '$cnt',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: cnt > 0 ? Colors.white : Colors.black45,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendView(List records) {
    final now = DateTime.now();
    final scopedRecords = records.where((r) {
      final d = r.date as DateTime;
      return switch (_timeframe) {
        'DAY' => d.year == now.year && d.month == now.month && d.day == now.day,
        'WEEK' => now.difference(d).inDays >= 0 && now.difference(d).inDays < 7,
        'MONTH' => d.year == now.year && d.month == now.month,
        _ => d.year == now.year,
      };
    }).toList();
    final labels = switch (_timeframe) {
      'DAY' => ['6a', '9a', '12p', '3p', '6p', '9p'],
      'WEEK' => ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
      'MONTH' => ['W1', 'W2', 'W3', 'W4'],
      _ => [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ],
    };
    final salesVals = List.filled(labels.length, 0.0);
    final expVals = List.filled(labels.length, 0.0);
    for (final r in scopedRecords) {
      final idx = switch (_timeframe) {
        'DAY' => ((r.date.hour - 6) ~/ 3).clamp(0, labels.length - 1),
        'WEEK' => (r.date.weekday - 1).clamp(0, labels.length - 1),
        'MONTH' => ((r.date.day - 1) ~/ 8).clamp(0, labels.length - 1),
        _ => (r.date.month - 1).clamp(0, labels.length - 1),
      };
      if (!r.isClosedDay && r.totalSalesUGX > 0) {
        salesVals[idx] += r.totalSalesUGX;
      }
      expVals[idx] += r.totalExpensesUGX;
    }
    final hasLiveSales = salesVals.any((v) => v > 0);
    final maxSales = hasLiveSales
        ? salesVals.reduce((a, b) => a > b ? a : b)
        : 100000.0;
    final maxExp = expVals.any((v) => v > 0)
        ? expVals.reduce((a, b) => a > b ? a : b)
        : 0.0;
    final maxY = (maxSales > maxExp ? maxSales : maxExp) * 1.25;
    int peakIdx = 0;
    int lowIdx = 0;
    for (int i = 1; i < salesVals.length; i++) {
      if (salesVals[i] > salesVals[peakIdx]) peakIdx = i;
      if (salesVals[i] < salesVals[lowIdx]) lowIdx = i;
    }
    final fmt = NumberFormat.compact(locale: 'en_US');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _legendDot(TmgColors.primaryNavy, 'Sales'),
                _legendDot(TmgColors.accentGold, 'Peak'),
                _legendDot(TmgColors.statusRed, 'Expenses'),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton(
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: 'AREA',
                      label: Text('Area', style: TextStyle(fontSize: 11)),
                    ),
                    ButtonSegment(
                      value: 'BAR',
                      label: Text('Bars', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                  selected: {_trendChartStyle},
                  onSelectionChanged: (s) =>
                      setState(() => _trendChartStyle = s.first),
                ),
                const SizedBox(width: 8),
                DropdownButton(
                  value: _timeframe,
                  isDense: true,
                  items: const [
                    DropdownMenuItem(
                      value: 'DAY',
                      child: Text('DAY', style: TextStyle(fontSize: 11)),
                    ),
                    DropdownMenuItem(
                      value: 'WEEK',
                      child: Text('WEEK', style: TextStyle(fontSize: 11)),
                    ),
                    DropdownMenuItem(
                      value: 'MONTH',
                      child: Text('MONTH', style: TextStyle(fontSize: 11)),
                    ),
                    DropdownMenuItem(
                      value: 'YEAR',
                      child: Text('YEAR', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _timeframe = v);
                      widget.onTimeframeChanged?.call(v);
                    }
                  },
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8.0),
        SizedBox(
          height: 215,
          child: _trendChartStyle == 'AREA'
              ? LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: maxY,
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false,
                    ),
                    titlesData: _buildAxisTitles(
                      labels,
                      fmt,
                      peakIdx,
                      hasLiveSales,
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: List.generate(
                          labels.length,
                          (i) => FlSpot(i.toDouble(), salesVals[i]),
                        ),
                        isCurved: true,
                        color: TmgColors.primaryNavy,
                        barWidth: 3,
                        dotData: FlDotData(
                          show: true,
                          getDotPainter: (spot, percent, barData, index) =>
                              FlDotCirclePainter(
                                radius: index == peakIdx && hasLiveSales
                                    ? 5
                                    : 3,
                                color: index == peakIdx && hasLiveSales
                                    ? TmgColors.accentGold
                                    : TmgColors.primaryNavy,
                                strokeWidth: 1.5,
                                strokeColor: Colors.white,
                              ),
                        ),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              TmgColors.primaryNavy.withValues(alpha: 0.25),
                              TmgColors.primaryNavy.withValues(alpha: 0.02),
                            ],
                          ),
                        ),
                      ),
                      LineChartBarData(
                        spots: List.generate(
                          labels.length,
                          (i) => FlSpot(i.toDouble(), expVals[i]),
                        ),
                        isCurved: true,
                        color: TmgColors.statusRed,
                        barWidth: 2,
                        dashArray: const [6, 4],
                        dotData: const FlDotData(show: false),
                      ),
                    ],
                  ),
                )
              : BarChart(
                  BarChartData(
                    barTouchData: const BarTouchData(enabled: false),
                    maxY: maxY,
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false,
                    ),
                    titlesData: _buildAxisTitles(
                      labels,
                      fmt,
                      peakIdx,
                      hasLiveSales,
                    ),
                    barGroups: List.generate(
                      labels.length,
                      (index) => BarChartGroupData(
                        x: index,
                        barsSpace: 3,
                        barRods: [
                          BarChartRodData(
                            toY: salesVals[index],
                            color: index == peakIdx && hasLiveSales
                                ? TmgColors.accentGold
                                : TmgColors.primaryNavy,
                            width: _timeframe == 'YEAR' ? 8 : 13,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                          BarChartRodData(
                            toY: expVals[index],
                            color: TmgColors.statusRed.withValues(alpha: 0.75),
                            width: _timeframe == 'YEAR' ? 6 : 9,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 8.0),
        Text(
          hasLiveSales
              ? 'PEAK (${labels[peakIdx]}): ${CurrencyService.format(salesVals[peakIdx], currencyCode)} \u2022 LOWEST (${labels[lowIdx]}): ${CurrencyService.format(salesVals[lowIdx], currencyCode)}'
              : 'Record a sale to see Sales vs Expenses here.',
          style: const TextStyle(
            color: TmgColors.accentGold,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  FlTitlesData _buildAxisTitles(
    List labels,
    NumberFormat fmt,
    int peakIdx,
    bool hasLiveSales,
  ) {
    return FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 44,
          getTitlesWidget: (val, meta) {
            if (val == meta.max &&
                val != 0 &&
                (val % meta.appliedInterval).abs() > 0.001) {
              return const SizedBox.shrink();
            }
            if (val != 0 &&
                val != meta.max &&
                (meta.max - val).abs() < meta.appliedInterval * 0.55) {
              return const SizedBox.shrink();
            }
            return Text(
              fmt.format(val),
              maxLines: 1,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            );
          },
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          interval: 1,
          getTitlesWidget: (val, meta) {
            final i = val.toInt();
            if (i < 0 || i >= labels.length) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: i == peakIdx && hasLiveSales
                      ? FontWeight.w700
                      : FontWeight.w400,
                  color: i == peakIdx && hasLiveSales
                      ? TmgColors.accentGold
                      : Colors.black87,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPnlWaterfallChart(AiBusinessReport report) {
    final gross = report.grossSalesUGX.clamp(0.0, double.infinity);
    final cogs = report.cogsUGX.clamp(0.0, gross);
    final grossProfit = (gross - cogs).clamp(0.0, double.infinity);
    final net = report.trueNetProfitUGX;
    final peak = [
      gross,
      grossProfit,
      net.abs(),
    ].reduce((a, b) => a > b ? a : b);
    final maxY = (peak > 0 ? peak : 1000.0) * 1.22;
    final fmt = NumberFormat.compact(locale: 'en_US');
    const stepLabels = ['Revenue', '-COGS', 'Gross', '-OpEx', 'Net'];
    final rods = <(double, double, Color)>[
      (0.0, gross, TmgColors.primaryNavy),
      (grossProfit, gross, Colors.deepOrange),
      (0.0, grossProfit, Colors.indigo),
      (net.clamp(0.0, grossProfit), grossProfit, TmgColors.statusRed),
      (
        0.0,
        net.clamp(0.0, double.infinity),
        net >= 0 ? TmgColors.statusGreen : TmgColors.statusRed,
      ),
    ];
    return SizedBox(
      height: 150,
      child: BarChart(
        BarChartData(
          barTouchData: const BarTouchData(enabled: false),
          minY: 0,
          maxY: maxY,
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                getTitlesWidget: (v, _) => Text(
                  fmt.format(v),
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i < 0 || i >= stepLabels.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      stepLabels[i],
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: List.generate(
            rods.length,
            (i) => BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  fromY: rods[i].$1,
                  toY: rods[i].$2,
                  color: rods[i].$3,
                  width: 22,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoriesAndPnlView(
    BusinessTypeConfig config,
    AiBusinessReport report,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: TmgColors.primaryNavy.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ACCOUNTING-GRADE PROFIT & LOSS WATERFALL',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 8),
              _buildPnlWaterfallChart(report),
              const Divider(height: 12),
              _pnlRow(
                '1. Gross Revenue (POS Sales)',
                CurrencyService.format(report.grossSalesUGX, currencyCode),
                Colors.black87,
              ),
              _pnlRow(
                '2. Less Cost of Goods Sold (COGS)',
                '- ${CurrencyService.format(report.cogsUGX, currencyCode)}',
                Colors.deepOrange,
              ),
              _pnlRow(
                '3. Gross Profit (${report.grossMarginPercent.toStringAsFixed(1)}% Margin)',
                CurrencyService.format(report.grossProfitUGX, currencyCode),
                TmgColors.primaryNavy,
                bold: true,
              ),
              _pnlRow(
                '4. Less Shift Operating Expenses',
                '- ${CurrencyService.format(report.operatingExpensesUGX, currencyCode)}',
                TmgColors.statusRed,
              ),
              const Divider(height: 10),
              _pnlRow(
                '5. TRUE NET PROFIT (${report.netMarginPercent.toStringAsFixed(1)}%)',
                CurrencyService.format(report.trueNetProfitUGX, currencyCode),
                report.trueNetProfitUGX >= 0
                    ? TmgColors.statusGreen
                    : TmgColors.statusRed,
                bold: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'SALES & PROFIT BY CATEGORY (${config.title.toUpperCase()}) \u2022 TAP TO CROSS-FILTER',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 11,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 6),
        if (report.categoryBreakdown.isEmpty)
          const Text(
            'No category sales yet. Record sales to see category share and profit.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          )
        else
          ...report.categoryBreakdown.map((cat) {
            final isSelected = _filterCtx.selectedCategory == cat.category;
            return InkWell(
              onTap: () => _filterCtx.toggleCategory(cat.category),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${isSelected ? "\u2713 " : ""}${cat.category} (${cat.unitsSold} ${config.unitLabel})',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: isSelected
                                  ? TmgColors.accentGold
                                  : Colors.black87,
                            ),
                          ),
                        ),
                        Text(
                          '${CurrencyService.format(cat.revenueUGX, currencyCode)} (${cat.sharePercent.toStringAsFixed(1)}%)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Est. Gross Profit: ${CurrencyService.format(cat.profitUGX, currencyCode)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: TmgColors.statusGreen,
                      ),
                    ),
                    const SizedBox(height: 3),
                    LinearProgressIndicator(
                      value: (cat.sharePercent / 100.0).clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: Colors.grey.shade200,
                      color: isSelected
                          ? TmgColors.accentGold
                          : TmgColors.primaryNavy,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _pnlRow(String label, String value, Color color, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStaffAndPeakHoursView(AiBusinessReport report) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: TmgColors.accentGold),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PEAK RUSH WINDOW',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      report.peakHourLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: TmgColors.statusGreen),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'BUSIEST DAY OF WEEK',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      report.busiestDayLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: TmgColors.statusGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'CASHIER PERFORMANCE & DISCOUNT LEAKAGE AUDIT',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 6),
        if (report.cashierRanking.isEmpty)
          const Text(
            'No staff receipts yet. Sales volume, basket size and discount % appear here.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          )
        else
          ...report.cashierRanking.map((c) {
            final isHighDiscount =
                c.discountRatePercent > 10.0 && c.totalDiscountsUGX > 0;
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 15,
                backgroundColor: isHighDiscount
                    ? TmgColors.statusRed
                    : TmgColors.primaryNavy,
                child: Text(
                  c.cashierName.isEmpty
                      ? '?'
                      : c.cashierName.substring(0, 1).toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              title: Text(
                '${c.cashierName} (${c.receiptCount} receipts)',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                'Avg Basket: ${CurrencyService.format(c.avgBasketUGX, currencyCode)} \u2022 Discounts: ${CurrencyService.format(c.totalDiscountsUGX, currencyCode)} (${c.discountRatePercent.toStringAsFixed(1)}%)',
                style: TextStyle(
                  fontSize: 11,
                  color: isHighDiscount ? TmgColors.statusRed : Colors.black54,
                ),
              ),
              trailing: Text(
                CurrencyService.format(c.totalSalesUGX, currencyCode),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: TmgColors.statusGreen,
                  fontSize: 12,
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildPaymentMixView(List receipts) {
    final totals = <PaymentMethod, double>{
      for (final m in PaymentMethod.values) m: 0,
    };
    double grandTotal = 0;
    for (final r in receipts) {
      totals[r.paymentMethod] =
          (totals[r.paymentMethod] ?? 0) + r.finalTotalUGX;
      grandTotal += r.finalTotalUGX;
    }
    if (grandTotal <= 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'No receipts yet. Cash, Mobile Money, Card and Credit mix appears here.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: PaymentMethod.values.map((method) {
        final amt = totals[method] ?? 0;
        final pct = grandTotal > 0 ? (amt / grandTotal) : 0.0;
        final color = method == PaymentMethod.creditPayLater
            ? Colors.deepOrange
            : method == PaymentMethod.mtnMomo
            ? TmgColors.accentGold
            : method == PaymentMethod.airtelMoney
            ? TmgColors.statusRed
            : TmgColors.statusGreen;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    method.displayName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    '${CurrencyService.format(amt, currencyCode)} (${(pct * 100).toStringAsFixed(1)}%)',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: pct.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: Colors.grey.shade200,
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildBranchRankingView(BusinessModel biz, List allBizRecords) {
    final ranked =
        biz.branches.map((b) {
          final bRecs = allBizRecords.where(
            (r) => r.branchId == b.id && !r.isClosedDay,
          );
          final sales = bRecs.fold(0.0, (s, r) => s + r.totalSalesUGX);
          final exp = allBizRecords
              .where((r) => r.branchId == b.id)
              .fold(0.0, (s, r) => s + r.totalExpensesUGX);
          return {'branch': b, 'sales': sales, 'profit': sales - exp};
        }).toList()..sort(
          (a, b) => (b['sales'] as double).compareTo(a['sales'] as double),
        );
    final topSales = ranked.isNotEmpty && (ranked.first['sales'] as double) > 0
        ? (ranked.first['sales'] as double)
        : 1.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'TAP A BRANCH TO CROSS-FILTER ALL CHARTS',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Colors.black54,
          ),
        ),
        const SizedBox(height: 6),
        ...List.generate(ranked.length, (i) {
          final row = ranked[i];
          final branch = row['branch'] as BranchModel;
          final sales = row['sales'] as double;
          final profit = row['profit'] as double;
          final isSelected = _filterCtx.selectedBranch == branch.name;
          final share = (sales / topSales).clamp(0.0, 1.0);
          return InkWell(
            onTap: () => _filterCtx.toggleBranch(branch.name),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? Colors.amber.shade50 : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected
                      ? TmgColors.accentGold
                      : Colors.grey.shade200,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: isSelected || i == 0
                            ? TmgColors.accentGold
                            : TmgColors.primaryNavy,
                        child: Text(
                          '#${i + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          branch.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        CurrencyService.format(sales, currencyCode),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: TmgColors.statusGreen,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Operating Profit: ${CurrencyService.format(profit, currencyCode)}',
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: share,
                    minHeight: 6,
                    backgroundColor: Colors.grey.shade200,
                    color: isSelected
                        ? TmgColors.accentGold
                        : TmgColors.primaryNavy,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTopItemsView(BusinessTypeConfig config, List items) {
    final soldItems = items.where((i) => i.unitsSold > 0).toList()
      ..sort((a, b) => b.unitsSold.compareTo(a.unitsSold));
    if (soldItems.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'No ${config.itemLabel.toLowerCase()} sales recorded yet. Sell items in Worker POS to rank top performers.',
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
      );
    }
    return Column(
      children: soldItems.take(5).map((item) {
        final rev = item.unitsSold * item.sellingPriceUGX;
        return ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            '${item.name} (${item.category})',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          subtitle: Text(
            '${item.unitsSold} ${config.unitLabel} sold \u2022 Margin: ${CurrencyService.format(item.unitProfitUGX, currencyCode)}/unit',
            style: const TextStyle(fontSize: 11),
          ),
          trailing: Text(
            CurrencyService.format(rev, currencyCode),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: TmgColors.primaryNavy,
              fontSize: 12,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAiAdvisorView(AiBusinessReport report) {
    final scoreColor = report.healthScore >= 80
        ? TmgColors.statusGreen
        : report.healthScore >= 60
        ? TmgColors.accentGold
        : TmgColors.statusRed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: TmgColors.primaryNavy.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: TmgColors.primaryNavy.withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'AI HEALTH SCORE: ${report.healthScore}/100',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: scoreColor,
                    ),
                  ),
                  Chip(
                    backgroundColor: scoreColor,
                    label: Text(
                      report.healthLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: (report.healthScore / 100.0).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: Colors.grey.shade200,
                color: scoreColor,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 6),
              Text(
                report.executiveSummary,
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                '30-Day Forecast Run-Rate: ${CurrencyService.format(report.projectedMonthlySalesUGX, currencyCode)} \u2022 Peak: ${report.peakHourLabel}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: TmgColors.primaryNavy,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8.0),
        ...report.insights.map((ins) {
          final badgeColor = ins.impactLevel == 'HIGH'
              ? TmgColors.statusRed
              : ins.impactLevel == 'MEDIUM'
              ? Colors.orange
              : TmgColors.statusGreen;
          return Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              leading: Icon(Icons.auto_awesome, color: badgeColor, size: 20),
              title: Text(
                ins.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              subtitle: Text(
                '${ins.explanation}\nAction: ${ins.recommendedAction}',
                style: const TextStyle(fontSize: 11),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _legendDot(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 11)),
    ],
  );
  Widget _buildSupplyAndWaterBiView(BusinessTypeConfig config) {
    final deliv = widget.store.deliveryKpisForActiveCompany();
    final supOwed = widget.store.suppliers.fold(
      0.0,
      (s, x) => s + x.balanceOwedUGX,
    );
    final wCusts = widget.store.waterCustomersForActiveCompany();
    final wBills = widget.store.waterBillsForActiveCompany();
    final wBilled = wBills.fold(0.0, (s, b) => s + b.totalAmount);
    final wPaid = wBills.fold(0.0, (s, b) => s + b.amountPaid);
    final wDue = wBills.fold(0.0, (s, b) => s + b.balanceDue);
    final collRate = wBilled <= 0 ? 100.0 : (wPaid / wBilled) * 100.0;
    final openTickets = widget.store
        .waterRepairTicketsForActiveCompany()
        .where((t) => t.status.name != 'resolved')
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.indigo.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'B2B SUPPLIER & FLEET DELIVERY BI',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'On-Time Delivery: ${deliv.onTimePercent.toStringAsFixed(0)}% \u2022 Delivered: ${deliv.deliveredOrders}/${deliv.totalOrders} \u2022 In Transit: ${deliv.inTransit} \u2022 SLA Delayed: ${deliv.slaDelayed}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Total Supplier Balance Owed: ${CurrencyService.format(supOwed, currencyCode)} (${widget.store.suppliers.length} active suppliers)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: supOwed > 0
                      ? Colors.deepOrange.shade800
                      : TmgColors.executiveGreen,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.teal.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.teal.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'WATER UTILITY & METERED BILLING BI',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Connections: ${wCusts.length} \u2022 Collection Rate: ${collRate.toStringAsFixed(0)}% \u2022 Open Repair Tickets: $openTickets',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Billed: ${CurrencyService.format(wBilled, currencyCode)} \u2022 Collected: ${CurrencyService.format(wPaid, currencyCode)} \u2022 Arrears: ${CurrencyService.format(wDue, currencyCode)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.primaryNavy,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
