import 'dart:math' as math;

import '../../core/governance/tenant_data_context.dart';
import '../../core/ontology/insight_evidence.dart';
import '../../core/ontology/money.dart';
import '../graph/business_graph_engine.dart';
import '../intelligence/unified_dataset.dart';

class RootCauseFinding {
  final String findingId;
  final String title;
  final String severity; // 'CRITICAL', 'HIGH', 'MEDIUM', 'OPPORTUNITY'
  final Money financialImpact;
  final String recommendedAction;
  final InsightEvidence evidence;

  const RootCauseFinding({
    required this.findingId,
    required this.title,
    required this.severity,
    required this.financialImpact,
    required this.recommendedAction,
    required this.evidence,
  });
}

class RootCauseReport {
  final String businessId;
  final String currencyCode;
  final double currentNetMarginPercent;
  final double previousNetMarginPercent;
  final double marginDeltaPercent;
  final List<RootCauseFinding> findings;

  const RootCauseReport({
    required this.businessId,
    required this.currencyCode,
    required this.currentNetMarginPercent,
    required this.previousNetMarginPercent,
    required this.marginDeltaPercent,
    required this.findings,
  });
}

class RootCauseEngine {
  static RootCauseReport analyze({
    required TenantDataContext tenant,
    required BusinessKnowledgeGraph graph,
    int windowDays = 30,
  }) {
    tenant.assertFeatureEnabled(TmgIntelligenceFeature.aiAnalyst2);

    final curr = tenant.currencyCode;
    final now = DateTime.now();
    final currentStart = now.subtract(Duration(days: windowDays));
    final previousStart = now.subtract(Duration(days: windowDays * 2));

    final currentTxns = <UnifiedRecord>[];
    final previousTxns = <UnifiedRecord>[];

    for (final u in graph.unifiedTransactions) {
      final dt = u.transactionDate;
      if (dt == null) {
        currentTxns.add(u);
        continue;
      }
      if (!dt.isBefore(currentStart)) {
        currentTxns.add(u);
      } else if (!dt.isBefore(previousStart)) {
        previousTxns.add(u);
      }
    }

    final curStats = _PeriodMetrics.fromRecords(currentTxns, curr);
    final prevStats = _PeriodMetrics.fromRecords(previousTxns, curr);
    final marginDelta = curStats.netMarginPct - prevStats.netMarginPct;

    final findings = <RootCauseFinding>[];

    // 1. Margin Variance Decomposition (COGS vs Opex vs Discounting)
    if (curStats.revenue > 0 &&
        prevStats.revenue > 0 &&
        marginDelta.abs() >= 1.5) {
      final cogsShift = (curStats.cogsRatio - prevStats.cogsRatio) / 100.0;
      final opexShift = (curStats.opexRatio - prevStats.opexRatio) / 100.0;
      final discShift =
          (curStats.discountRatio - prevStats.discountRatio) / 100.0;
      final impactAmt = curStats.revenue * (marginDelta.abs() / 100.0);

      final isDrop = marginDelta < 0;
      final primaryDriver =
          cogsShift.abs() >= opexShift.abs() &&
              cogsShift.abs() >= discShift.abs()
          ? 'Supplier / Unit COGS'
          : (opexShift.abs() >= discShift.abs()
                ? 'Operating Expenses'
                : 'POS Discounting');

      findings.add(
        RootCauseFinding(
          findingId: 'RC-MARGIN-${now.millisecondsSinceEpoch}',
          title: isDrop
              ? 'Net Margin Compressed by ${marginDelta.abs().toStringAsFixed(1)}% (Primary Driver: $primaryDriver)'
              : 'Net Margin Expanded by +${marginDelta.toStringAsFixed(1)}%',
          severity: isDrop && marginDelta.abs() >= 5.0 ? 'HIGH' : 'MEDIUM',
          financialImpact: Money(amount: impactAmt, currencyCode: curr),
          recommendedAction: isDrop
              ? (primaryDriver == 'Supplier / Unit COGS'
                    ? 'Renegotiate top supplier unit costs or adjust retail pricing by ${(cogsShift.abs() * 100 + 1.5).toStringAsFixed(1)}% to restore target margin.'
                    : primaryDriver == 'POS Discounting'
                    ? 'Enforce Supervisor PIN approval for checkout discounts above 10%.'
                    : 'Audit recurring branch overhead and shift expenses against revenue run-rate.')
              : 'Lock in current supplier pricing contracts and scale top-performing categories.',
          evidence: InsightEvidence(
            sourceMetrics: [
              'Current Net Margin: ${curStats.netMarginPct.toStringAsFixed(1)}%',
              'Prior Net Margin: ${prevStats.netMarginPct.toStringAsFixed(1)}%',
              'COGS Ratio: ${curStats.cogsRatio.toStringAsFixed(1)}% vs ${prevStats.cogsRatio.toStringAsFixed(1)}%',
              'Opex Ratio: ${curStats.opexRatio.toStringAsFixed(1)}% vs ${prevStats.opexRatio.toStringAsFixed(1)}%',
            ],
            confidence: previousTxns.length >= 10 ? 0.91 : 0.74,
            explanation:
                'Decomposed $windowDays-day period-over-period margin change across ${currentTxns.length} current and ${previousTxns.length} prior transactions.',
            causalDrivers: {
              'Supplier/COGS Shift': -cogsShift,
              'Operating Expense Shift': -opexShift,
              'Discount Rate Shift': -discShift,
            },
          ),
        ),
      );
    }

    // 2. Branch-Level Margin Leak Detector
    final branches = graph.branchNodes.values
        .where((b) => b.revenue.amount > 0)
        .toList();
    if (branches.length > 1) {
      final avgBranchMargin =
          branches.fold<double>(0.0, (s, b) => s + b.netMarginPercent) /
          branches.length;
      for (final b in branches) {
        if (avgBranchMargin - b.netMarginPercent >= 6.0) {
          final gapPct = avgBranchMargin - b.netMarginPercent;
          final leakAmount = b.revenue.amount * (gapPct / 100.0);
          findings.add(
            RootCauseFinding(
              findingId: 'RC-BRANCH-${b.label}',
              title:
                  'Branch Margin Leak: ${b.label} (${b.netMarginPercent.toStringAsFixed(1)}% vs ${avgBranchMargin.toStringAsFixed(1)}% fleet avg)',
              severity: gapPct >= 12.0 ? 'CRITICAL' : 'HIGH',
              financialImpact: Money(amount: leakAmount, currencyCode: curr),
              recommendedAction:
                  'Compare ${b.label} supplier invoices, shrinkage, and cashier discounts against your top-margin branch.',
              evidence: InsightEvidence(
                sourceMetrics: [
                  '${b.label} Revenue: ${b.revenue.format()}',
                  '${b.label} Net Profit: ${b.netProfit.format()}',
                  'Fleet Avg Margin: ${avgBranchMargin.toStringAsFixed(1)}%',
                ],
                confidence: 0.88,
                explanation:
                    '${b.label} underperforms fleet average net margin by ${gapPct.toStringAsFixed(1)} percentage points across ${b.transactionCount} transactions.',
                causalDrivers: {'Branch Margin Gap': -(gapPct / 100.0)},
              ),
            ),
          );
        }
      }
    }

    // 3. Negative-Margin SKU Detector
    final losingProducts =
        graph.productNodes.values
            .where((p) => p.revenue.amount > 0 && p.grossProfit.amount < 0)
            .toList()
          ..sort(
            (a, b) => a.grossProfit.amount.compareTo(b.grossProfit.amount),
          );

    if (losingProducts.isNotEmpty) {
      final totalLoss = losingProducts.fold<double>(
        0.0,
        (s, p) => s + p.grossProfit.amount.abs(),
      );
      findings.add(
        RootCauseFinding(
          findingId: 'RC-SKU-LOSS',
          title:
              '${losingProducts.length} Product(s) Selling Below Direct Cost',
          severity: 'CRITICAL',
          financialImpact: Money(amount: totalLoss, currencyCode: curr),
          recommendedAction:
              'Update selling price immediately on ${losingProducts.take(3).map((p) => p.label).join(", ")}.',
          evidence: InsightEvidence(
            sourceMetrics: losingProducts
                .take(4)
                .map(
                  (p) =>
                      '${p.label}: Rev ${p.revenue.format()} vs COGS ${p.cogs.format()}',
                )
                .toList(),
            confidence: 0.96,
            explanation:
                'Direct COGS exceeds recognized sales revenue on ${losingProducts.length} SKU(s) in the Business Knowledge Graph.',
            causalDrivers: {
              'Below-Cost SKU Loss':
                  -(totalLoss / math.max(1.0, curStats.revenue)),
            },
          ),
        ),
      );
    }

    return RootCauseReport(
      businessId: tenant.businessId,
      currencyCode: curr,
      currentNetMarginPercent: double.parse(
        curStats.netMarginPct.toStringAsFixed(1),
      ),
      previousNetMarginPercent: double.parse(
        prevStats.netMarginPct.toStringAsFixed(1),
      ),
      marginDeltaPercent: double.parse(marginDelta.toStringAsFixed(1)),
      findings: findings,
    );
  }
}

