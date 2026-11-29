import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/utils/currency_service.dart';
import '../assets/asset_maintenance_engine.dart';
import '../customers/crm_pipeline_engine.dart';
import '../governance/approval_workflow_engine.dart';
import '../governance/executive_governance_engine.dart';
import '../offline/tmg_store.dart';
import '../procurement/procurement_engine.dart';
import '../security/audit_compliance_engine.dart';
import '../security/audit_log_service.dart';
import 'multi_branch_command_engine.dart';

enum InsightSeverity { critical, warning, opportunity }

class ExecutiveInsight {
  final String category;
  final InsightSeverity severity;
  final String title;
  final String finding;
  final String recommendedAction;
  final String estimatedImpact;

  const ExecutiveInsight({
    required this.category,
    required this.severity,
    required this.title,
    required this.finding,
    required this.recommendedAction,
    required this.estimatedImpact,
  });
}

class ExecutiveBriefingReport {
  final String businessId;
  final String businessName;
  final DateTime generatedAt;
  final int healthScore;
  final String healthLabel;
  final String executiveSummary;
  final List<ExecutiveInsight> insights;
  final List<String> requiredDecisions;
  final String managementCommentary;

  const ExecutiveBriefingReport({
    required this.businessId,
    required this.businessName,
    required this.generatedAt,
    required this.healthScore,
    required this.healthLabel,
    required this.executiveSummary,
    required this.insights,
    required this.requiredDecisions,
    required this.managementCommentary,
  });

  String toBoardNarrative() {
    final fmt = DateFormat('dd MMM yyyy HH:mm');
    final buf = StringBuffer();
    buf.writeln('TMG ENTERPRISE — EXECUTIVE BOARD BRIEFING');
    buf.writeln('Business: $businessName | Generated: ${fmt.format(generatedAt)}');
    buf.writeln('AI Health Score: $healthScore/100 ($healthLabel)');
    buf.writeln();
    buf.writeln('1. EXECUTIVE SUMMARY');
    buf.writeln(executiveSummary);
    buf.writeln();
    buf.writeln('2. MANAGEMENT COMMENTARY');
    buf.writeln(managementCommentary);
    buf.writeln();
    buf.writeln('3. OPERATIONAL RISKS & ANOMALIES');
    for (final i in insights) {
      buf.writeln('- [${i.severity.name.toUpperCase()}] ${i.title}: ${i.finding}');
    }
    buf.writeln();
    buf.writeln('4. REQUIRED DECISIONS');
    for (final d in requiredDecisions) {
      buf.writeln('- $d');
    }
    buf.writeln();
    buf.writeln('5. RECOMMENDED ACTIONS & ESTIMATED IMPACT');
    for (final i in insights) {
      buf.writeln('- ${i.recommendedAction} (Impact: ${i.estimatedImpact})');
    }
    return buf.toString();
  }

  String toDocxHtml() {
    final fmt = DateFormat('dd MMM yyyy HH:mm');
    final buf = StringBuffer();
    buf.writeln('<html><head><meta charset="utf-8"><title>Executive Board Briefing</title></head><body>');
    buf.writeln('<h1>TMG ENTERPRISE — EXECUTIVE BOARD BRIEFING</h1>');
    buf.writeln('<p><strong>Business:</strong> $businessName | <strong>Generated:</strong> ${fmt.format(generatedAt)} | <strong>AI Health Score:</strong> $healthScore/100 ($healthLabel)</p>');
    buf.writeln('<h2>1. Executive Summary</h2><p>$executiveSummary</p>');
    buf.writeln('<h2>2. Management Commentary</h2><p>$managementCommentary</p>');
    buf.writeln('<h2>3. Operational Risks &amp; Anomalies</h2><ul>');
    for (final i in insights) {
      buf.writeln('<li><strong>[${i.severity.name.toUpperCase()}] ${i.title}:</strong> ${i.finding}</li>');
    }
    buf.writeln('</ul><h2>4. Required Decisions</h2><ul>');
    for (final d in requiredDecisions) {
      buf.writeln('<li>$d</li>');
    }
    buf.writeln('</ul><h2>5. Recommended Actions &amp; Estimated Impact</h2><ul>');
    for (final i in insights) {
      buf.writeln('<li><strong>${i.recommendedAction}</strong> — <em>Impact: ${i.estimatedImpact}</em></li>');
    }
    buf.writeln('</ul></body></html>');
    return buf.toString();
  }
}

