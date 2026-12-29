// F1 family: docs/families/F1.md
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/governance/tenant_data_context.dart';
import 'ask_business_copilot_card.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/analytics/forecast_engine.dart';
import '../../../services/analytics/root_cause_engine.dart';
import '../../../services/autonomous/autonomous_briefing_scheduler.dart';
import '../../../services/graph/business_graph_engine.dart';

import '../../../widgets/tmg_messenger.dart';

class CeoCockpitScreen extends StatefulWidget {
  final TenantDataContext tenant;
  final String businessName;
  final BusinessKnowledgeGraph graph;
  final String? ownerPhone;

  const CeoCockpitScreen({
    super.key,
    required this.tenant,
    required this.businessName,
    required this.graph,
    this.ownerPhone,
  });

  @override
  State<CeoCockpitScreen> createState() => _CeoCockpitScreenState();
}

class _CeoCockpitScreenState extends State<CeoCockpitScreen> {
  String _selectedRole = 'CEO';
  double _priceDeltaPct = 0.0;
  double _supplierCostDeltaPct = 0.0;
  double _opexDeltaPct = 0.0;
  final ScrollController _roleScrollCtrl = ScrollController();

  static const List<String> _roles = [
    'BOARD',
    'INVESTOR',
    'CEO',
    'REGIONAL_MANAGER',
    'BRANCH_MANAGER',
  ];

  @override
  void dispose() {
    _roleScrollCtrl.dispose();
    super.dispose();
  }

