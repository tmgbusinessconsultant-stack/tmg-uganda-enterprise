import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/governance/tenant_data_context.dart';
import '../../core/ontology/money.dart';
import '../../core/tax/jurisdiction_tax_engine.dart';
import '../analytics/forecast_engine.dart';
import '../analytics/root_cause_engine.dart';
import '../graph/business_graph_engine.dart';
import '../security/audit_log_service.dart';

class AutonomousExecutiveBriefing {
  final String briefingId;
  final String businessId;
  final String businessName;
  final DateTime generatedAtLocal;
  final Money totalRevenue;
  final Money netProfit;
  final Money estimatedTaxLiability;
  final Money projected30DayRevenue;
  final String primaryIssueTitle;
  final String primaryCauseSummary;
  final String recommendedAction;
  final Money expectedMonthlyGain;
  final int confidencePercent;
  final String formattedMessage;

  const AutonomousExecutiveBriefing({
    required this.briefingId,
    required this.businessId,
    required this.businessName,
    required this.generatedAtLocal,
    required this.totalRevenue,
    required this.netProfit,
    required this.estimatedTaxLiability,
    required this.projected30DayRevenue,
    required this.primaryIssueTitle,
    required this.primaryCauseSummary,
    required this.recommendedAction,
    required this.expectedMonthlyGain,
    required this.confidencePercent,
    required this.formattedMessage,
  });
}

class AutonomousBriefingScheduler {
  static AutonomousExecutiveBriefing generateMorningBriefing({
    required TenantDataContext tenant,
    required String businessName,
    required BusinessKnowledgeGraph graph,
  }) {
    tenant.assertFeatureEnabled(TmgIntelligenceFeature.autonomousBriefings);

    final curr = tenant.currencyCode;
    final now = DateTime.now();
    final rev = graph.totalRevenue;
    final profit = graph.netProfit;

    final taxRes = JurisdictionTaxEngine.compute(
      tenant: tenant,
      grossSales: rev,
    );
    final rootCause = RootCauseEngine.analyze(
      tenant: tenant,
      graph: graph,
      windowDays: 30,
    );
    final forecast = ForecastEngine.generateForecast(
      tenant: tenant,
      graph: graph,
    );
    final simGainForecast = ForecastEngine.generateForecast(
      tenant: tenant,
      graph: graph,
      scenario: const WhatIfScenarioInput(
        priceChangePercent: 2.5,
        expenseChangePercent: -2.0,
      ),
    );

    final f30 = forecast.horizon(30);
    final sim30 = simGainForecast.horizon(30);
    final monthlyGainAmt =
        (sim30.projectedNetProfit.amount - f30.projectedNetProfit.amount).clamp(
          0.0,
          double.infinity,
        );
    final expectedGain = Money(amount: monthlyGainAmt, currencyCode: curr);

    final topFinding = rootCause.findings.isNotEmpty
        ? rootCause.findings.first
        : null;
    final issueTitle =
        topFinding?.title ?? 'All Branches Operating Within Target Margin Band';
    final causeSummary =
        topFinding?.evidence.explanation ??
        'Revenue and direct COGS ratios remain balanced across ${graph.branchNodes.length} branch(es).';
    final actionText =
        topFinding?.recommendedAction ??
        'Apply a +2.5% selective price optimization on high-velocity SKUs and trim recurring overhead by 2%.';
    final confPct =
        topFinding?.evidence.confidencePercent ??
        forecast.evidence.confidencePercent;

    final dateLabel = DateFormat('EEE, dd MMM yyyy • 06:00').format(now);
    final msg =
        '''
*TMG BUSINESS INTELLIGENCE OS — MORNING BRIEFING*
*$businessName* ($dateLabel)

*Recognized Revenue:* ${rev.format()}
*True Net Profit:* ${profit.format()}
*Est. ${taxRes.profile.vatLabel}:* ${taxRes.outputVat.format()}
*30-Day Forecast:* ${f30.projectedRevenue.format()}

*Priority Issue:* $issueTitle
*Root Cause (Confidence $confPct%):* $causeSummary
*Recommended Action:* $actionText
*Expected Monthly Gain:* +${expectedGain.format()}

_Autonomous Enterprise Engine • TMG Intelligence Platform v1.0_
'''
            .trim();

    return AutonomousExecutiveBriefing(
      briefingId: 'BRIEF-${now.millisecondsSinceEpoch}',
      businessId: tenant.businessId,
      businessName: businessName,
      generatedAtLocal: now,
      totalRevenue: rev,
      netProfit: profit,
      estimatedTaxLiability: taxRes.outputVat,
      projected30DayRevenue: f30.projectedRevenue,
      primaryIssueTitle: issueTitle,
      primaryCauseSummary: causeSummary,
      recommendedAction: actionText,
      expectedMonthlyGain: expectedGain,
      confidencePercent: confPct,
      formattedMessage: msg,
    );
  }

  static Future<void> dispatchWhatsAppBriefing({
    required TenantDataContext tenant,
    required AutonomousExecutiveBriefing briefing,
    required String actorName,
    String? phoneDigits,
  }) async {
    final cleanPhone = (phoneDigits ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    final waUri = Uri.https(
      'wa.me',
      cleanPhone.isEmpty ? '/' : '/$cleanPhone',
      {'text': briefing.formattedMessage},
    );

    await AuditLogService.record(
      businessId: tenant.businessId,
      actorName: actorName,
      actorRole: tenant.actorRole,
      action: 'AUTONOMOUS_BRIEFING_DISPATCHED',
      details:
          'Dispatched ${briefing.briefingId} (${briefing.primaryIssueTitle})',
    );

    if (await canLaunchUrl(waUri)) {
      final ok = await launchUrl(waUri, mode: LaunchMode.externalApplication);
      if (ok) return;
    }
    await SharePlus.instance.share(
      ShareParams(
        text: briefing.formattedMessage,
        subject: 'TMG Morning Executive Briefing — ${briefing.businessName}',
      ),
    );
  }
}