class AiExecutiveCopilotEngine {
  static Future<ExecutiveBriefingReport> generateBriefing({
    required TmgStore store,
  }) async {
    final biz = store.activeBusiness;
    final curr = biz.currencyCode;
    final now = DateTime.now();

    final matrix = MultiBranchCommandEngine.buildBranchMatrix(store);
    final prs = ProcurementEngine.requisitionsForBusiness(biz.id);
    final assets = AssetMaintenanceEngine.assetsForBusiness(biz.id);
    final leads = CrmPipelineEngine.opportunitiesForBusiness(biz.id);
    final aprs = ApprovalWorkflowEngine.requestsForBusiness(biz.id);
    final gov = await ExecutiveGovernanceEngine.evaluate(store);
    final audits = await AuditLogService.all(businessId: biz.id);
    final comp = AuditComplianceEngine.computeMetrics(audits);

    final totalSales = matrix.fold<double>(0, (s, b) => s + b.totalSales);
    final totalExpenses = matrix.fold<double>(0, (s, b) => s + b.totalExpenses);
    final netProfit = totalSales - totalExpenses;
    final marginPct = totalSales > 0 ? (netProfit / totalSales) * 100 : 0.0;

    final sortedBranches = [...matrix]
      ..sort((a, b) => b.netProfit.compareTo(a.netProfit));
    final topBranch =
        sortedBranches.isNotEmpty ? sortedBranches.first : null;

    final pendingApprovals =
        aprs.where((a) => a.status == ApprovalDecisionStatus.pending).length;
    final overdueAssets = assets
        .where((a) =>
            a.status != AssetOperationalStatus.operational || a.isServiceOverdue)
        .length;
    final totalLowStock =
        matrix.fold<int>(0, (s, b) => s + b.lowStockCount);
    final convRate = CrmPipelineEngine.conversionRatePercent(biz.id);
    final pipelineVal = leads
        .where((l) => !l.isWon && l.stage != CrmLeadStage.lost)
        .fold<double>(0, (s, l) => s + l.estimatedValue);

    final insights = <ExecutiveInsight>[];
    final decisions = <String>[];

    if (totalLowStock > 0) {
      insights.add(
        ExecutiveInsight(
          category: 'Inventory & Supply',
          severity: totalLowStock >= 3
              ? InsightSeverity.critical
              : InsightSeverity.warning,
          title: 'Low-Stock Anomaly Detected ($totalLowStock SKU(s))',
          finding:
              '$totalLowStock item(s) across ${matrix.length} branch(es) are below reorder threshold.',
          recommendedAction:
              'Issue replenishment Purchase Order or execute an Inter-Branch Stock Transfer immediately.',
          estimatedImpact: 'Prevent stockouts within 72 hours and protect daily revenue.',
        ),
      );
      decisions.add('Authorize emergency stock replenishment or inter-branch transfer for $totalLowStock low-stock item(s).');
    } else {
      insights.add(
        const ExecutiveInsight(
          category: 'Inventory & Supply',
          severity: InsightSeverity.opportunity,
          title: 'Healthy Stock Coverage Across Branches',
          finding: 'All active inventory SKUs are above minimum safety stock thresholds.',
          recommendedAction: 'Maintain automated reorder levels and lock bulk supplier pricing.',
          estimatedImpact: 'Zero lost sales from stockouts across active branches.',
        ),
      );
    }

    if (pendingApprovals > 0 || gov.delayedDeliveries > 0) {
      insights.add(
        ExecutiveInsight(
          category: 'Procurement & Governance',
          severity: pendingApprovals >= 2
              ? InsightSeverity.critical
              : InsightSeverity.warning,
          title: 'Approval & Delivery Bottleneck ($pendingApprovals Pending)',
          finding:
              '$pendingApprovals governance approval(s) pending and ${gov.delayedDeliveries} delayed supplier delivery(s).',
          recommendedAction:
              'Clear pending executive approvals in Governance Center and escalate delayed POs.',
          estimatedImpact: 'Unblock operational spend and eliminate fulfillment delays.',
        ),
      );
      decisions.add('Review and sign off on $pendingApprovals pending governance approval request(s).');
    } else {
      final committedSpend =
          prs.fold<double>(0, (s, p) => s + p.totalAmount);
      insights.add(
        ExecutiveInsight(
          category: 'Procurement & Governance',
          severity: InsightSeverity.opportunity,
          title: 'Procurement Pipeline Clear',
          finding:
              '${prs.length} requisition(s) tracked (${CurrencyService.format(committedSpend, curr)} total spend) with zero overdue approvals.',
          recommendedAction: 'Consolidate recurring supplier orders for volume rebates.',
          estimatedImpact: '3%–5% procurement cost savings on repeat orders.',
        ),
      );
    }

    if (overdueAssets > 0) {
      insights.add(
        ExecutiveInsight(
          category: 'Assets & Maintenance',
          severity: InsightSeverity.warning,
          title: 'Asset Service & Uptime Alert ($overdueAssets Asset(s))',
          finding:
              '$overdueAssets registered asset(s) require preventive maintenance or repair.',
          recommendedAction:
              'Schedule preventive maintenance work orders before peak operating hours.',
          estimatedImpact: 'Avoid unplanned equipment downtime and extend asset lifespan.',
        ),
      );
      decisions.add('Approve maintenance budget for $overdueAssets asset(s) due for service.');
    } else {
      insights.add(
        ExecutiveInsight(
          category: 'Assets & Maintenance',
          severity: InsightSeverity.opportunity,
          title: '100% Fleet & Equipment Availability',
          finding:
              'All ${assets.length} registered enterprise asset(s) are operational and within service intervals.',
          recommendedAction: 'Continue scheduled preventive maintenance cadence.',
          estimatedImpact: 'Maximum operational uptime across all branches.',
        ),
      );
    }
    insights.add(
      ExecutiveInsight(
        category: 'CRM & Commercial Growth',
        severity: convRate < 25 && leads.isNotEmpty
            ? InsightSeverity.warning
            : InsightSeverity.opportunity,
        title: 'CRM Pipeline (${convRate.toStringAsFixed(1)}% Conversion)',
        finding:
            '${leads.length} active opportunity(s) with ${CurrencyService.format(pipelineVal, curr)} open pipeline value.',
        recommendedAction:
            'Prioritize follow-ups on high-value proposal-stage leads within 24 hours.',
        estimatedImpact: 'Accelerate deal closure and lift quarterly revenue conversion.',
      ),
    );
    if (decisions.isEmpty) {
      decisions.add('Maintain current operational cadence and review monthly branch targets.');
    }
    final compositeScore =
        ((gov.healthScore + comp.complianceScore) / 2).round().clamp(0, 100);
    final healthLabel = compositeScore >= 85
        ? 'STRONG'
        : compositeScore >= 65
            ? 'STABLE'
            : 'ATTENTION REQUIRED';
    final topBranchText = topBranch != null
        ? '${topBranch.branchName} leads network profitability at ${CurrencyService.format(topBranch.netProfit, curr)} (${topBranch.healthScore}/100 health).'
        : 'Multi-branch telemetry active.';
    final executiveSummary =
        'Consolidated network revenue stands at ${CurrencyService.format(totalSales, curr)} with net profit of ${CurrencyService.format(netProfit, curr)} (${marginPct.toStringAsFixed(1)}% margin). $topBranchText Governance compliance is ${comp.complianceScore}/100.';
    final managementCommentary =
        'Operations across ${matrix.length} branch(es) remain synchronized in real time. Key management focus areas are clearing $pendingApprovals pending approval(s), addressing $totalLowStock low-stock item(s), and converting ${CurrencyService.format(pipelineVal, curr)} in open CRM pipeline.';
    return ExecutiveBriefingReport(
      businessId: biz.id,
      businessName: biz.bossName,
      generatedAt: now,
      healthScore: compositeScore,
      healthLabel: healthLabel,
      executiveSummary: executiveSummary,
      insights: insights,
      requiredDecisions: decisions,
      managementCommentary: managementCommentary,
    );
  }
  static Future<void> exportNarrativePdf(ExecutiveBriefingReport report) async {
    pw.Font? regularFont;
    pw.Font? boldFont;
    try {
      final regData = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
      regularFont = pw.Font.ttf(regData);
      boldFont = pw.Font.ttf(boldData);
    } catch (_) {}
    final pdf = pw.Document(
      theme: (regularFont != null && boldFont != null)
          ? pw.ThemeData.withFont(base: regularFont, bold: boldFont)
          : null,
    );
    final fmt = DateFormat('dd MMM yyyy HH:mm');
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Text(
            'TMG ENTERPRISE — AI EXECUTIVE BOARD BRIEFING',
            style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Business: ${report.businessName} • Generated: ${fmt.format(report.generatedAt)}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            'AI Health Score: ${report.healthScore}/100 (${report.healthLabel})',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.Divider(),
          pw.Text('1. EXECUTIVE SUMMARY',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 3),
          pw.Text(report.executiveSummary, style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 8),
          pw.Text('2. MANAGEMENT COMMENTARY',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 3),
          pw.Text(report.managementCommentary,
              style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 8),
          pw.Text('3. OPERATIONAL RISKS, DECISIONS & RECOMMENDED ACTIONS',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          ...report.insights.map(
            (i) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Text(
                '• [${i.severity.name.toUpperCase()}] ${i.title}: ${i.finding}\n  Action: ${i.recommendedAction} (Impact: ${i.estimatedImpact})',
                style: const pw.TextStyle(fontSize: 9.5),
              ),
            ),
          ),
        ],
      ),
    );
    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: 'TMG_Executive_Briefing_${report.businessId}.pdf',
    );
  }
}

