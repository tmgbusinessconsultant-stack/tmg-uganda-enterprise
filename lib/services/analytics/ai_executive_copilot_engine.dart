import '../exports/pdf_font_service.dart';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';

import '../../core/localization/language_governance_engine.dart';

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
    final lang = LanguageGovernancePolicyStore.defaultLanguageForBusiness(
      report.businessId,
    );
    String tr(String s) {
      const ar = {
        'AI EXECUTIVE BOARD BRIEFING': 'إحاطة مجلس الإدارة بالذكاء الاصطناعي',
        'Business': 'النشاط التجاري',
        'Generated': 'تم الإنشاء',
        'AI Health Score': 'درجة صحة الذكاء الاصطناعي',
        'STRONG': 'قوي',
        'STABLE': 'مستقر',
        'ATTENTION REQUIRED': 'يلزم الانتباه',
        'EXECUTIVE SUMMARY': 'الملخص التنفيذي',
        'MANAGEMENT COMMENTARY': 'تعليق الإدارة',
        'OPERATIONAL RISKS, DECISIONS & RECOMMENDED ACTIONS':
            'المخاطر التشغيلية والقرارات والإجراءات الموصى بها',
        'CRITICAL': 'حرج',
        'WARNING': 'تحذير',
        'OPPORTUNITY': 'فرصة',
        'Action:': 'الإجراء:',
        'Impact:': 'الأثر:',
        'Low-Stock Anomaly Detected': 'تم اكتشاف مخزون منخفض',
        'Healthy Stock Coverage Across Branches': 'تغطية مخزون صحية عبر الفروع',
        'Approval & Delivery Bottleneck': 'عائق الموافقة والتسليم',
        'Pending': 'معلق',
        'Procurement Pipeline Clear': 'مسار المشتريات واضح',
        'Asset Service & Uptime Alert': 'تنبيه خدمة الأصول',
        'Asset(s)': 'أصل',
        '100% Fleet & Equipment Availability': 'توفر الأسطول والمعدات 100%',
        'CRM Pipeline': 'مسار العملاء',
        'Conversion': 'تحويل',
        'item(s) across': 'عنصر عبر',
        'branch(es) are below reorder threshold.': 'فرع أقل من حد إعادة الطلب.',
        'All active inventory SKUs are above minimum safety stock thresholds.':
            'جميع عناصر المخزون فوق حدود الأمان.',
        'governance approval(s) pending and': 'موافقة حوكمة معلقة و',
        'delayed supplier delivery(s).': 'تسليم مورد متأخر.',
        'requisition(s) tracked': 'طلب متتبع',
        'total spend) with zero overdue approvals.':
            'إجمالي الإنفاق) بدون موافقات متأخرة.',
        'registered asset(s) require preventive maintenance or repair.':
            'أصل مسجل يحتاج صيانة وقائية أو إصلاح.',
        'All': 'جميع',
        'registered enterprise asset(s) are operational and within service intervals.':
            'أصل مسجل يعمل وضمن فترات الخدمة.',
        'active opportunity(s) with': 'فرصة نشطة بقيمة',
        'open pipeline value.': 'قيمة فرص مفتوحة.',
        'Issue replenishment Purchase Request & route to Executive Approvals.':
            'أصدر طلب شراء تجديد ووجهه للموافقات التنفيذية.',
        'Create a proactive bulk restock PR to lock supplier pricing.':
            'أنشئ طلب تجديد بالجملة لتثبيت أسعار المورد.',
        'Approve pending governance queue and unblock purchase orders immediately.':
            'وافق على قائمة الحوكمة المعلقة وفك أوامر الشراء فوراً.',
        'Verify governance queue status and supplier SLA compliance.':
            'تحقق من حالة قائمة الحوكمة وامتثال المورد.',
        'Create preventive maintenance work orders before peak operating hours.':
            'أنشئ أوامر صيانة وقائية قبل ساعات الذروة.',
        'Log a preventive inspection work order for proactive upkeep.':
            'سجل أمر فحص وقائي.',
        'Trigger priority follow-up alerts on high-value pipeline leads within 24 hours.':
            'فعّل تنبيهات متابعة ذات أولوية خلال 24 ساعة.',
        'Prevent stockouts within 72 hours and protect daily revenue.':
            'منع النفاد خلال 72 ساعة وحماية الإيرادات اليومية.',
        'Zero lost sales from stockouts across active branches.':
            'صفر مبيعات مفقودة من النفاد.',
        'Unblock operational spend and eliminate fulfillment delays.':
            'فك الإنفاق التشغيلي وإلغاء تأخيرات التنفيذ.',
        'procurement cost savings on repeat orders.':
            'توفير تكاليف المشتريات في الطلبات المتكررة.',
        'Avoid unplanned equipment downtime and extend asset lifespan.':
            'تجنب توقف المعدات وإطالة عمر الأصول.',
        'Maximum operational uptime across all branches.':
            'أقصى وقت تشغيل عبر جميع الفروع.',
        'Accelerate deal closure and lift quarterly revenue conversion.':
            'تسريع إغلاق الصفقات ورفع تحويل الإيرادات.',
        'Consolidated network revenue stands at': 'إيرادات الشبكة الموحدة تبلغ',
        'with net profit of': 'بصافي ربح',
        'margin).': 'هامش).',
        'leads network profitability at': 'يقود ربحية الشبكة عند',
        'health).': 'صحة).',
        'Multi-branch telemetry active.': 'قياس الفروع المتعددة نشط.',
        'Governance compliance is': 'امتثال الحوكمة هو',
        'Operations across': 'العمليات عبر',
        'branch(es) remain synchronized in real time. Key management focus areas are clearing':
            'فرع متزامنة في الوقت الفعلي. تركيز الإدارة على إخلاء',
        'pending approval(s), addressing': 'موافقة معلقة، ومعالجة',
        'low-stock item(s), and converting': 'عنصر منخفض المخزون، وتحويل',
        'in open CRM pipeline.': 'في فرص العملاء المفتوحة.',
      };
      const sw = {
        'AI EXECUTIVE BOARD BRIEFING': 'MUHTASARI WA BODI WA AI',
        'Business': 'Biashara',
        'Generated': 'Imetengenezwa',
        'AI Health Score': 'Alama ya Afya ya AI',
        'STRONG': 'IMARA',
        'STABLE': 'THABITI',
        'ATTENTION REQUIRED': 'INAHITAJI UMMAKINI',
        'EXECUTIVE SUMMARY': 'MUHTASARI',
        'MANAGEMENT COMMENTARY': 'MAELEZO YA USIMAMIZI',
        'OPERATIONAL RISKS, DECISIONS & RECOMMENDED ACTIONS':
            'HATARI, MAAMUZI NA VITENDO',
        'CRITICAL': 'MUHIMU',
        'WARNING': 'ONYO',
        'OPPORTUNITY': 'FURSA',
        'Action:': 'Kitendo:',
        'Impact:': 'Athari:',
        'Low-Stock Anomaly Detected': 'Hisa Chache Zimegunduliwa',
        'Healthy Stock Coverage Across Branches': 'Hisa Nzuri Katika Matawi',
        'Approval & Delivery Bottleneck': 'Kizuizi cha Idhini na Uwasilishaji',
        'Pending': 'Inasubiri',
        'Procurement Pipeline Clear': 'Ununuzi Uko Wazi',
        'Asset Service & Uptime Alert': 'Tahadhari ya Huduma ya Mali',
        'Asset(s)': 'Mali',
        '100% Fleet & Equipment Availability':
            'Upatikanaji wa Magari na Vifaa 100%',
        'CRM Pipeline': 'Mfumo wa Wateja',
        'Conversion': 'Uongofu',
        'item(s) across': 'vipengele katika',
        'branch(es) are below reorder threshold.':
            'matawi yako chini ya kiwango.',
        'All active inventory SKUs are above minimum safety stock thresholds.':
            'Hisa zote ziko juu ya kiwango cha usalama.',
        'governance approval(s) pending and': 'idhini zinasubiri na',
        'delayed supplier delivery(s).': 'uwasilishaji umechelewa.',
        'requisition(s) tracked': 'maombi yamefuatiliwa',
        'total spend) with zero overdue approvals.':
            'jumla) bila idhini zilizochelewa.',
        'registered asset(s) require preventive maintenance or repair.':
            'mali zinahitaji matengenezo.',
        'All': 'Mali zote',
        'registered enterprise asset(s) are operational and within service intervals.':
            'zinafanya kazi na ziko ndani ya muda wa huduma.',
        'active opportunity(s) with': 'fursa hai zenye',
        'open pipeline value.': 'thamani ya fursa wazi.',
        'Issue replenishment Purchase Request & route to Executive Approvals.':
            'Toa ombi la kujaza hisa.',
        'Create a proactive bulk restock PR to lock supplier pricing.':
            'Tengeneza ombi la hisa nyingi.',
        'Approve pending governance queue and unblock purchase orders immediately.':
            'Idhinisha foleni na fungua maagizo mara moja.',
        'Verify governance queue status and supplier SLA compliance.':
            'Hakiki foleni na uzingatiaji wa msambazaji.',
        'Create preventive maintenance work orders before peak operating hours.':
            'Tengeneza kazi za matengenezo kabla ya saa za kilele.',
        'Log a preventive inspection work order for proactive upkeep.':
            'Andika ukaguzi wa kuzuia.',
        'Trigger priority follow-up alerts on high-value pipeline leads within 24 hours.':
            'Washa tahadhari za ufuatiliaji ndani ya saa 24.',
        'Prevent stockouts within 72 hours and protect daily revenue.':
            'Zuia kuisha hisa ndani ya saa 72.',
        'Zero lost sales from stockouts across active branches.':
            'Hakuna mauzo yaliyopotea.',
        'Unblock operational spend and eliminate fulfillment delays.':
            'Fungua matumizi na ondoa ucheleweshaji.',
        'procurement cost savings on repeat orders.': 'akiba ya ununuzi.',
        'Avoid unplanned equipment downtime and extend asset lifespan.':
            'Epuka kusimama kwa vifaa.',
        'Maximum operational uptime across all branches.':
            'Muda mrefu wa uendeshaji.',
        'Accelerate deal closure and lift quarterly revenue conversion.':
            'Harakisha kufunga mikataba.',
        'Consolidated network revenue stands at': 'Mapato ya mtandao ni',
        'with net profit of': 'na faida halisi',
        'margin).': 'faida).',
        'leads network profitability at': 'inaongoza faida kwa',
        'health).': 'afya).',
        'Multi-branch telemetry active.': 'Matawi mengi yanafanya kazi.',
        'Governance compliance is': 'Uzingatiaji ni',
        'Operations across': 'Uendeshaji katika',
        'branch(es) remain synchronized in real time. Key management focus areas are clearing':
            'matawi umesawazishwa. Mkazo ni kusafisha',
        'pending approval(s), addressing': 'idhini zinazosubiri, kushughulikia',
        'low-stock item(s), and converting':
            'vipengele vya hisa chache, na kubadilisha',
        'in open CRM pipeline.': 'katika fursa wazi.',
      };
      const lg = {
        'AI EXECUTIVE BOARD BRIEFING': 'ALIPOTA YA AI EYABAKULU',
        'Business': 'Bizinesi',
        'Generated': 'Ekoleddwa',
        'AI Health Score': 'Obubonero bwObulamu bwa AI',
        'STRONG': 'AMAANYI',
        'STABLE': 'KIGUMINKIRIZA',
        'ATTENTION REQUIRED': 'KYETAAGA OKUFAAYO',
        'EXECUTIVE SUMMARY': 'OKUFUNZA KWABAKULU',
        'MANAGEMENT COMMENTARY': 'EKIROWOOZO KYABADUKANYA',
        'OPERATIONAL RISKS, DECISIONS & RECOMMENDED ACTIONS':
            'OBUZIBU, OKUSALAWO NEBIKOLWA',
        'CRITICAL': 'OBUZIBU',
        'WARNING': 'OKULABULA',
        'OPPORTUNITY': 'OMUKISA',
        'Action:': 'Ekikolwa:',
        'Impact:': 'Ekivaamu:',
        'Low-Stock Anomaly Detected': 'Ebyamaguzi Bitono',
        'Healthy Stock Coverage Across Branches':
            'Ebyamaguzi Birungi mu Matabi gonna',
        'Approval & Delivery Bottleneck': 'Okukkiriza Nokutuusa Biliweyo',
        'Pending': 'Bikyalindirira',
        'Procurement Pipeline Clear': 'Okugula Kulungi',
        'Asset Service & Uptime Alert': 'Okulabula kwEbyobugagga',
        'Asset(s)': 'Ebyobugagga',
        '100% Fleet & Equipment Availability':
            'Ebikozesebwa Byonna Bikola 100%',
        'CRM Pipeline': 'Enkola yAbakiyaala',
        'Conversion': 'Okukyusa',
        'item(s) across': 'ebyamaguzi mu',
        'branch(es) are below reorder threshold.':
            'matabi biri wansi womutindo gwokuddamu okugula.',
        'All active inventory SKUs are above minimum safety stock thresholds.':
            'Ebyamaguzi byonna biri waggulu womutindo omutono.',
        'governance approval(s) pending and': 'okukkiriza kulindirira era',
        'delayed supplier delivery(s).': 'okutuusa kwabalunzi kulwawo.',
        'requisition(s) tracked': 'okusaba kugobereddwa',
        'total spend) with zero overdue approvals.':
            'ensasanya yonna) nga tewali kukkiriza kulwawo.',
        'registered asset(s) require preventive maintenance or repair.':
            'ebyobugagga byetaaga okuddaabirizibwa.',
        'All': 'Byonna',
        'registered enterprise asset(s) are operational and within service intervals.':
            'ebyobugagga bikola bulungi.',
        'active opportunity(s) with': 'emikisa egikola ne',
        'open pipeline value.': 'omuwendo gwemikisa egiggule.',
        'Issue replenishment Purchase Request & route to Executive Approvals.':
            'Saba okugula era otume eri Abakulu bakkirize.',
        'Create a proactive bulk restock PR to lock supplier pricing.':
            'Kola okusaba okugula okunene okusiba emiwendo.',
        'Approve pending governance queue and unblock purchase orders immediately.':
            'Kkiriza ebiri mu lunyiriri era oggulewo okugula mangu.',
        'Verify governance queue status and supplier SLA compliance.':
            'Kebera embeera yokukkiriza nabalunzi.',
        'Create preventive maintenance work orders before peak operating hours.':
            'Kola emirimu gyokuddaabiriza nga tebannatandika kukola nnyo.',
        'Log a preventive inspection work order for proactive upkeep.':
            'Wandiika omulimu gwokukebera.',
        'Trigger priority follow-up alerts on high-value pipeline leads within 24 hours.':
            'Goberera abakiyaala abakulu mu ssaawa 24.',
        'Prevent stockouts within 72 hours and protect daily revenue.':
            'Ziyiza okuweerawo mu ssaawa 72 era okuume enyingiza.',
        'Zero lost sales from stockouts across active branches.':
            'Tewali kutunda kufiirwa olwokuweerawo.',
        'Unblock operational spend and eliminate fulfillment delays.':
            'Ggulawo ensasanya era oggyewo okulwawo.',
        'procurement cost savings on repeat orders.':
            'okutaasa ensiiimbi mu kugula okuddirira.',
        'Avoid unplanned equipment downtime and extend asset lifespan.':
            'Weewale okuyimirira kwabikozesebwa era oyongeze obulamu bwabyo.',
        'Maximum operational uptime across all branches.':
            'Okukola okusinga mu matabi gonna.',
        'Accelerate deal closure and lift quarterly revenue conversion.':
            'Yanguwa okumaliriza era oyimuse enyingiza.',
        'Consolidated network revenue stands at': 'Enyingiza yonna eri ku',
        'with net profit of': 'namagoba ga',
        'margin).': 'omugabo).',
        'leads network profitability at': 'ekulembera amagoba ku',
        'health).': 'obulamu).',
        'Multi-branch telemetry active.': 'Amatabi mangi gakola.',
        'Governance compliance is': 'Obugondera bwobufuzi buli',
        'Operations across': 'Emirimu mu',
        'branch(es) remain synchronized in real time. Key management focus areas are clearing':
            'matabi gikwatagana. Ekikulu kwe kusazaamu',
        'pending approval(s), addressing':
            'okukkiriza okulindirira, okukola ku',
        'low-stock item(s), and converting': 'ebyamaguzi ebitono, nokukyusa',
        'in open CRM pipeline.': 'mu mikisa egiggule.',
      };
      final m = lang == SupportedLanguage.arabic
          ? ar
          : lang == SupportedLanguage.swahili
          ? sw
          : lang == SupportedLanguage.luganda
          ? lg
          : const <String, String>{};
      var out = s;
      final keys = m.keys.toList()
        ..sort((a, b) => b.length.compareTo(a.length));
      for (final k in keys) {
        out = out.replaceAll(k, m[k]!);
      }
      return out;
    }

    final pdf = await PdfFontService.createUnicodeDocument();
    final fmt = DateFormat('dd MMM yyyy HH:mm');
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          TmgText(
            'TMG ENTERPRISE — ${tr('AI EXECUTIVE BOARD BRIEFING')}',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          TmgText(
            '${tr('Business')}: ${report.businessName} • ${tr('Generated')}: ${fmt.format(report.generatedAt)}',
            style: const pw.TextStyle(fontSize: 11),
          ),
          TmgText(
            '${tr('AI Health Score')}: ${report.healthScore}/100 (${tr(report.healthLabel)})',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.Divider(),
          TmgText(
            '1. ${tr('EXECUTIVE SUMMARY')}',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 3),
          TmgText(
            tr(report.executiveSummary),
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.SizedBox(height: 8),
          TmgText(
            '2. ${tr('MANAGEMENT COMMENTARY')}',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 3),
          TmgText(
            tr(report.managementCommentary),
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.SizedBox(height: 8),
          TmgText(
            '3. ${tr('OPERATIONAL RISKS, DECISIONS & RECOMMENDED ACTIONS')}',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          ...report.insights.map(
            (i) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: TmgText(
                '• [${tr(i.severity.name.toUpperCase())}] ${tr(i.title)}: ${tr(i.finding)}\n  ${tr('Action:')} ${tr(i.recommendedAction)} (${tr('Impact:')} ${tr(i.estimatedImpact)})',
                style: const pw.TextStyle(fontSize: 11),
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
