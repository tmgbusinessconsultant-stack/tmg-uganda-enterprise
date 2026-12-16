import 'dart:math' as math;

import '../../core/governance/tenant_data_context.dart';
import '../../core/ontology/insight_evidence.dart';
import '../../core/ontology/money.dart';
import '../graph/business_graph_engine.dart';

class HorizonProjection {
  final int horizonDays; // 30, 60, 90, 365
  final Money projectedRevenue;
  final Money projectedCogs;
  final Money projectedExpenses;
  final Money projectedNetProfit;
  final Money confidenceLowRevenue;
  final Money confidenceHighRevenue;
  final double projectedNetMarginPercent;

  const HorizonProjection({
    required this.horizonDays,
    required this.projectedRevenue,
    required this.projectedCogs,
    required this.projectedExpenses,
    required this.projectedNetProfit,
    required this.confidenceLowRevenue,
    required this.confidenceHighRevenue,
    required this.projectedNetMarginPercent,
  });
}

class WhatIfScenarioInput {
  final double
  priceChangePercent; // e.g., +2.5 means +2.5% retail price increase
  final double supplierCostChangePercent; // e.g., +8.0 means +8% COGS increase
  final double expenseChangePercent; // e.g., -5.0 means 5% opex reduction
  final double
  volumeElasticity; // default -0.4 (a 10% price hike reduces volume by 4%)

  const WhatIfScenarioInput({
    this.priceChangePercent = 0.0,
    this.supplierCostChangePercent = 0.0,
    this.expenseChangePercent = 0.0,
    this.volumeElasticity = -0.4,
  });
}

class EnterpriseForecastBundle {
  final String businessId;
  final String currencyCode;
  final double dailyGrowthTrendPercent;
  final List<HorizonProjection> horizons; // 30, 60, 90, 365
  final InsightEvidence evidence;

  const EnterpriseForecastBundle({
    required this.businessId,
    required this.currencyCode,
    required this.dailyGrowthTrendPercent,
    required this.horizons,
    required this.evidence,
  });

  HorizonProjection horizon(int days) => horizons.firstWhere(
    (h) => h.horizonDays == days,
    orElse: () => horizons.first,
  );
}

