// F1 family: docs/families/F1.md
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_service.dart';
import '../../services/analytics/enterprise_forecasting_engine.dart';
import '../../services/offline/tmg_store.dart';

class EnterpriseForecastingScreen extends StatefulWidget {
  final TmgStore store;
  const EnterpriseForecastingScreen({super.key, required this.store});
  @override
  State<EnterpriseForecastingScreen> createState() =>
      _EnterpriseForecastingScreenState();
}

class _EnterpriseForecastingScreenState
    extends State<EnterpriseForecastingScreen> {
  ForecastScenario _scenario = ForecastScenario.baseCase;

  Widget _buildMultiHorizonChart(List<dynamic> horizons, String currencyCode) {
    if (horizons.isEmpty) return const SizedBox.shrink();
    final fmt = NumberFormat.compact(locale: 'en_US');
    final revSpots = List.generate(
      horizons.length,
      (i) => FlSpot(
        i.toDouble(),
        horizons[i].projectedRevenue.clamp(0.0, double.infinity),
      ),
    );
    final expSpots = List.generate(
      horizons.length,
      (i) => FlSpot(
        i.toDouble(),
        horizons[i].projectedExpenses.clamp(0.0, double.infinity),
      ),
    );
    final cashSpots = List.generate(
      horizons.length,
      (i) => FlSpot(
        i.toDouble(),
        horizons[i].projectedEndingCash.clamp(0.0, double.infinity),
      ),
    );

    final allVals = [
      ...revSpots.map((s) => s.y),
      ...expSpots.map((s) => s.y),
      ...cashSpots.map((s) => s.y),
    ];
    final peak = allVals.isEmpty
        ? 1000.0
        : allVals.reduce((a, b) => a > b ? a : b);
    final maxY = (peak > 0 ? peak : 1000.0) * 1.22;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TmgColors.infoSurface),
        boxShadow: [
          BoxShadow(
            color: TmgColors.textPrimary.withValues(alpha: 0.03),
            blurRadius: 6,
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
              const Text(
                '30 / 60 / 90-DAY CASH & REVENUE TRAJECTORY',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  color: TmgColors.primaryNavy,
                ),
              ),
              Text(
                currencyCode,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            children: [
              _legendDot(TmgColors.primaryNavy, 'Projected Revenue'),
              _legendDot(TmgColors.statusRed, 'Projected Expenses'),
              _legendDot(TmgColors.statusGreen, 'Ending Cash'),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 175,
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
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (_, _) => const SizedBox.shrink(),
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, _) => Text(
                        fmt.format(v),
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
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= horizons.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${horizons[i].days} Days',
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
                lineBarsData: [
                  LineChartBarData(
                    spots: revSpots,
                    isCurved: true,
                    color: TmgColors.primaryNavy,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: TmgColors.primaryNavy.withValues(alpha: 0.12),
                    ),
                  ),
                  LineChartBarData(
                    spots: expSpots,
                    isCurved: true,
                    color: TmgColors.statusRed,
                    barWidth: 2.2,
                    dashArray: const [6, 4],
                    dotData: const FlDotData(show: true),
                  ),
                  LineChartBarData(
                    spots: cashSpots,
                    isCurved: true,
                    color: TmgColors.statusGreen,
                    barWidth: 2.6,
                    dotData: const FlDotData(show: true),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final report = EnterpriseForecastingEngine.buildForecast(
      store: widget.store,
      scenario: _scenario,
    );
    final curr = report.currencyCode;
    final runwayDays = report.estimatedCashRunwayDays;
    final runwayColor = runwayDays >= 60
        ? TmgColors.statusGreen
        : runwayDays >= 30
        ? TmgColors.accentGold
        : TmgColors.statusRed;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Enterprise Forecasting (30/60/90d)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Export Forecast PDF',
            onPressed: () =>
                EnterpriseForecastingEngine.exportForecastPdf(report),
            icon: const Icon(Icons.picture_as_pdf),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text(
            'SCENARIO MODELING',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: ForecastScenario.values
                .map(
                  (s) => ChoiceChip(
                    selectedColor: TmgColors.primaryNavy,
                    label: Text(
                      s.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _scenario == s
                            ? TmgColors.onBrand
                            : TmgColors.primaryNavy,
                      ),
                    ),
                    selected: _scenario == s,
                    onSelected: (_) => setState(() => _scenario = s),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          Card(
            color: TmgColors.primaryNavy,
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
                      Flexible(
                        child: Text(
                          '${report.scenario.label.toUpperCase()} PROJECTION',
                          style: const TextStyle(
                            color: TmgColors.executiveGold,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF061A2E),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: runwayColor, width: 1.4),
                        ),
                        child: Text(
                          'Cash Runway: $runwayDays Days',
                          style: TextStyle(
                            color: runwayColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.scenario.subtitle,
                    style: const TextStyle(
                      color: TmgColors.onBrandMuted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (runwayDays / 120.0).clamp(0.05, 1.0),
                      minHeight: 6,
                      backgroundColor: TmgColors.onBrand54,
                      color: runwayColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildMultiHorizonChart(report.horizons, curr),
          const SizedBox(height: 12),
          const Text(
            '30 / 60 / 90-DAY FINANCIAL & DEMAND HORIZONS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ...report.horizons.map((h) {
            final cashPositive = h.projectedNetCashflow >= 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: TmgColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${h.days}-DAY FORECAST HORIZON',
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
                            color:
                                (cashPositive
                                        ? TmgColors.statusGreen
                                        : TmgColors.statusRed)
                                    .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            cashPositive ? 'CASH POSITIVE' : 'CASH DEFICIT',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: cashPositive
                                  ? TmgColors.statusGreen
                                  : TmgColors.statusRed,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 12),
                    Text(
                      'Projected Revenue: ${CurrencyService.format(h.projectedRevenue, curr)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      'Projected Expenses: ${CurrencyService.format(h.projectedExpenses, curr)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      'Net Cashflow: ${CurrencyService.format(h.projectedNetCashflow, curr)} \u2022 Ending Cash: ${CurrencyService.format(h.projectedEndingCash, curr)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: cashPositive
                            ? TmgColors.statusGreen
                            : TmgColors.negative,
                      ),
                    ),
                    Text(
                      'Est. Procurement Demand: ${CurrencyService.format(h.projectedProcurementDemand, curr)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: TmgColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 10),
          const Text(
            'PREDICTIVE EXECUTIVE EARLY-WARNING ALERTS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ...report.warnings.map(
            (w) => Card(
              child: ListTile(
                dense: true,
                leading: Icon(
                  w.severity == 'CRITICAL'
                      ? Icons.error
                      : w.severity == 'WARNING'
                      ? Icons.warning_amber
                      : Icons.check_circle,
                  color: w.severity == 'CRITICAL'
                      ? TmgColors.negative
                      : w.severity == 'WARNING'
                      ? TmgColors.warning
                      : TmgColors.statusGreen,
                ),
                title: Text(
                  w.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(w.detail, style: const TextStyle(fontSize: 11)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'INVENTORY STOCKOUT RUNWAY (${report.inventoryRunway.length} SKUs)',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ...report.inventoryRunway.map((r) {
            final daysLeft = r.estimatedDaysRemaining;
            final skuColor = daysLeft <= 7
                ? TmgColors.statusRed
                : daysLeft <= 14
                ? TmgColors.warning
                : TmgColors.statusGreen;
            return Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.itemName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Chip(
                          backgroundColor: skuColor.withValues(alpha: 0.12),
                          label: Text(
                            '${daysLeft}d left',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: skuColor,
                            ),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    Text(
                      'Stock: ${r.currentStock} \u2022 Reorder Level: ${r.reorderLevel}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: TmgColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: (daysLeft / 30.0).clamp(0.04, 1.0),
                      minHeight: 5,
                      backgroundColor: TmgColors.border,
                      color: skuColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
