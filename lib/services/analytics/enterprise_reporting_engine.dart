import 'dart:convert';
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

enum EnterpriseReportPack {
  executiveBoard('Executive Board Report', 'Consolidated financials, branch rankings, health & compliance scores'),
  monthlyBranch('Monthly Branch Report', 'Branch-by-branch sales, expenses, net profit & stock transfers'),
  procurementRisk('Procurement Risk Report', 'Open PR/POs, supplier spend, pending approvals & delivery status'),
  assetUtilization('Asset Utilization Report', 'Asset valuation, maintenance spend, breakdowns & service schedule'),
  crmConversion('CRM Conversion Report', 'Lead pipeline value, stage funnel & conversion rate analysis'),
  complianceAudit('Compliance & Audit Report', 'Governance approvals, backup status, sync events & audit trail');

  final String title;
  final String subtitle;
  const EnterpriseReportPack(this.title, this.subtitle);
}

class EnterpriseReportRow {
  final String label;
  final String metric1;
  final String metric2;
  final String status;

  const EnterpriseReportRow({
    required this.label,
    required this.metric1,
    required this.metric2,
    required this.status,
  });

  Map<String, dynamic> toMap() => {
        'label': label,
        'metric1': metric1,
        'metric2': metric2,
        'status': status,
      };
}

class EnterpriseReportDocument {
  final EnterpriseReportPack pack;
  final String businessId;
  final String businessName;
  final DateTime generatedAt;
  final Map<String, String> summaryKpis;
  final List<EnterpriseReportRow> rows;

  const EnterpriseReportDocument({
    required this.pack,
    required this.businessId,
    required this.businessName,
    required this.generatedAt,
    required this.summaryKpis,
    required this.rows,
  });
}

class EnterpriseReportingEngine {
  static Future<EnterpriseReportDocument> generate({
    required TmgStore store,
    required EnterpriseReportPack pack,
  }) async {
    final biz = store.activeBusiness;
    final curr = biz.currencyCode;
    final now = DateTime.now();

    final matrix = MultiBranchCommandEngine.buildBranchMatrix(store);
    final prs = ProcurementEngine.requisitionsForBusiness(biz.id);
    final assets = AssetMaintenanceEngine.assetsForBusiness(biz.id);
    final tickets = AssetMaintenanceEngine.ticketsForBusiness(biz.id);
    final leads = CrmPipelineEngine.opportunitiesForBusiness(biz.id);
    final aprs = ApprovalWorkflowEngine.requestsForBusiness(biz.id);
    final gov = await ExecutiveGovernanceEngine.evaluate(store);
    final audits = await AuditLogService.all(businessId: biz.id);
    final comp = AuditComplianceEngine.computeMetrics(audits);

    final totalSales = matrix.fold<double>(0, (s, b) => s + b.totalSales);
    final totalExpenses = matrix.fold<double>(0, (s, b) => s + b.totalExpenses);
    final netProfit = totalSales - totalExpenses;

    switch (pack) {
      case EnterpriseReportPack.executiveBoard:
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Consolidated Sales': CurrencyService.format(totalSales, curr),
            'Net Profit': CurrencyService.format(netProfit, curr),
            'Health Score': '${gov.healthScore}/100 (${gov.healthLabel})',
            'Compliance Score': '${comp.complianceScore}/100',
          },
          rows: matrix
              .map((b) => EnterpriseReportRow(
                    label: b.branchName,
                    metric1: 'Sales: ${CurrencyService.format(b.totalSales, curr)}',
                    metric2: 'Profit: ${CurrencyService.format(b.netProfit, curr)}',
                    status: 'Score ${b.healthScore}/100',
                  ))
              .toList(),
        );