  void _scrollRolesBy(double offset) {
    if (!_roleScrollCtrl.hasClients) return;
    final target = (_roleScrollCtrl.offset + offset).clamp(
      0.0,
      _roleScrollCtrl.position.maxScrollExtent,
    );
    _roleScrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.graph;
    final curr = widget.tenant.currencyCode;
    final rootCause = RootCauseEngine.analyze(tenant: widget.tenant, graph: g);
    final simForecast = ForecastEngine.generateForecast(
      tenant: widget.tenant,
      graph: g,
      scenario: WhatIfScenarioInput(
        priceChangePercent: _priceDeltaPct,
        supplierCostChangePercent: _supplierCostDeltaPct,
        expenseChangePercent: _opexDeltaPct,
      ),
    );
    final briefing = AutonomousBriefingScheduler.generateMorningBriefing(
      tenant: widget.tenant,
      businessName: widget.businessName,
      graph: g,
    );

    final f30 = simForecast.horizon(30);
    final f90 = simForecast.horizon(90);
    final f365 = simForecast.horizon(365);
    final riskLevel = rootCause.findings.isEmpty
        ? 'LOW RISK'
        : rootCause.findings.length == 1
        ? 'MODERATE RISK'
        : 'ELEVATED RISK';
    final riskColor = rootCause.findings.isEmpty
        ? TmgColors.statusGreen
        : rootCause.findings.length == 1
        ? TmgColors.accentGold
        : TmgColors.statusRed;

    return Scaffold(
      backgroundColor: TmgColors.bgLight,
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: Text(
          'CEO Cockpit \u2022 ${widget.businessName}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: TmgColors.onBrand,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: TmgColors.borderSubtle),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Scroll roles left',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 34,
                  ),
                  icon: const Icon(
                    Icons.chevron_left_rounded,
                    size: 20,
                    color: TmgColors.primaryNavy,
                  ),
                  onPressed: () => _scrollRolesBy(-140),
                ),
                Expanded(
                  child: ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        TmgColors.transparent,
                        TmgColors.textPrimary,
                        TmgColors.textPrimary,
                        TmgColors.transparent,
                      ],
                      stops: [0.0, 0.03, 0.97, 1.0],
                    ).createShader(bounds),
                    blendMode: BlendMode.dstIn,
                    child: SingleChildScrollView(
                      controller: _roleScrollCtrl,
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _roles.map((r) {
                          final sel = _selectedRole == r;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              selected: sel,
                              selectedColor: TmgColors.primaryNavy,
                              label: Text(
                                r,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: sel
                                      ? TmgColors.onBrand
                                      : TmgColors.primaryNavy,
                                ),
                              ),
                              onSelected: (val) =>
                                  setState(() => _selectedRole = r),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Scroll roles right',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 34,
                  ),
                  icon: const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: TmgColors.primaryNavy,
                  ),
                  onPressed: () => _scrollRolesBy(140),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A1F3A), Color(0xFF173F73)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: TmgColors.primaryNavy.withValues(alpha: 0.18),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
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
                        '$_selectedRole VIEW \u2022 ${g.externalDatasetsLinked} EXTERNAL SOURCES LINKED',
                        style: const TextStyle(
                          color: TmgColors.executiveGold,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: riskColor.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: riskColor),
                      ),
                      child: Text(
                        riskLevel,
                        style: const TextStyle(
                          color: TmgColors.onBrand,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildRoleKpis(g, f30, f365, rootCause),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            elevation: 1.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            size: 16,
                            color: TmgColors.primaryNavy,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'WHAT-IF MARGIN & FORECAST SIMULATOR',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          _priceDeltaPct = 0.0;
                          _supplierCostDeltaPct = 0.0;
                          _opexDeltaPct = 0.0;
                        }),
                        child: const Text(
                          'Reset',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildForecastTrajectoryChart(
                    f30,
                    f90,
                    f365,
                    simForecast.evidence.confidencePercent,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _horizonTile(
                          '30D NET PROFIT',
                          f30.projectedNetProfit.format(),
                          '${f30.projectedNetMarginPercent}% margin',
                          TmgColors.statusGreen,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _horizonTile(
                          '90D REVENUE',
                          f90.projectedRevenue.format(),
                          '${simForecast.evidence.confidencePercent}% conf.',
                          TmgColors.primaryNavy,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _horizonTile(
                          '365D RUN-RATE',
                          f365.projectedRevenue.format(),
                          '$curr • Projection',
                          TmgColors.info,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _sliderRow(
                    'Retail Price Adjustment',
                    _priceDeltaPct,
                    -15,
                    20,
                    (v) => setState(() => _priceDeltaPct = v),
                  ),
                  _sliderRow(
                    'Supplier / COGS Shift',
                    _supplierCostDeltaPct,
                    -15,
                    25,
                    (v) => setState(() => _supplierCostDeltaPct = v),
                  ),
                  _sliderRow(
                    'Operating Expense Shift',
                    _opexDeltaPct,
                    -20,
                    20,
                    (v) => setState(() => _opexDeltaPct = v),
                  ),
                  const Divider(),
                  Text(
                    '30-Day Net Profit: ${f30.projectedNetProfit.format()} (${f30.projectedNetMarginPercent}% margin)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: TmgColors.statusGreen,
                    ),
                  ),
                  Text(
                    '90-Day Revenue: ${f90.projectedRevenue.format()} \u2022 365-Day Run-Rate: ${f365.projectedRevenue.format()}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: TmgColors.textPrimary,
                    ),
                  ),
                  Text(
                    'Currency: $curr \u2022 ${simForecast.evidence.toAuditSummary()}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          AskBusinessCopilotCard(tenant: widget.tenant, graph: g),
          const SizedBox(height: 14),
          _buildRiskHeatMapGrid(rootCause.findings),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'EXPLAINABLE AI 2.0 \u2022 ROOT-CAUSE & LEAK AUDIT',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: TmgColors.primaryNavy,
                ),
              ),
              Text(
                '${rootCause.findings.length} Signal(s)',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (rootCause.findings.isEmpty)
            Card(
              color: TmgColors.activeSurface,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      color: TmgColors.statusGreen,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No margin leaks or negative-margin SKUs detected across your Business Knowledge Graph.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...rootCause.findings.asMap().entries.map((entry) {
              final rank = entry.key + 1;
              final f = entry.value;
              final sevColor = rank == 1
                  ? TmgColors.statusRed
                  : rank == 2
                  ? TmgColors.warning
                  : TmgColors.accentGold;
              final sevLabel = rank == 1
                  ? 'HIGH RISK'
                  : rank == 2
                  ? 'MEDIUM RISK'
                  : 'WATCH';
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: sevColor.withValues(alpha: 0.45)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: sevColor,
                            child: Text(
                              '#$rank',
                              style: const TextStyle(
                                color: TmgColors.onBrand,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              f.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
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
                      const SizedBox(height: 6),
                      Text(
                        'Impact: ${f.financialImpact.format()} \u2022 Confidence: ${f.evidence.confidencePercent}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: sevColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: (f.evidence.confidencePercent / 100.0).clamp(
                          0.0,
                          1.0,
                        ),
                        minHeight: 5,
                        backgroundColor: TmgColors.border,
                        color: sevColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        f.evidence.explanation,
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: TmgColors.activeSurface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Action: ${f.recommendedAction}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: TmgColors.statusGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 14),
          Card(
            color: TmgColors.warningSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: TmgColors.accentGold.withValues(alpha: 0.5),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'AUTONOMOUS 06:00 MORNING EXECUTIVE BRIEFING',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: TmgColors.primaryNavy,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${g.branchNodes.length} BRANCHES',
                          style: const TextStyle(
                            color: TmgColors.onBrand,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _briefPill(
                          'TOP RISK',
                          rootCause.findings.isEmpty
                              ? 'None Detected'
                              : rootCause.findings.first.title,
                          rootCause.findings.isEmpty
                              ? TmgColors.statusGreen
                              : TmgColors.statusRed,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _briefPill(
                          '30D TARGET',
                          f30.projectedRevenue.format(),
                          TmgColors.primaryNavy,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    briefing.formattedMessage,
                    style: const TextStyle(fontSize: 12, height: 1.35),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF128C7E),
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () =>
                            AutonomousBriefingScheduler.dispatchWhatsAppBriefing(
                              tenant: widget.tenant,
                              briefing: briefing,
                              actorName: _selectedRole,
                              phoneDigits: widget.ownerPhone,
                            ),
                        icon: const Icon(Icons.send, size: 16),
                        label: const Text(
                          'Send WhatsApp Briefing',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: briefing.formattedMessage),
                          );
                          TmgMessenger.info(
                            context,
                            'Morning briefing copied to clipboard.',
                          );
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text(
                          'Copy Text',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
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
      if (count == 0) return TmgColors.bgLight;
      if (sev == 'HIGH') return TmgColors.statusRed.withValues(alpha: 0.85);
      if (sev == 'MEDIUM') return TmgColors.warning.withValues(alpha: 0.78);
      return TmgColors.accentGold.withValues(alpha: 0.75);
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TmgColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RISK HEAT MAP MATRIX (SEVERITY × DOMAIN)',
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
                        color: TmgColors.textSecondary,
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
                            ? TmgColors.warning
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
                          border: Border.all(color: TmgColors.border),
                        ),
                        child: Center(
                          child: Text(
                            '$cnt',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: cnt > 0
                                  ? TmgColors.onBrand
                                  : TmgColors.textSecondary,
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

  Widget _buildForecastTrajectoryChart(
    HorizonProjection f30,
    HorizonProjection f90,
    HorizonProjection f365,
    int confidencePercent,
  ) {
    final fmt = NumberFormat.compact(locale: 'en_US');
    final spreadRatio = ((100 - confidencePercent).clamp(5, 45)) / 100.0;
    final revVals = [
      f30.projectedRevenue.amount,
      f90.projectedRevenue.amount,
      f365.projectedRevenue.amount,
    ];
    final upperSpots = List.generate(
      3,
      (i) => FlSpot(i.toDouble(), revVals[i] * (1.0 + spreadRatio)),
    );
    final revSpots = List.generate(3, (i) => FlSpot(i.toDouble(), revVals[i]));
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
    final maxBand = upperSpots.last.y;
    final maxY = (maxBand > 0 ? maxBand : 1000.0) * 1.18;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TmgColors.bgLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TmgColors.border),
      ),
      child: SizedBox(
        height: 150,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: maxY,
            gridData: const FlGridData(show: true, drawVerticalLine: false),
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
                      color: TmgColors.textSecondary,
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
                    final i = val.toInt();
                    if (i < 0 || i >= labels.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        labels[i],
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
                color: TmgColors.info.withValues(alpha: 0.16),
              ),
            ],
            lineBarsData: [
              LineChartBarData(
                spots: upperSpots,
                isCurved: true,
                color: TmgColors.info.withValues(alpha: 0.45),
                barWidth: 1.5,
                dashArray: const [6, 4],
                dotData: const FlDotData(show: false),
              ),
              LineChartBarData(
                spots: revSpots,
                isCurved: true,
                color: TmgColors.primaryNavy,
                barWidth: 3,
                dotData: const FlDotData(show: true),
              ),
              LineChartBarData(
                spots: lowerSpots,
                isCurved: true,
                color: TmgColors.info.withValues(alpha: 0.45),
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
    );
  }

  Widget _horizonTile(String label, String value, String sub, Color accent) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: TmgColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _briefPill(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleKpis(
    BusinessKnowledgeGraph g,
    HorizonProjection f30,
    HorizonProjection f365,
    RootCauseReport rc,
  ) {
    final tiles = <(String, String, String)>[];
    switch (_selectedRole) {
      case 'BOARD':
      case 'INVESTOR':
        tiles.addAll([
          (
            'Annualized Run-Rate',
            f365.projectedRevenue.format(),
            '365-Day Projection',
          ),
          (
            'Net Margin',
            '${rc.currentNetMarginPercent}%',
            rc.currentNetMarginPercent >= 15
                ? 'Healthy Margin'
                : 'Monitor Margin',
          ),
          (
            '365d Projected Profit',
            f365.projectedNetProfit.format(),
            'Projected Earnings',
          ),
          ('Active Branches', '${g.branchNodes.length}', 'Operating Footprint'),
        ]);
        break;
      case 'REGIONAL_MANAGER':
      case 'BRANCH_MANAGER':
        tiles.addAll([
          ('Branch Revenue', g.totalRevenue.format(), 'Graph Revenue'),
          ('Direct COGS', g.totalCogs.format(), 'Cost of Goods'),
          ('Active SKUs', '${g.productNodes.length}', 'Catalog Items'),
          ('Staff Tracked', '${g.staffNodes.length}', 'Active Team'),
        ]);
        break;
      default:
        tiles.addAll([
          ('Graph Revenue', g.totalRevenue.format(), 'Live Ledger'),
          ('True Net Profit', g.netProfit.format(), 'Net Earnings'),
          ('30d Forecast', f30.projectedRevenue.format(), 'Projected Sales'),
          (
            'Margin Delta',
            '${rc.marginDeltaPercent >= 0 ? "+" : ""}${rc.marginDeltaPercent}%',
            rc.marginDeltaPercent >= 0 ? 'Positive Trend' : 'Compression Alert',
          ),
        ]);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final cards = tiles
            .map(
              (t) => Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: TmgColors.onBrand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: TmgColors.onBrand54),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t.$1,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.onBrandMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      t.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: TmgColors.onBrand,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t.$3,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: TmgColors.executiveGold,
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList();
        if (constraints.maxWidth >= 600) {
          return Row(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i < cards.length - 1) const SizedBox(width: 8),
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
            const SizedBox(height: 8),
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

  Widget _sliderRow(
    String label,
    double val,
    double min,
    double max,
    ValueChanged onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            Text(
              '${val >= 0 ? "+" : ""}${val.toStringAsFixed(1)}%',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: TmgColors.primaryNavy,
              ),
            ),
          ],
        ),
        Slider(
          value: val,
          min: min,
          max: max,
          divisions: ((max - min) * 2).toInt(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
