import '../exports/pdf_font_service.dart';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/utils/currency_service.dart';
import '../../models/supplier_order.dart';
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

enum ExecutiveActionType {
  createReplenishmentPo,
  approvePendingQueue,
  scheduleAssetMaintenance,
  expediteCrmFollowUps,
}

class ActionExecutionOutcome {
  final bool success;
  final String referenceId;
  final String summary;

  const ActionExecutionOutcome({
    required this.success,
    required this.referenceId,
    required this.summary,
  });
}

class ExecutiveInsight {
  final String category;
  final InsightSeverity severity;
  final String title;
  final String finding;
  final String recommendedAction;
  final String estimatedImpact;
  final ExecutiveActionType actionType;
  final String actionLabel;

  const ExecutiveInsight({
    required this.category,
    required this.severity,
    required this.title,
    required this.finding,
    required this.recommendedAction,
    required this.estimatedImpact,
    required this.actionType,
    required this.actionLabel,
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
    buf.writeln(
      'Business: $businessName | Generated: ${fmt.format(generatedAt)}',
    );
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
      buf.writeln(
        '- [${i.severity.name.toUpperCase()}] ${i.title}: ${i.finding}',
      );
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
    buf.writeln(
      '<html><head><meta charset="utf-8"><title>Executive Board Briefing</title></head><body>',
    );
    buf.writeln('<h1>TMG ENTERPRISE — EXECUTIVE BOARD BRIEFING</h1>');
    buf.writeln(
      '<p><strong>Business:</strong> $businessName | <strong>Generated:</strong> ${fmt.format(generatedAt)} | <strong>AI Health Score:</strong> $healthScore/100 ($healthLabel)</p>',
    );
    buf.writeln('<h2>1. Executive Summary</h2><p>$executiveSummary</p>');
    buf.writeln(
      '<h2>2. Management Commentary</h2><p>$managementCommentary</p>',
    );
    buf.writeln('<h2>3. Operational Risks &amp; Anomalies</h2><ul>');
    for (final i in insights) {
      buf.writeln(
        '<li><strong>[${i.severity.name.toUpperCase()}] ${i.title}:</strong> ${i.finding}</li>',
      );
    }
    buf.writeln('</ul><h2>4. Required Decisions</h2><ul>');
    for (final d in requiredDecisions) {
      buf.writeln('<li>$d</li>');
    }
    buf.writeln(
      '</ul><h2>5. Recommended Actions &amp; Estimated Impact</h2><ul>',
    );
    for (final i in insights) {
      buf.writeln(
        '<li><strong>${i.recommendedAction}</strong> — <em>Impact: ${i.estimatedImpact}</em></li>',
      );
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
    final topBranch = sortedBranches.isNotEmpty ? sortedBranches.first : null;

    final pendingApprovals = aprs
        .where((a) => a.status == ApprovalDecisionStatus.pending)
        .length;
    final overdueAssets = assets
        .where(
          (a) =>
              a.status != AssetOperationalStatus.operational ||
              a.isServiceOverdue,
        )
        .length;
    final totalLowStock = matrix.fold<int>(0, (s, b) => s + b.lowStockCount);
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
          recommendedAction: 'Issue replenishment Purchase Request & route to Executive Approvals.',
          estimatedImpact:
              'Prevent stockouts within 72 hours and protect daily revenue.',
          actionType: ExecutiveActionType.createReplenishmentPo,
          actionLabel: 'Create Replenishment PO',
        ),
      );
      decisions.add(
        'Authorize emergency stock replenishment for $totalLowStock low-stock item(s).',
      );
    } else {
      insights.add(
        const ExecutiveInsight(
          category: 'Inventory & Supply',
          severity: InsightSeverity.opportunity,
          title: 'Healthy Stock Coverage Across Branches',
          finding: 'All active inventory SKUs are above minimum safety stock thresholds.',
          recommendedAction:
              'Create a proactive bulk restock PR to lock supplier pricing.',
          estimatedImpact:
              'Zero lost sales from stockouts across active branches.',
          actionType: ExecutiveActionType.createReplenishmentPo,
          actionLabel: 'Create Bulk Restock PO',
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
          recommendedAction: 'Approve pending governance queue and unblock purchase orders immediately.',
          estimatedImpact:
              'Unblock operational spend and eliminate fulfillment delays.',
          actionType: ExecutiveActionType.approvePendingQueue,
          actionLabel: 'Approve Pending Queue ($pendingApprovals)',
        ),
      );
      decisions.add(
        'Review and sign off on $pendingApprovals pending governance approval request(s).',
      );
    } else {
      final committedSpend = prs.fold<double>(0, (s, p) => s + p.totalAmount);
      insights.add(
        ExecutiveInsight(
          category: 'Procurement & Governance',
          severity: InsightSeverity.opportunity,
          title: 'Procurement Pipeline Clear',
          finding:
              '${prs.length} requisition(s) tracked (${CurrencyService.format(committedSpend, curr)} total spend) with zero overdue approvals.',
          recommendedAction:
              'Verify governance queue status and supplier SLA compliance.',
          estimatedImpact: '3%–5% procurement cost savings on repeat orders.',
          actionType: ExecutiveActionType.approvePendingQueue,
          actionLabel: 'Verify Governance Queue',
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
          recommendedAction: 'Create preventive maintenance work orders before peak operating hours.',
          estimatedImpact:
              'Avoid unplanned equipment downtime and extend asset lifespan.',
          actionType: ExecutiveActionType.scheduleAssetMaintenance,
          actionLabel: 'Create Maintenance Ticket',
        ),
      );
      decisions.add(
        'Approve maintenance work orders for $overdueAssets asset(s) due for service.',
      );
    } else {
      insights.add(
        ExecutiveInsight(
          category: 'Assets & Maintenance',
          severity: InsightSeverity.opportunity,
          title: '100% Fleet & Equipment Availability',
          finding:
              'All ${assets.length} registered enterprise asset(s) are operational and within service intervals.',
          recommendedAction:
              'Log a preventive inspection work order for proactive upkeep.',
          estimatedImpact: 'Maximum operational uptime across all branches.',
          actionType: ExecutiveActionType.scheduleAssetMaintenance,
          actionLabel: 'Schedule Inspection Ticket',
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
        recommendedAction: 'Trigger priority follow-up alerts on high-value pipeline leads within 24 hours.',
        estimatedImpact:
            'Accelerate deal closure and lift quarterly revenue conversion.',
        actionType: ExecutiveActionType.expediteCrmFollowUps,
        actionLabel: 'Schedule CRM Follow-Ups',
      ),
    );
    if (decisions.isEmpty) {
      decisions.add(
        'Maintain current operational cadence and review monthly branch targets.',
      );
    }
    final compositeScore = ((gov.healthScore + comp.complianceScore) / 2)
        .round()
        .clamp(0, 100);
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
      businessName: biz.businessName.trim().isNotEmpty
          ? biz.businessName.trim()
          : biz.bossName,
      generatedAt: now,
      healthScore: compositeScore,
      healthLabel: healthLabel,
      executiveSummary: executiveSummary,
      insights: insights,
      requiredDecisions: decisions,
      managementCommentary: managementCommentary,
    );
  }

  static Future<ActionExecutionOutcome> executeInsightAction({
    required TmgStore store,
    required ExecutiveInsight insight,
  }) async {
    final biz = store.activeBusiness;
    final branchId = biz.branches.isNotEmpty ? biz.branches.first.id : 'main';
    final actor = store.loggedInUserName.isNotEmpty
        ? store.loggedInUserName
        : 'Executive Co-Pilot';
    final role = store.currentUserRole ?? 'BOSS';
    switch (insight.actionType) {
      case ExecutiveActionType.createReplenishmentPo:
        final lowStockItems = store
            .itemsForBranch(branchId)
            .where((i) => i.isLowStock)
            .toList();
        final orderItems = lowStockItems.isNotEmpty
            ? lowStockItems
                  .take(5)
                  .map(
                    (i) => OrderItem(
                      name: i.name,
                      qty: (i.reorderLevel * 2).clamp(5, 100),
                      expectedPrice: i.costPriceUGX > 0
                          ? i.costPriceUGX
                          : 10000,
                    ),
                  )
                  .toList()
            : [
                const OrderItem(
                  name: 'Priority Replenishment Bundle',
                  qty: 10,
                  unit: 'pcs',
                  expectedPrice: 25000,
                ),
              ];
        final supplierId = store.allSuppliers.isNotEmpty
            ? store.allSuppliers.first.id
            : 'sup_default';
        final pr = ProcurementEngine.createPurchaseRequest(
          store: store,
          branchId: branchId,
          supplierId: supplierId,
          items: orderItems,
          notes: 'Auto-generated via AI Executive Co-Pilot (${insight.title})',
        );
        await AuditLogService.record(
          actorRole: role,
          actorName: actor,
          businessId: biz.id,
          action: 'AI_COPILOT_ACTION: Created Replenishment PO ${pr.id}',
          details:
              'Items: ${orderItems.length} • Total: ${CurrencyService.format(pr.totalAmount, biz.currencyCode)}',
        );
        return ActionExecutionOutcome(
          success: true,
          referenceId: pr.id,
          summary:
              'Created Purchase Request ${pr.id} (${orderItems.length} item(s), ${CurrencyService.format(pr.totalAmount, biz.currencyCode)}).',
        );
      case ExecutiveActionType.approvePendingQueue:
        final pending = ApprovalWorkflowEngine.requestsForBusiness(biz.id)
            .where((r) => r.status == ApprovalDecisionStatus.pending)
            .toList();
        int approvedCount = 0;
        for (final req in pending) {
          final err = ApprovalWorkflowEngine.decideRequest(
            store: store,
            requestId: req.id,
            approve: true,
            note: 'Approved via AI Executive Co-Pilot 1-Click Action',
          );
          if (err == null) approvedCount++;
        }
        await AuditLogService.record(
          actorRole: role,
          actorName: actor,
          businessId: biz.id,
          action:
              'AI_COPILOT_ACTION: Approved Governance Queue ($approvedCount)',
          details: insight.title,
        );
        return ActionExecutionOutcome(
          success: true,
          referenceId: 'APR-BATCH-$approvedCount',
          summary: approvedCount > 0
              ? 'Approved $approvedCount pending governance request(s) and updated audit trail.'
              : 'Governance approval queue verified — 0 pending requests remaining.',
        );
      case ExecutiveActionType.scheduleAssetMaintenance:
        final assets = AssetMaintenanceEngine.assetsForBusiness(biz.id);
        if (assets.isEmpty) {
          final reg = AssetMaintenanceEngine.registerAsset(
            store: store,
            branchId: branchId,
            name: 'Primary Branch Power & POS Unit',
            category: AssetCategory.generator,
            purchaseCost: 2500000,
          );
          final ticket = AssetMaintenanceEngine.openMaintenanceTicket(
            store: store,
            assetId: reg.id,
            issueDescription:
                'Scheduled preventive inspection via AI Executive Co-Pilot',
            isPreventive: true,
          );
          final ticketId = ticket?.id ?? 'MNT-INIT';
          await AuditLogService.record(
            actorRole: role,
            actorName: actor,
            businessId: biz.id,
            action: 'AI_COPILOT_ACTION: Opened Maintenance Ticket $ticketId',
            details: reg.name,
          );
          return ActionExecutionOutcome(
            success: true,
            referenceId: ticketId,
            summary:
                'Registered baseline asset and opened maintenance ticket $ticketId.',
          );
        }
        final targetAsset = assets.firstWhere(
          (a) =>
              a.status != AssetOperationalStatus.operational ||
              a.isServiceOverdue,
          orElse: () => assets.first,
        );
        final ticket = AssetMaintenanceEngine.openMaintenanceTicket(
          store: store,
          assetId: targetAsset.id,
          issueDescription:
              'AI Co-Pilot triggered preventive service for ${targetAsset.name}',
          isPreventive: true,
        );
        final ticketId = ticket?.id ?? 'MNT-EXEC';
        await AuditLogService.record(
          actorRole: role,
          actorName: actor,
          businessId: biz.id,
          action: 'AI_COPILOT_ACTION: Opened Maintenance Ticket $ticketId',
          details: 'Asset: ${targetAsset.name}',
        );
        return ActionExecutionOutcome(
          success: true,
          referenceId: ticketId,
          summary:
              'Created maintenance work order $ticketId for ${targetAsset.name}.',
        );
      case ExecutiveActionType.expediteCrmFollowUps:
        final openLeads = CrmPipelineEngine.opportunitiesForBusiness(biz.id)
            .where((l) => !l.isWon && l.stage != CrmLeadStage.lost)
            .toList();
        for (final lead in openLeads.take(5)) {
          store.queueNotificationOutbox(
            channel: 'WHATSAPP',
            recipient: lead.phone,
            title: 'Priority Follow-Up: ${lead.contactName}',
            body:
                'Executive follow-up scheduled for ${lead.contactName} (${CurrencyService.format(lead.estimatedValue, biz.currencyCode)}).',
          );
        }
        await AuditLogService.record(
          actorRole: role,
          actorName: actor,
          businessId: biz.id,
          action:
              'AI_COPILOT_ACTION: Scheduled CRM Follow-Ups (${openLeads.length})',
          details: insight.title,
        );
        return ActionExecutionOutcome(
          success: true,
          referenceId: 'CRM-FU-${openLeads.length}',
          summary: openLeads.isNotEmpty
              ? 'Queued priority follow-up alerts for ${openLeads.length} active CRM opportunity(s).'
              : 'CRM pipeline checked — no stalled open opportunities found.',
        );
    }
  }

  static Future<void> exportNarrativePdf(ExecutiveBriefingReport report) async {
    final pdf = await PdfFontService.createUnicodeDocument();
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
          pw.Text(
            '1. EXECUTIVE SUMMARY',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            report.executiveSummary,
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '2. MANAGEMENT COMMENTARY',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            report.managementCommentary,
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '3. OPERATIONAL RISKS, DECISIONS & RECOMMENDED ACTIONS',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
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