      case EnterpriseReportPack.monthlyBranch:
        final transfers = MultiBranchCommandEngine.transfersForBusiness(biz.id);
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Active Branches': '${matrix.length}',
            'Total Sales': CurrencyService.format(totalSales, curr),
            'Total Expenses': CurrencyService.format(totalExpenses, curr),
            'Stock Transfers': '${transfers.length}',
          },
          rows: matrix
              .map((b) => EnterpriseReportRow(
                    label: b.branchName,
                    metric1: 'Rev: ${CurrencyService.format(b.totalSales, curr)}',
                    metric2: 'Exp: ${CurrencyService.format(b.totalExpenses, curr)}',
                    status: 'Low Stock: ${b.lowStockCount}',
                  ))
              .toList(),
        );

      case EnterpriseReportPack.procurementRisk:
        final totalSpend = prs.fold<double>(0, (s, p) => s + p.totalAmount);
        final openCount = prs
            .where((p) =>
                p.stage != ProcurementStage.invoicedAndPaid &&
                p.stage != ProcurementStage.rejected)
            .length;
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Total Requisitions': '${prs.length}',
            'Open POs / PRs': '$openCount',
            'Committed Spend': CurrencyService.format(totalSpend, curr),
            'Delayed Deliveries': '${gov.delayedDeliveries}',
          },
          rows: prs
              .map((p) => EnterpriseReportRow(
                    label: '${p.id} • ${p.supplierName}',
                    metric1: CurrencyService.format(p.totalAmount, curr),
                    metric2: '${p.items.length} line(s)',
                    status: p.stage.name.toUpperCase(),
                  ))
              .toList(),
        );

      case EnterpriseReportPack.assetUtilization:
        final totalValue = assets.fold<double>(0, (s, a) => s + a.currentBookValue);
        final maintSpend =
            assets.fold<double>(0, (s, a) => s + a.totalMaintenanceCost);
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Registered Assets': '${assets.length}',
            'Asset Book Value': CurrencyService.format(totalValue, curr),
            'Maintenance Spend': CurrencyService.format(maintSpend, curr),
            'Work Orders': '${tickets.length}',
          },
          rows: assets
              .map((a) => EnterpriseReportRow(
                    label: '${a.assetCode} • ${a.name}',
                    metric1: 'Val: ${CurrencyService.format(a.currentBookValue, curr)}',
                    metric2: 'Maint: ${CurrencyService.format(a.totalMaintenanceCost, curr)}',
                    status: a.status.name.toUpperCase(),
                  ))
              .toList(),
        );

      case EnterpriseReportPack.crmConversion:
        final pipelineVal = leads
            .where((l) => !l.isWon && l.stage != CrmLeadStage.lost)
            .fold<double>(0, (s, l) => s + l.estimatedValue);
        final wonVal = leads
            .where((l) => l.isWon)
            .fold<double>(0, (s, l) => s + l.estimatedValue);
        final conv = CrmPipelineEngine.conversionRatePercent(biz.id);
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Total Opportunities': '${leads.length}',
            'Open Pipeline': CurrencyService.format(pipelineVal, curr),
            'Won Revenue': CurrencyService.format(wonVal, curr),
            'Conversion Rate': '${conv.toStringAsFixed(1)}%',
          },
          rows: leads
              .map((l) => EnterpriseReportRow(
                    label: l.contactName,
                    metric1: CurrencyService.format(l.estimatedValue, curr),
                    metric2: l.phone,
                    status: l.stage.label.toUpperCase(),
                  ))
              .toList(),
        );

      case EnterpriseReportPack.complianceAudit:
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Compliance Score': '${comp.complianceScore}/100',
            'Total Audit Events': '${comp.totalEvents}',
            'Approvals Granted': '${comp.approvalsGranted}',
            'Backup Snapshots': '${comp.backupEvents}',
          },
          rows: aprs
              .map((a) => EnterpriseReportRow(
                    label: '${a.id} • ${a.title}',
                    metric1: CurrencyService.format(a.amount, curr),
                    metric2: 'By: ${a.requestedBy}',
                    status: a.status.name.toUpperCase(),
                  ))
              .toList(),
        );
    }
  }

  static String _csvEscape(String v) => '"${v.replaceAll('"', '""')}"';

  static String buildReportCsv(EnterpriseReportDocument doc) {
    final buf = StringBuffer();
    buf.writeln('Report,Business,GeneratedAt');
    buf.writeln(
        '${_csvEscape(doc.pack.title)},${_csvEscape(doc.businessName)},${_csvEscape(doc.generatedAt.toIso8601String())}');
    buf.writeln('');
    buf.writeln('KPI,Value');
    doc.summaryKpis.forEach((k, v) {
      buf.writeln('${_csvEscape(k)},${_csvEscape(v)}');
    });
    buf.writeln('');
    buf.writeln('Item,Metric 1,Metric 2,Status');
    for (final r in doc.rows) {
      buf.writeln([
        _csvEscape(r.label),
        _csvEscape(r.metric1),
        _csvEscape(r.metric2),
        _csvEscape(r.status),
      ].join(','));
    }
    return buf.toString();
  }
  static String buildReportJson(EnterpriseReportDocument doc) {
    return const JsonEncoder.withIndent('  ').convert({
      'reportPack': doc.pack.name,
      'reportTitle': doc.pack.title,
      'businessId': doc.businessId,
      'businessName': doc.businessName,
      'generatedAt': doc.generatedAt.toIso8601String(),
      'summaryKpis': doc.summaryKpis,
      'rows': doc.rows.map((r) => r.toMap()).toList(),
    });
  }
  static String buildReportDocxContent(EnterpriseReportDocument doc) {
    final fmt = DateFormat('dd MMM yyyy HH:mm');
    final buf = StringBuffer();
    buf.writeln('${doc.pack.title}');
    buf.writeln('TMG ENTERPRISE — ${doc.pack.title.toUpperCase()}');
    buf.writeln('Business: ${doc.businessName} | Generated: ${fmt.format(doc.generatedAt)}');
    buf.writeln('Executive Summary KPIs');
    doc.summaryKpis.forEach((k, v) {
      buf.writeln('$k: $v');
    });
    buf.writeln('Detailed Breakdown');
    buf.writeln('Item\tMetric 1\tMetric 2\tStatus');
    for (final r in doc.rows) {
      buf.writeln('${r.label}\t${r.metric1}\t${r.metric2}\t${r.status}');
    }
    buf.writeln('');
    return buf.toString();
  }
  static Future<void> exportReportPdf(EnterpriseReportDocument doc) async {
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
            'TMG ENTERPRISE — ${doc.pack.title.toUpperCase()}',
            style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Business: ${doc.businessName} • Generated: ${fmt.format(doc.generatedAt)}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Divider(),
          ...doc.summaryKpis.entries.map(
            (e) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Text('${e.key}: ${e.value}',
                  style: pw.TextStyle(
                      fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Divider(),
          if (doc.rows.isEmpty)
            pw.Text('No line records recorded for this report pack yet.',
                style: const pw.TextStyle(fontSize: 10))
          else
            ...doc.rows.map(
              (r) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 5),
                child: pw.Text(
                  '• ${r.label} | ${r.metric1} | ${r.metric2} | [${r.status}]',
                  style: const pw.TextStyle(fontSize: 9.5),
                ),
              ),
            ),
        ],
      ),
    );
    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: 'TMG_${doc.pack.name}_${doc.businessId}.pdf',
    );
  }
}