class ForecastEngine {
  static EnterpriseForecastBundle generateForecast({
    required TenantDataContext tenant,
    required BusinessKnowledgeGraph graph,
    WhatIfScenarioInput scenario = const WhatIfScenarioInput(),
  }) {
    tenant.assertFeatureEnabled(TmgIntelligenceFeature.forecastEngine);
    final curr = tenant.currencyCode;
    final dailyRev = <DateTime, double>{};
    final dailyCogs = <DateTime, double>{};
    final dailyExp = <DateTime, double>{};
    for (final u in graph.unifiedTransactions) {
      final dt = u.transactionDate ?? DateTime.now();
      final dayKey = DateTime(dt.year, dt.month, dt.day);
      dailyRev[dayKey] = (dailyRev[dayKey] ?? 0.0) + (u.revenue?.amount ?? 0.0);
      dailyCogs[dayKey] = (dailyCogs[dayKey] ?? 0.0) + (u.cogs?.amount ?? 0.0);
      dailyExp[dayKey] = (dailyExp[dayKey] ?? 0.0) + (u.expense?.amount ?? 0.0);
    }
    final sortedDays = dailyRev.keys.toList()..sort();
    final activeDays = math.max(1, sortedDays.length);
    final totalRev = dailyRev.values.fold(0.0, (s, v) => s + v);
    final totalCogs = dailyCogs.values.fold(0.0, (s, v) => s + v);
    final totalExp = dailyExp.values.fold(0.0, (s, v) => s + v);
    final baseDailyRev = totalRev / activeDays;
    final baseDailyCogs = totalCogs / activeDays;
    final baseDailyExp = totalExp / activeDays;
    // Linear regression slope across chronological daily revenue
    double dailySlope = 0.0;
    if (sortedDays.length >= 3) {
      final n = sortedDays.length;
      double sumX = 0.0, sumY = 0.0, sumXY = 0.0, sumX2 = 0.0;
      for (int i = 0; i < n; i++) {
        final y = dailyRev[sortedDays[i]] ?? 0.0;
        sumX += i;
        sumY += y;
        sumXY += i * y;
        sumX2 += i * i;
      }
      final denom = (n * sumX2) - (sumX * sumX);
      if (denom.abs() > 0.0001) {
        final rawSlope = ((n * sumXY) - (sumX * sumY)) / denom;
        // Dampen extreme slope to keep multi-month forecasts realistic
        dailySlope = rawSlope.clamp(
          -baseDailyRev * 0.015,
          baseDailyRev * 0.015,
        );
      }
    }
    // Apply What-If Scenario multipliers
    final priceMult = 1.0 + (scenario.priceChangePercent / 100.0);
    final volumeMult =
        (1.0 +
                (scenario.priceChangePercent / 100.0) *
                    scenario.volumeElasticity)
            .clamp(0.2, 2.0);
    final cogsUnitMult = 1.0 + (scenario.supplierCostChangePercent / 100.0);
    final expMult = 1.0 + (scenario.expenseChangePercent / 100.0);
    final volatilityBand = sortedDays.length >= 7 ? 0.12 : 0.25;
    final horizons = <HorizonProjection>[];
    for (final days in const [30, 60, 90, 365]) {
      double simRev = 0.0;
      for (int d = 1; d <= days; d++) {
        final trendDayRev = math.max(
          0.0,
          baseDailyRev + (dailySlope * d * 0.35),
        );
        simRev += trendDayRev * priceMult * volumeMult;
      }
      final simCogs = (baseDailyCogs * days) * volumeMult * cogsUnitMult;
      final simExp = (baseDailyExp * days) * expMult;
      final simNet = simRev - simCogs - simExp;
      final marginPct = simRev > 0 ? (simNet / simRev) * 100.0 : 0.0;
      horizons.add(
        HorizonProjection(
          horizonDays: days,
          projectedRevenue: Money(amount: simRev, currencyCode: curr),
          projectedCogs: Money(amount: simCogs, currencyCode: curr),
          projectedExpenses: Money(amount: simExp, currencyCode: curr),
          projectedNetProfit: Money(amount: simNet, currencyCode: curr),
          confidenceLowRevenue: Money(
            amount: simRev * (1.0 - volatilityBand),
            currencyCode: curr,
          ),
          confidenceHighRevenue: Money(
            amount: simRev * (1.0 + volatilityBand),
            currencyCode: curr,
          ),
          projectedNetMarginPercent: double.parse(marginPct.toStringAsFixed(1)),
        ),
      );
    }
    final growthPct = baseDailyRev > 0
        ? (dailySlope / baseDailyRev) * 100.0
        : 0.0;
    final marginPct = baseDailyRev > 0
        ? ((baseDailyRev - baseDailyCogs - baseDailyExp) / baseDailyRev) * 100.0
        : 0.0;
    final sampleScore = (sortedDays.length * 4).clamp(15, 35);
    final stabilityScore = marginPct >= 15 ? 32 : 22;
    final branchScore = graph.branchNodes.length > 1 ? 25 : 20;
    final confidence =
        ((sampleScore + stabilityScore + branchScore).clamp(55, 97)) / 100.0;
    return EnterpriseForecastBundle(
      businessId: tenant.businessId,
      currencyCode: curr,
      dailyGrowthTrendPercent: double.parse(growthPct.toStringAsFixed(2)),
      horizons: horizons,
      evidence: InsightEvidence(
        sourceMetrics: [
          'Historical Active Days: $activeDays',
          'Baseline Daily Revenue: ${Money(amount: baseDailyRev, currencyCode: curr).format()}',
          'Daily Trend Slope: ${growthPct >= 0 ? "+" : ""}${growthPct.toStringAsFixed(2)}%/day',
        ],
        confidence: confidence,
        explanation:
            'Damped OLS trend projection across $activeDays historical day(s) with What-If elasticity modeling.',
        causalDrivers: {
          if (scenario.priceChangePercent != 0)
            'Price Adjustment': scenario.priceChangePercent / 100.0,
          if (scenario.supplierCostChangePercent != 0)
            'Supplier Cost Shift':
                -(scenario.supplierCostChangePercent / 100.0),
          if (scenario.expenseChangePercent != 0)
            'Opex Shift': -(scenario.expenseChangePercent / 100.0),
        },
      ),
    );
  }
}
