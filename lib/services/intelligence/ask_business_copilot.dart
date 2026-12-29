import '../../core/governance/tenant_data_context.dart';
import '../../core/ontology/insight_evidence.dart';
import '../../core/ontology/money.dart';
import '../../core/tax/jurisdiction_tax_engine.dart';
import '../analytics/forecast_engine.dart';
import '../analytics/root_cause_engine.dart';
import '../graph/business_graph_engine.dart';

enum CopilotIntent {
  rootCauseDiagnostics,
  forecastAndWhatIf,
  taxAndCompliance,
  branchComparison,
  productPerformance,
  executiveSummary,
}

class CopilotCitation {
  final String sourceEngine;
  final String metricLabel;
  final String formattedValue;

  const CopilotCitation({
    required this.sourceEngine,
    required this.metricLabel,
    required this.formattedValue,
  });
}

class CopilotAnswer {
  final String businessId;
  final String question;
  final CopilotIntent intent;
  final String headline;
  final String answerBody;
  final List<CopilotCitation> citations;
  final List<String> followUpPrompts;
  final InsightEvidence evidence;

  const CopilotAnswer({
    required this.businessId,
    required this.question,
    required this.intent,
    required this.headline,
    required this.answerBody,
    required this.citations,
    required this.followUpPrompts,
    required this.evidence,
  });
}

class AskBusinessCopilot {
  static CopilotAnswer ask({
    required TenantDataContext tenant,
    required BusinessKnowledgeGraph graph,
    required String question,
  }) {
    tenant.assertValidBoundary();
    tenant.assertFeatureEnabled(TmgIntelligenceFeature.aiAnalyst2);

    final trimmed = question.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Copilot question cannot be empty.');
    }

    final q = trimmed.toLowerCase();
    final curr = tenant.currencyCode;
    final txCount = graph.unifiedTransactions.length;
    final srcCount = 1 + graph.externalDatasetsLinked;
    final conf = txCount >= 20 ? 0.94 : (txCount >= 5 ? 0.84 : 0.72);
    final netMarginPct = graph.totalRevenue.amount > 0
        ? (graph.netProfit.amount / graph.totalRevenue.amount) * 100.0
        : 0.0;

    final baseEvidence = InsightEvidence(
      sourceMetrics: [
        'unifiedTransactions ($txCount rows)',
        'linkedSources ($srcCount)',
        'totalRevenue (${graph.totalRevenue.format()})',
        'netProfit (${graph.netProfit.format()})',
      ],
      confidence: conf,
      explanation:
          'Deterministic semantic routing across $txCount unified records from $srcCount source(s).',
      causalDrivers: {'Net Margin': netMarginPct / 100.0},
    );

    // 1. Tax & Compliance Intent
    if (_matchesAny(q, [
      'tax',
      'taxes',
      'vat',
      'withholding',
      'wht',
      'ura',
      'gta',
      'compliance',
    ])) {
      final tax = JurisdictionTaxEngine.compute(
        tenant: tenant,
        grossSales: graph.totalRevenue,
      );
      return CopilotAnswer(
        businessId: tenant.businessId,
        question: trimmed,
        intent: CopilotIntent.taxAndCompliance,
        headline:
            'Statutory Tax Exposure (${tenant.countryCode}): ${tax.outputVat.format()} Output VAT',
        answerBody:
            'On gross sales of ${graph.totalRevenue.format()} under ${tenant.countryCode} jurisdiction rules, '
            'estimated Output VAT is ${tax.outputVat.format()} and Withholding Tax provision is ${tax.withholdingProvision.format()}, '
            'leaving ${tax.netSalesAfterTax.format()} in net post-tax revenue.',
        citations: [
          CopilotCitation(
            sourceEngine: 'JurisdictionTaxEngine',
            metricLabel: 'Gross Sales',
            formattedValue: graph.totalRevenue.format(),
          ),
          CopilotCitation(
            sourceEngine: 'JurisdictionTaxEngine',
            metricLabel: 'Output VAT',
            formattedValue: tax.outputVat.format(),
          ),
          CopilotCitation(
            sourceEngine: 'JurisdictionTaxEngine',
            metricLabel: 'WHT Provision',
            formattedValue: tax.withholdingProvision.format(),
          ),
        ],
        followUpPrompts: const [
          'Why did our net margin change this month?',
          'Forecast 90-day net profit if we raise prices by 5%',
        ],
        evidence: baseEvidence,
      );
    }