class _PeriodMetrics {
  final double revenue;
  final double cogs;
  final double opex;
  final double discounts;

  const _PeriodMetrics({
    required this.revenue,
    required this.cogs,
    required this.opex,
    required this.discounts,
  });

  double get netProfit => revenue - cogs - opex;
  double get netMarginPct => revenue > 0 ? (netProfit / revenue) * 100.0 : 0.0;
  double get cogsRatio => revenue > 0 ? (cogs / revenue) * 100.0 : 0.0;
  double get opexRatio => revenue > 0 ? (opex / revenue) * 100.0 : 0.0;
  double get discountRatio => (revenue + discounts) > 0
      ? (discounts / (revenue + discounts)) * 100.0
      : 0.0;

  factory _PeriodMetrics.fromRecords(List<UnifiedRecord> records, String curr) {
    double rev = 0.0;
    double cogs = 0.0;
    double opex = 0.0;
    double disc = 0.0;
    for (final r in records) {
      rev += r.revenue?.amount ?? 0.0;
      cogs += r.cogs?.amount ?? 0.0;
      opex += r.expense?.amount ?? 0.0;
      disc += r.discount?.amount ?? 0.0;
    }
    return _PeriodMetrics(
      revenue: rev,
      cogs: cogs,
      opex: opex,
      discounts: disc,
    );
  }
}
