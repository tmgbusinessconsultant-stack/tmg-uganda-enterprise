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

  const PowerBiSuite({
    super.key,
    required this.store,
    this.branchId = 'ALL',
    this.initialTimeframe = 'WEEK',
  });

  @override
  State<PowerBiSuite> createState() => _PowerBiSuiteState();
}

class _PowerBiSuiteState extends State<PowerBiSuite> {
  String get currencyCode => widget.store.currencyCode;
  String _viewMode = 'TREND';
  late String _timeframe = widget.initialTimeframe;
  final BiFilterContext _filterCtx = BiFilterContext();

  AiBusinessReport? _cachedReport;
  String _cachedSignature = '';

  @override
  void initState() {
    super.initState();
    _filterCtx.addListener(_onFilterChanged);
  }

  @override
  void dispose() {
    _filterCtx.removeListener(_onFilterChanged);
    _filterCtx.dispose();
    super.dispose();
  }

  void _onFilterChanged() {
    if (mounted) setState(() {});
  }

  bool get _canExportAndViewExecutiveBi {
    final role = (widget.store.currentUserRole ?? 'WORKER').trim().toUpperCase();
    return role == 'BOSS' || role == 'ADMIN' || role == 'SUPERVISOR' || role == 'CEO';
  }

  String _actorDisplayName(BusinessModel biz) {
    final name = widget.store.loggedInUserName.trim();
    return name.isNotEmpty ? name : biz.bossName;
  }