    // 2. Root-Cause / Margin Leak Diagnostics Intent
    if (_matchesAny(q, [
      'why',
      'drop',
      'dropped',
      'margin',
      'leak',
      'leaks',
      'loss',
      'losses',
      'problem',
      'issue',
      'cause',
      'decline',
    ])) {
      final rc = RootCauseEngine.analyze(tenant: tenant, graph: graph);
      if (rc.findings.isEmpty) {
        return CopilotAnswer(
          businessId: tenant.businessId,
          question: trimmed,
          intent: CopilotIntent.rootCauseDiagnostics,
          headline: 'No Critical Margin Leaks Detected',
          answerBody:
              'Current net margin is ${rc.currentNetMarginPercent.toStringAsFixed(1)}% across $txCount unified transactions with zero loss-making SKUs or abnormal branch variance.',
          citations: [
            CopilotCitation(
              sourceEngine: 'RootCauseEngine',
              metricLabel: 'Current Net Margin',
              formattedValue:
                  '${rc.currentNetMarginPercent.toStringAsFixed(1)}%',
            ),
          ],
          followUpPrompts: const [
            'Compare branch revenue performance',
            'Show 30-day and 90-day revenue forecast',
          ],
          evidence: baseEvidence,
        );
      }

      final top = rc.findings.first;
      final summaryLines = rc.findings
          .take(3)
          .map(
            (f) =>
                '• [${f.severity}] ${f.title} (${f.financialImpact.format()}): ${f.recommendedAction}',
          )
          .join('\n');

      return CopilotAnswer(
        businessId: tenant.businessId,
        question: trimmed,
        intent: CopilotIntent.rootCauseDiagnostics,
        headline:
            'Primary Driver: ${top.title} (${top.financialImpact.format()})',
        answerBody:
            'Current net margin stands at ${rc.currentNetMarginPercent.toStringAsFixed(1)}%. Top verified drivers:\n$summaryLines',
        citations: rc.findings
            .take(3)
            .map(
              (f) => CopilotCitation(
                sourceEngine: 'RootCauseEngine (${f.findingId})',
                metricLabel: f.title,
                formattedValue: f.financialImpact.format(),
              ),
            )
            .toList(),
        followUpPrompts: const [
          'What happens to profit if we raise prices by 5%?',
          'Which branch has the strongest margin?',
        ],
        evidence: top.evidence,
      );
    }

    // 3. Forecast & What-If Scenario Intent
    if (_matchesAny(q, [
      'forecast',
      'predict',
      'projection',
      'what if',
      'simulate',
      'raise price',
      'raise prices',
      'increase price',
      'increase prices',
      'cut cost',
      'cut costs',
      'cut expense',
      'cut expenses',
      'reduce expense',
      'reduce expenses',
    ])) {
      final parsedPct = _extractSignedPercent(q);
      final isPriceScenario = _matchesAny(q, [
        'price',
        'prices',
        'pricing',
        'hike',
      ]);
      final isCostScenario = _matchesAny(q, [
        'cost',
        'costs',
        'cogs',
        'supplier',
        'expense',
        'expenses',
        'opex',
      ]);

      final scenario = WhatIfScenarioInput(
        priceChangePercent: isPriceScenario ? parsedPct : 0.0,
        expenseChangePercent: (!isPriceScenario && isCostScenario)
            ? parsedPct
            : 0.0,
      );

      final bundle = ForecastEngine.generateForecast(
        tenant: tenant,
        graph: graph,
        scenario: scenario,
      );
      final h30 = bundle.horizon(30);
      final h90 = bundle.horizon(90);

      final scenarioTag =
          (scenario.priceChangePercent != 0 ||
              scenario.expenseChangePercent != 0)
          ? ' (Scenario: ${scenario.priceChangePercent >= 0 ? '+' : ''}${scenario.priceChangePercent.toStringAsFixed(1)}% price, '
                '${scenario.expenseChangePercent >= 0 ? '+' : ''}${scenario.expenseChangePercent.toStringAsFixed(1)}% opex)'
          : '';

      return CopilotAnswer(
        businessId: tenant.businessId,
        question: trimmed,
        intent: CopilotIntent.forecastAndWhatIf,
        headline:
            '30-Day Projected Revenue: ${h30.projectedRevenue.format()}$scenarioTag',
        answerBody:
            'Over the next 30 days, projected revenue is ${h30.projectedRevenue.format()} '
            '(range ${h30.confidenceLowRevenue.format()} – ${h30.confidenceHighRevenue.format()}) with projected net profit of ${h30.projectedNetProfit.format()}. '
            'At 90 days, projected revenue reaches ${h90.projectedRevenue.format()} (${h90.projectedNetMarginPercent.toStringAsFixed(1)}% net margin).',
        citations: [
          CopilotCitation(
            sourceEngine: 'ForecastEngine',
            metricLabel: '30-Day Revenue',
            formattedValue: h30.projectedRevenue.format(),
          ),
          CopilotCitation(
            sourceEngine: 'ForecastEngine',
            metricLabel: '30-Day Net Profit',
            formattedValue: h30.projectedNetProfit.format(),
          ),
          CopilotCitation(
            sourceEngine: 'ForecastEngine',
            metricLabel: '90-Day Revenue',
            formattedValue: h90.projectedRevenue.format(),
          ),
        ],
        followUpPrompts: const [
          'What if we raise prices by 5%?',
          'Check statutory VAT and withholding tax exposure',
        ],
        evidence: bundle.evidence,
      );
    }

    // 4. Branch Comparison Intent
    if (_matchesAny(q, [
      'branch',
      'branches',
      'outlet',
      'outlets',
      'store',
      'stores',
      'location',
      'locations',
    ])) {
      final byBranch = <String, double>{};
      for (final tx in graph.unifiedTransactions) {
        final rawBranch = (tx.branch ?? '').trim();
        final b = rawBranch.isEmpty ? 'Main Branch' : rawBranch;
        byBranch[b] = (byBranch[b] ?? 0.0) + (tx.revenue?.amount ?? 0.0);
      }
      final ranked = byBranch.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topBranch = ranked.isNotEmpty
          ? ranked.first
          : const MapEntry('Main Branch', 0.0);
      final breakdown = ranked
          .map(
            (e) =>
                '• ${e.key}: ${Money(amount: e.value, currencyCode: curr).format()}',
          )
          .join('\n');

      return CopilotAnswer(
        businessId: tenant.businessId,
        question: trimmed,
        intent: CopilotIntent.branchComparison,
        headline:
            'Top Performing Branch: ${topBranch.key} (${Money(amount: topBranch.value, currencyCode: curr).format()})',
        answerBody: ranked.isEmpty
            ? 'No branch transactions recorded yet.'
            : 'Branch revenue ranking across ${ranked.length} active locations:\n$breakdown',
        citations: ranked
            .take(3)
            .map(
              (e) => CopilotCitation(
                sourceEngine: 'BusinessKnowledgeGraph',
                metricLabel: e.key,
                formattedValue: Money(
                  amount: e.value,
                  currencyCode: curr,
                ).format(),
              ),
            )
            .toList(),
        followUpPrompts: const [
          'Why did margin drop at underperforming branches?',
          'Show 30-day revenue forecast',
        ],
        evidence: baseEvidence,
      );
    }