  TenantDataContext _buildTenantContext(BusinessModel biz) {
    final curr = biz.currencyCode.trim().isEmpty ? 'USD' : biz.currencyCode.trim().toUpperCase();
    final resolvedCountry = biz.countryCode.trim().isNotEmpty
        ? biz.countryCode.trim().toUpperCase()
        : 'US';
    final resolvedRole = (widget.store.currentUserRole ?? 'WORKER').trim().toUpperCase();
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
        'businessName': biz.businessName.trim().isNotEmpty ? biz.businessName.trim() : biz.bossName,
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
    final sig =
        '${biz.id}|${widget.branchId}|${filteredRecords.length}|${salesSum.toStringAsFixed(2)}|${expSum.toStringAsFixed(2)}|${branchItems.length}|${branchReceipts.length}|$latestReceiptIso|${widget.store.customers.length}|${tenantDatasets.length}|${_filterCtx.selectedBranch}|${_filterCtx.selectedCategory}';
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
    final config = BusinessTypeConfig.configs[biz.businessType]!;
    final tenant = _buildTenantContext(biz);

    final baseRecords = widget.branchId == 'ALL'
        ? widget.store.records
        : widget.store.records.where((r) => r.branchId == widget.branchId).toList();
    final branchItems = widget.store.itemsForBranch(widget.branchId);
    final branchReceipts = widget.store.receiptsForBranch(widget.branchId);

    // Apply reactive BiFilterContext slicers
    final branchIdByName = {for (final b in biz.branches) b.name: b.id};
    final activeBranchFilterId =
        _filterCtx.selectedBranch != null ? branchIdByName[_filterCtx.selectedBranch!] : null;

    final filteredRecords = activeBranchFilterId == null
        ? baseRecords
        : baseRecords.where((r) => r.branchId == activeBranchFilterId).toList();

    final filteredReceipts = branchReceipts.where((r) {
      if (activeBranchFilterId != null && r.branchId != activeBranchFilterId) return false;
      if (_filterCtx.selectedCategory != null &&
          !r.items.any((it) => _filterCtx.selectedCategory != null && it.category.trim().toLowerCase() == _filterCtx.selectedCategory!.trim().toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    final aiReport = _getMemoizedReport(biz, filteredRecords, branchItems, filteredReceipts);
    BusinessKnowledgeGraph? graph;
    try {
      graph = BusinessGraphEngine.buildGraph(
        tenant: tenant,
        business: biz,
        internalRecords: filteredRecords,
        internalItems: branchItems,
        internalReceipts: filteredReceipts,
        externalDatasets: BusinessGraphStore.datasetsFor(biz.id).where((d) => d.businessId == biz.id).toList(),
      );
    } catch (_) {
      graph = null;
    }

    final bizDisplayName =
        biz.businessName.trim().isNotEmpty ? biz.businessName.trim() : biz.bossName;

    return Material(
      type: MaterialType.transparency,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // TMG Intelligence OS Command Bar (Data Fabric + CEO Cockpit)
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
                Icon(Icons.lock_outline, size: 14, color: TmgColors.primaryNavy),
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
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
            OutlinedButton.icon(
              onPressed: graph == null ? null : () => _openDataFabricSheet(tenant),
              icon: const Icon(Icons.hub_rounded, size: 15),
              label: Text(
                (graph?.externalDatasetsLinked ?? 0) > 0
                    ? 'Data Fabric (${graph?.externalDatasetsLinked ?? 0} Linked)'
                    : 'Import Excel / CSV',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: Colors.white,
              ),
              onPressed: graph == null ? null : () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => CeoCockpitScreen(
                      tenant: tenant,
                      businessName: bizDisplayName,
                      graph: graph!,
                      ownerPhone: biz.phone,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.radar_rounded, size: 15),
              label: const Text('CEO Cockpit & Simulator', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),

        // Active Cross-Filter Slicer Banner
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
                const Icon(Icons.filter_alt, size: 15, color: TmgColors.primaryNavy),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Cross-Filter Active: ${[
                      if (_filterCtx.selectedBranch != null) 'Branch: ${_filterCtx.selectedBranch}',
                      if (_filterCtx.selectedCategory != null) 'Category: ${_filterCtx.selectedCategory}',
                    ].join(" \u2022 ")}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: TmgColors.primaryNavy),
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
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _modeChip('TREND', 'Sales vs Expenses', Icons.bar_chart),
              const SizedBox(width: 6),
              _modeChip('FORECAST_AI2', 'Forecast & Root Cause', Icons.trending_up),
              const SizedBox(width: 6),
              _modeChip('CATEGORIES', 'Categories & P&L', Icons.pie_chart),
              const SizedBox(width: 6),
              _modeChip('STAFF', 'Staff & Peak Hours', Icons.groups),
              const SizedBox(width: 6),
              _modeChip('PAYMENTS', 'Payment Channels', Icons.account_balance_wallet),
              const SizedBox(width: 6),
              _modeChip('BRANCHES', 'Branch Ranking', Icons.storefront),
              const SizedBox(width: 6),
              _modeChip('TOP_ITEMS', 'Top ${config.itemLabel}s', Icons.star),
              const SizedBox(width: 6),
              _modeChip('SUPPLY_WATER', 'Supply & Water BI', Icons.local_shipping),
              const SizedBox(width: 6),
              _modeChip('AI', 'AI Advisor (${aiReport.healthScore}/100)', Icons.auto_awesome),
            ],
          ),
        ),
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
          _buildSupplyAndWaterBiView()
        else
          _buildAiAdvisorView(aiReport),
      ],
      ),
    );
  }

  Widget _modeChip(String mode, String label, IconData icon) {
    final selected = _viewMode == mode;
    return Material(
      type: MaterialType.transparency,
      child: ChoiceChip(
        avatar: Icon(icon, size: 15, color: selected ? Colors.white : TmgColors.primaryNavy),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.white : TmgColors.primaryNavy,
          ),
        ),
        selectedColor: TmgColors.primaryNavy,
        selected: selected,
        onSelected: (val) => setState(() => _viewMode = mode),
      ),
    );
  }

  Widget _buildForecastAndRootCauseView(TenantDataContext tenant, BusinessKnowledgeGraph graph) {
    final rc = RootCauseEngine.analyze(tenant: tenant, graph: graph);
    final fc = ForecastEngine.generateForecast(tenant: tenant, graph: graph);
    final f30 = fc.horizon(30);
    final f90 = fc.horizon(90);
    final f365 = fc.horizon(365);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: TmgColors.primaryNavy.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'PREDICTIVE REVENUE & PROFIT HORIZONS',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, color: TmgColors.primaryNavy),
                  ),
                  Text(
                    'Confidence ${fc.evidence.confidencePercent}%',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: TmgColors.statusGreen),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _pnlRow('30-Day Projected Revenue', f30.projectedRevenue.format(), TmgColors.primaryNavy, bold: true),
              _pnlRow('30-Day Projected Net Profit', '${f30.projectedNetProfit.format()} (${f30.projectedNetMarginPercent}%)', TmgColors.statusGreen),
              _pnlRow('90-Day Projected Revenue', f90.projectedRevenue.format(), Colors.black87),
              _pnlRow('365-Day Annualized Run-Rate', f365.projectedRevenue.format(), TmgColors.primaryNavy, bold: true),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'EXPLAINABLE ROOT-CAUSE & MARGIN LEAK AUDIT',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: Colors.black87),
        ),
        const SizedBox(height: 6),
        if (rc.findings.isEmpty)
          const Text(
            'No margin compression or negative-margin SKUs detected across your Business Knowledge Graph.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          )
        else
          ...rc.findings.map(
            (f) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.analytics_outlined, color: TmgColors.statusRed, size: 20),
                title: Text(f.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                subtitle: Text(
                  '${f.evidence.toAuditSummary()}\nAction: ${f.recommendedAction}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ),
      ],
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
      _ => ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
    };
    final salesVals = List.filled(labels.length, 0.0);
    final expVals = List.filled(labels.length, 0.0);
    for (final r in scopedRecords) {
      final idx = switch (_timeframe) {
        'DAY' => (r.date.hour ~/ 4).clamp(0, labels.length - 1),
        'WEEK' => (r.date.weekday - 1).clamp(0, labels.length - 1),
        'MONTH' => ((r.date.day - 1) ~/ 8).clamp(0, labels.length - 1),
        _ => (r.date.month - 1).clamp(0, labels.length - 1)
      };
      if (!r.isClosedDay && r.totalSalesUGX > 0) salesVals[idx] += r.totalSalesUGX;
      expVals[idx] += r.totalExpensesUGX;
    }
    final hasLiveSales = salesVals.any((v) => v > 0);
    final maxSales = hasLiveSales ? salesVals.reduce((a, b) => a > b ? a : b) : 100000.0;
    final maxExp = expVals.any((v) => v > 0) ? expVals.reduce((a, b) => a > b ? a : b) : 0.0;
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
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _legendDot(TmgColors.primaryNavy, 'Sales'),
                const SizedBox(width: 10.0),
                _legendDot(TmgColors.accentGold, 'Peak'),
                const SizedBox(width: 10.0),
                _legendDot(TmgColors.statusRed, 'Expenses'),
              ],
            ),
            DropdownButton(
              value: _timeframe,
              isDense: true,
              items: const [
                DropdownMenuItem(value: 'DAY', child: Text('DAY', style: TextStyle(fontSize: 11))),
                DropdownMenuItem(value: 'WEEK', child: Text('WEEK', style: TextStyle(fontSize: 11))),
                DropdownMenuItem(value: 'MONTH', child: Text('MONTH', style: TextStyle(fontSize: 11))),
                DropdownMenuItem(value: 'YEAR', child: Text('YEAR', style: TextStyle(fontSize: 11))),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _timeframe = v);
              },
            ),
          ],
        ),
        const SizedBox(height: 8.0),
        SizedBox(
          height: 210,
          child: BarChart(
            BarChartData(
              maxY: maxY,
              borderData: FlBorderData(show: false),
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    getTitlesWidget: (val, meta) {
                      if (val == meta.max && val != 0 && (val % meta.appliedInterval).abs() > 0.001) {
                        return const SizedBox.shrink();
                      }
                      if (val != 0 && val != meta.max && (meta.max - val).abs() < meta.appliedInterval * 0.55) {
                        return const SizedBox.shrink();
                      }
                      return Text(fmt.format(val), maxLines: 1, style: const TextStyle(fontSize: 10, color: Colors.black54));
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (val, meta) {
                      final i = val.toInt();
                      if (i < 0 || i >= labels.length) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          labels[i],
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: i == peakIdx && hasLiveSales ? FontWeight.bold : FontWeight.normal,
                            color: i == peakIdx && hasLiveSales ? TmgColors.accentGold : Colors.black87,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: List.generate(
                labels.length,
                (index) => BarChartGroupData(
                  x: index,
                  barsSpace: 3,
                  barRods: [
                    BarChartRodData(
                      toY: salesVals[index],
                      color: index == peakIdx && hasLiveSales ? TmgColors.accentGold : TmgColors.primaryNavy,
                      width: _timeframe == 'YEAR' ? 8 : 13,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                    BarChartRodData(
                      toY: expVals[index],
                      color: TmgColors.statusRed.withValues(alpha: 0.75),
                      width: _timeframe == 'YEAR' ? 6 : 9,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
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
              : 'Complete a POS checkout to visualize live Sales vs. Expenses bars.',
          style: const TextStyle(color: TmgColors.accentGold, fontWeight: FontWeight.bold, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildCategoriesAndPnlView(BusinessTypeConfig config, AiBusinessReport report) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: TmgColors.primaryNavy.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ACCOUNTING-GRADE PROFIT & LOSS WATERFALL',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: TmgColors.primaryNavy),
              ),
              const SizedBox(height: 6),
              _pnlRow('1. Gross Revenue (POS Sales)', CurrencyService.format(report.grossSalesUGX, currencyCode), Colors.black87),
              _pnlRow('2. Less Cost of Goods Sold (COGS)', '- ${CurrencyService.format(report.cogsUGX, currencyCode)}', Colors.deepOrange),
              _pnlRow(
                '3. Gross Profit (${report.grossMarginPercent.toStringAsFixed(1)}% Margin)',
                CurrencyService.format(report.grossProfitUGX, currencyCode),
                TmgColors.primaryNavy,
                bold: true,
              ),
              _pnlRow('4. Less Shift Operating Expenses', '- ${CurrencyService.format(report.operatingExpensesUGX, currencyCode)}', TmgColors.statusRed),
              const Divider(height: 10),
              _pnlRow(
                '5. TRUE NET PROFIT (${report.netMarginPercent.toStringAsFixed(1)}%)',
                CurrencyService.format(report.trueNetProfitUGX, currencyCode),
                report.trueNetProfitUGX >= 0 ? TmgColors.statusGreen : TmgColors.statusRed,
                bold: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'SALES & PROFIT BY CATEGORY (${config.title.toUpperCase()}) \u2022 TAP TO CROSS-FILTER',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black87),
        ),
        const SizedBox(height: 6),
        if (report.categoryBreakdown.isEmpty)
          const Text(
            'No category sales recorded yet. Complete POS checkouts to see category share & profit.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          )
        else
          ...report.categoryBreakdown.map(
            (cat) {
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
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: isSelected ? TmgColors.accentGold : Colors.black87,
                              ),
                            ),
                          ),
                          Text(
                            '${CurrencyService.format(cat.revenueUGX, currencyCode)} (${cat.sharePercent.toStringAsFixed(1)}%)',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      Text(
                        'Est. Gross Profit: ${CurrencyService.format(cat.profitUGX, currencyCode)}',
                        style: const TextStyle(fontSize: 10.5, color: TmgColors.statusGreen),
                      ),
                      const SizedBox(height: 3),
                      LinearProgressIndicator(
                        value: (cat.sharePercent / 100.0).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: Colors.grey.shade200,
                        color: isSelected ? TmgColors.accentGold : TmgColors.primaryNavy,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _pnlRow(String label, String value, Color color, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          Text(value, style: TextStyle(fontSize: 11.5, fontWeight: bold ? FontWeight.bold : FontWeight.w600, color: color)),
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
                    const Text('PEAK RUSH WINDOW', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54)),
                    const SizedBox(height: 2),
                    Text(report.peakHourLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: TmgColors.primaryNavy)),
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
                    const Text('BUSIEST DAY OF WEEK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54)),
                    const SizedBox(height: 2),
                    Text(report.busiestDayLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: TmgColors.statusGreen)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'CASHIER PERFORMANCE & DISCOUNT LEAKAGE AUDIT',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: Colors.black87),
        ),
        const SizedBox(height: 6),
        if (report.cashierRanking.isEmpty)
          const Text(
            'No cashier POS receipts yet. Once staff complete checkouts, their sales volume, basket size & discount % appear here.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          )
        else
          ...report.cashierRanking.map((c) {
            final isHighDiscount = c.discountRatePercent > 10.0 && c.totalDiscountsUGX > 0;
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 15,
                backgroundColor: isHighDiscount ? TmgColors.statusRed : TmgColors.primaryNavy,
                child: Text(
                  c.cashierName.substring(0, 1).toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
              title: Text(
                '${c.cashierName} (${c.receiptCount} receipts)',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
              ),
              subtitle: Text(
                'Avg Basket: ${CurrencyService.format(c.avgBasketUGX, currencyCode)} \u2022 Discounts: ${CurrencyService.format(c.totalDiscountsUGX, currencyCode)} (${c.discountRatePercent.toStringAsFixed(1)}%)',
                style: TextStyle(fontSize: 11, color: isHighDiscount ? TmgColors.statusRed : Colors.black54),
              ),
              trailing: Text(
                CurrencyService.format(c.totalSalesUGX, currencyCode),
                style: const TextStyle(fontWeight: FontWeight.bold, color: TmgColors.statusGreen, fontSize: 12),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildPaymentMixView(List receipts) {
    final totals = <PaymentMethod, double>{for (final m in PaymentMethod.values) m: 0};
    double grandTotal = 0;
    for (final r in receipts) {
      totals[r.paymentMethod] = (totals[r.paymentMethod] ?? 0) + r.finalTotalUGX;
      grandTotal += r.finalTotalUGX;
    }
    if (grandTotal <= 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'No itemized POS receipts recorded yet. Complete checkouts with Cash, Mobile Money, Card, or Credit to see payment distribution.',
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
                  Text(method.displayName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  Text('${CurrencyService.format(amt, currencyCode)} (${(pct * 100).toStringAsFixed(1)}%)', style: const TextStyle(fontSize: 12)),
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
    final ranked = biz.branches.map((b) {
      final bRecs = allBizRecords.where((r) => r.branchId == b.id && !r.isClosedDay);
      final sales = bRecs.fold(0.0, (s, r) => s + r.totalSalesUGX);
      final exp = allBizRecords.where((r) => r.branchId == b.id).fold(0.0, (s, r) => s + r.totalExpensesUGX);
      return {'branch': b, 'sales': sales, 'profit': sales - exp};
    }).toList()
      ..sort((a, b) => (b['sales'] as double).compareTo(a['sales'] as double));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'TAP A BRANCH TO CROSS-FILTER ALL CHARTS',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.black54),
        ),
        const SizedBox(height: 4),
        ...List.generate(ranked.length, (i) {
          final row = ranked[i];
          final branch = row['branch'] as BranchModel;
          final sales = row['sales'] as double;
          final profit = row['profit'] as double;
          final isSelected = _filterCtx.selectedBranch == branch.name;
          return ListTile(
            dense: true,
            selected: isSelected,
            selectedTileColor: Colors.amber.shade50,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            onTap: () => _filterCtx.toggleBranch(branch.name),
            leading: CircleAvatar(
              radius: 13,
              backgroundColor: isSelected || i == 0 ? TmgColors.accentGold : TmgColors.primaryNavy,
              child: Text('#${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
            title: Text(branch.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            subtitle: Text('Operating Margin: ${CurrencyService.format(profit, currencyCode)}', style: const TextStyle(fontSize: 11)),
            trailing: Text(
              CurrencyService.format(sales, currencyCode),
              style: const TextStyle(fontWeight: FontWeight.bold, color: TmgColors.statusGreen, fontSize: 13),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTopItemsView(BusinessTypeConfig config, List items) {
    final soldItems = items.where((i) => i.unitsSold > 0).toList()..sort((a, b) => b.unitsSold.compareTo(a.unitsSold));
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
          title: Text('${item.name} (${item.category})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          subtitle: Text('${item.unitsSold} ${config.unitLabel} sold \u2022 Margin: ${CurrencyService.format(item.unitProfitUGX, currencyCode)}/unit', style: const TextStyle(fontSize: 11)),
          trailing: Text(
            CurrencyService.format(rev, currencyCode),
            style: const TextStyle(fontWeight: FontWeight.bold, color: TmgColors.primaryNavy, fontSize: 12),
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
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: TmgColors.primaryNavy.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('AI HEALTH SCORE: ${report.healthScore}/100', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: scoreColor)),
                  Chip(
                    backgroundColor: scoreColor,
                    label: Text(report.healthLabel, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(report.executiveSummary, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                '30-Day Forecast Run-Rate: ${CurrencyService.format(report.projectedMonthlySalesUGX, currencyCode)} \u2022 Peak: ${report.peakHourLabel}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: TmgColors.primaryNavy),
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
              title: Text(ins.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              subtitle: Text('${ins.explanation}\nAction: ${ins.recommendedAction}', style: const TextStyle(fontSize: 11)),
            ),
          );
        }),
      ],
    );
  }

  Widget _legendDot(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      );

  Widget _buildSupplyAndWaterBiView() {
    final deliv = widget.store.deliveryKpisForActiveCompany();
    final supOwed = widget.store.suppliers.fold<double>(0.0, (s, x) => s + x.balanceOwedUGX);
    final wCusts = widget.store.waterCustomersForActiveCompany();
    final wBills = widget.store.waterBillsForActiveCompany();
    final wBilled = wBills.fold<double>(0.0, (s, b) => s + b.totalAmount);
    final wPaid = wBills.fold<double>(0.0, (s, b) => s + b.amountPaid);
    final wDue = wBills.fold<double>(0.0, (s, b) => s + b.balanceDue);
    final collRate = wBilled <= 0 ? 100.0 : (wPaid / wBilled) * 100.0;
    final openTickets = widget.store.waterRepairTicketsForActiveCompany().where((t) => t.status.name != 'resolved').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.indigo.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('B2B SUPPLIER & FLEET DELIVERY BI', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: TmgColors.primaryNavy)),
              const SizedBox(height: 6),
              Text(
                'On-Time Delivery: ${deliv.onTimePercent.toStringAsFixed(0)}% \u2022 Delivered: ${deliv.deliveredOrders}/${deliv.totalOrders} \u2022 In Transit: ${deliv.inTransit} \u2022 SLA Delayed: ${deliv.slaDelayed}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Total Supplier Balance Owed: ${CurrencyService.format(supOwed, currencyCode)} (${widget.store.suppliers.length} active suppliers)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: supOwed > 0 ? Colors.deepOrange.shade800 : TmgColors.executiveGreen),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.teal.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.teal.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('WATER UTILITY & METERED BILLING BI', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: TmgColors.primaryNavy)),
              const SizedBox(height: 6),
              Text(
                'Connections: ${wCusts.length} \u2022 Collection Rate: ${collRate.toStringAsFixed(0)}% \u2022 Open Repair Tickets: $openTickets',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Billed: ${CurrencyService.format(wBilled, currencyCode)} \u2022 Collected: ${CurrencyService.format(wPaid, currencyCode)} \u2022 Arrears: ${CurrencyService.format(wDue, currencyCode)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: TmgColors.primaryNavy),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