    // 5. Product / SKU Performance Intent
    if (_matchesAny(q, [
      'product',
      'products',
      'sku',
      'skus',
      'item',
      'items',
      'best seller',
      'top seller',
    ])) {
      final byProduct = <String, double>{};
      for (final tx in graph.unifiedTransactions) {
        final rawProd = (tx.product ?? '').trim();
        if (rawProd.isEmpty) continue;
        byProduct[rawProd] =
            (byProduct[rawProd] ?? 0.0) + (tx.revenue?.amount ?? 0.0);
      }
      final ranked = byProduct.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topProd = ranked.isNotEmpty
          ? ranked.first
          : const MapEntry('General Item', 0.0);
      final breakdown = ranked
          .take(5)
          .map(
            (e) =>
                '• ${e.key}: ${Money(amount: e.value, currencyCode: curr).format()}',
          )
          .join('\n');

      return CopilotAnswer(
        businessId: tenant.businessId,
        question: trimmed,
        intent: CopilotIntent.productPerformance,
        headline:
            'Top Revenue Product: ${topProd.key} (${Money(amount: topProd.value, currencyCode: curr).format()})',
        answerBody: ranked.isEmpty
            ? 'No product-level transactions recorded yet.'
            : 'Top products ranked by revenue:\n$breakdown',
        citations: ranked
            .take(3)
            .map(
              (e) => CopilotCitation(
                sourceEngine: 'BusinessKnowledgeGraph',
                metricLabel: e.key,
                formattedValue: Money(
                  amount: e.value,
                  currencyCode: curr,
                ).format(),
              ),
            )
            .toList(),
        followUpPrompts: const [
          'Are any SKUs selling below cost?',
          'Compare branch revenue performance',
        ],
        evidence: baseEvidence,
      );
    }

    // 6. Default Executive Summary Intent
    return CopilotAnswer(
      businessId: tenant.businessId,
      question: trimmed,
      intent: CopilotIntent.executiveSummary,
      headline:
          'Executive Snapshot: ${graph.totalRevenue.format()} Revenue | ${graph.netProfit.format()} Net Profit',
      answerBody:
          'Across $txCount unified transactions from $srcCount data source(s), total revenue is ${graph.totalRevenue.format()}, '
          'COGS is ${graph.totalCogs.format()}, and net profit is ${graph.netProfit.format()} '
          '(${netMarginPct.toStringAsFixed(1)}% net margin).',
      citations: [
        CopilotCitation(
          sourceEngine: 'BusinessKnowledgeGraph',
          metricLabel: 'Total Revenue',
          formattedValue: graph.totalRevenue.format(),
        ),
        CopilotCitation(
          sourceEngine: 'BusinessKnowledgeGraph',
          metricLabel: 'Total COGS',
          formattedValue: graph.totalCogs.format(),
        ),
        CopilotCitation(
          sourceEngine: 'BusinessKnowledgeGraph',
          metricLabel: 'Net Profit',
          formattedValue: graph.netProfit.format(),
        ),
      ],
      followUpPrompts: const [
        'Why did margin drop?',
        'Compare branch performance',
        'Forecast 30-day revenue if we raise prices by 5%',
      ],
      evidence: baseEvidence,
    );
  }

  static bool _matchesAny(String text, List keywords) {
    for (final k in keywords) {
      final pattern = RegExp('\\b${RegExp.escape(k)}\\b');
      if (pattern.hasMatch(text)) return true;
    }
    return false;
  }

  static double _extractSignedPercent(String text) {
    final match = RegExp(r'([+-]?\d+(?:\.\d+)?)\s*%').firstMatch(text);
    if (match == null) return 0.0;
    final raw = double.tryParse(match.group(1)!) ?? 0.0;
    if (_matchesAny(text, ['cut', 'reduce', 'lower', 'drop', 'decrease']) &&
        raw > 0) {
      return -raw;
    }
    return raw;
  }
}
