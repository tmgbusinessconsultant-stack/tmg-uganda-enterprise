import '../../config/app_release_config.dart';
import '../../core/governance/tenant_data_context.dart';
import '../../core/ontology/money.dart';
import '../../core/tax/jurisdiction_tax_engine.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../exports/pdf_font_service.dart';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';

import '../../core/localization/language_governance_engine.dart';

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
  executiveBoard(
    'Executive Board Report',
    'Consolidated financials, branch rankings, health & compliance scores',
  ),
  monthlyBranch(
    'Monthly Branch Report',
    'Branch-by-branch sales, expenses, net profit & stock transfers',
  ),
  procurementRisk(
    'Procurement Risk Report',
    'Open PR/POs, supplier spend, pending approvals & delivery status',
  ),
  assetUtilization(
    'Asset Utilization Report',
    'Asset valuation, maintenance spend, breakdowns & service schedule',
  ),
  crmConversion(
    'CRM Conversion Report',
    'Lead pipeline value, stage funnel & conversion rate analysis',
  ),
  complianceAudit(
    'Compliance & Audit Report',
    'Governance approvals, backup status, sync events & audit trail',
  ),
  statutoryTaxZReport(
    'Statutory Tax & Z-Report',
    'Live POS gross sales, URA Output VAT (18%), WHT (6%) & daily reconciliation',
  );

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
          businessName: biz.businessName.trim().isNotEmpty
              ? biz.businessName.trim()
              : biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Consolidated Sales': CurrencyService.format(totalSales, curr),
            'Net Profit': CurrencyService.format(netProfit, curr),
            'Health Score': '${gov.healthScore}/100 (${gov.healthLabel})',
            'Compliance Score': '${comp.complianceScore}/100',
          },
          rows: matrix
              .map(
                (b) => EnterpriseReportRow(
                  label: b.branchName,
                  metric1:
                      'Sales: ${CurrencyService.format(b.totalSales, curr)}',
                  metric2:
                      'Profit: ${CurrencyService.format(b.netProfit, curr)}',
                  status: 'Score ${b.healthScore}/100',
                ),
              )
              .toList(),
        );

      case EnterpriseReportPack.monthlyBranch:
        final transfers = MultiBranchCommandEngine.transfersForBusiness(biz.id);
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.businessName.trim().isNotEmpty
              ? biz.businessName.trim()
              : biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Active Branches': '${matrix.length}',
            'Total Sales': CurrencyService.format(totalSales, curr),
            'Total Expenses': CurrencyService.format(totalExpenses, curr),
            'Stock Transfers': '${transfers.length}',
          },
          rows: matrix
              .map(
                (b) => EnterpriseReportRow(
                  label: b.branchName,
                  metric1: 'Rev: ${CurrencyService.format(b.totalSales, curr)}',
                  metric2:
                      'Exp: ${CurrencyService.format(b.totalExpenses, curr)}',
                  status: 'Low Stock: ${b.lowStockCount}',
                ),
              )
              .toList(),
        );

      case EnterpriseReportPack.procurementRisk:
        final totalSpend = prs.fold<double>(0, (s, p) => s + p.totalAmount);
        final openCount = prs
            .where(
              (p) =>
                  p.stage != ProcurementStage.invoicedAndPaid &&
                  p.stage != ProcurementStage.rejected,
            )
            .length;
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.businessName.trim().isNotEmpty
              ? biz.businessName.trim()
              : biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Total Requisitions': '${prs.length}',
            'Open POs / PRs': '$openCount',
            'Committed Spend': CurrencyService.format(totalSpend, curr),
            'Delayed Deliveries': '${gov.delayedDeliveries}',
          },
          rows: prs
              .map(
                (p) => EnterpriseReportRow(
                  label: '${p.id} • ${p.supplierName}',
                  metric1: CurrencyService.format(p.totalAmount, curr),
                  metric2: '${p.items.length} line(s)',
                  status: p.stage.name.toUpperCase(),
                ),
              )
              .toList(),
        );

      case EnterpriseReportPack.assetUtilization:
        final totalValue = assets.fold<double>(
          0,
          (s, a) => s + a.currentBookValue,
        );
        final maintSpend = assets.fold<double>(
          0,
          (s, a) => s + a.totalMaintenanceCost,
        );
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.businessName.trim().isNotEmpty
              ? biz.businessName.trim()
              : biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Registered Assets': '${assets.length}',
            'Asset Book Value': CurrencyService.format(totalValue, curr),
            'Maintenance Spend': CurrencyService.format(maintSpend, curr),
            'Work Orders': '${tickets.length}',
          },
          rows: assets
              .map(
                (a) => EnterpriseReportRow(
                  label: '${a.assetCode} • ${a.name}',
                  metric1:
                      'Val: ${CurrencyService.format(a.currentBookValue, curr)}',
                  metric2:
                      'Maint: ${CurrencyService.format(a.totalMaintenanceCost, curr)}',
                  status: a.status.name.toUpperCase(),
                ),
              )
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
          businessName: biz.businessName.trim().isNotEmpty
              ? biz.businessName.trim()
              : biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Total Opportunities': '${leads.length}',
            'Open Pipeline': CurrencyService.format(pipelineVal, curr),
            'Won Revenue': CurrencyService.format(wonVal, curr),
            'Conversion Rate': '${conv.toStringAsFixed(1)}%',
          },
          rows: leads
              .map(
                (l) => EnterpriseReportRow(
                  label: l.contactName,
                  metric1: CurrencyService.format(l.estimatedValue, curr),
                  metric2: l.phone,
                  status: l.stage.label.toUpperCase(),
                ),
              )
              .toList(),
        );

      case EnterpriseReportPack.complianceAudit:
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.businessName.trim().isNotEmpty
              ? biz.businessName.trim()
              : biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Compliance Score': '${comp.complianceScore}/100',
            'Total Audit Events': '${comp.totalEvents}',
            'Approvals Granted': '${comp.approvalsGranted}',
            'Backup Snapshots': '${comp.backupEvents}',
          },
          rows: aprs
              .map(
                (a) => EnterpriseReportRow(
                  label: '${a.id} - ${a.title}',
                  metric1: CurrencyService.format(a.amount, curr),
                  metric2: 'By: ${a.requestedBy}',
                  status: a.status.name.toUpperCase(),
                ),
              )
              .toList(),
        );
      case EnterpriseReportPack.statutoryTaxZReport:
        final countryGuess = curr == 'QAR'
            ? 'QA'
            : (curr == 'AED'
                  ? 'AE'
                  : (curr == 'SAR'
                        ? 'SA'
                        : (curr == 'KES'
                              ? 'KE'
                              : (curr == 'TZ' ? 'TZ' : 'UG'))));
        final tenantCtx = TenantDataContext(
          businessId: biz.id,
          workspaceId: biz.id,
          countryCode: countryGuess,
          currencyCode: curr,
          featureFlags: IntelligenceFeatureFlags.forPlan(biz.planName),
        );
        final taxRes = JurisdictionTaxEngine.compute(
          tenant: tenantCtx,
          grossSales: Money(amount: totalSales, currencyCode: curr),
        );
        final outputVat = taxRes.outputVat.amount;
        final whtProvision = taxRes.withholdingProvision.amount;
        final netCashAfterVat = netProfit - outputVat - whtProvision;
        return EnterpriseReportDocument(
          pack: pack,
          businessId: biz.id,
          businessName: biz.businessName.trim().isNotEmpty
              ? biz.businessName.trim()
              : biz.bossName,
          generatedAt: now,
          summaryKpis: {
            'Tax Authority': taxRes.profile.taxAuthorityName,
            'Active Branches': '${matrix.length}',
            'Gross POS Sales': CurrencyService.format(totalSales, curr),
            taxRes.profile.vatLabel: CurrencyService.format(outputVat, curr),
            'Withholding Provision': CurrencyService.format(whtProvision, curr),
            'Operating Expenses': CurrencyService.format(totalExpenses, curr),
            'Net Cash After Tax': CurrencyService.format(netCashAfterVat, curr),
          },
          rows: matrix.map((b) {
            final bTax = JurisdictionTaxEngine.compute(
              tenant: tenantCtx,
              grossSales: Money(amount: b.totalSales, currencyCode: curr),
            );
            return EnterpriseReportRow(
              label: b.branchName,
              metric1: 'Sales: ${CurrencyService.format(b.totalSales, curr)}',
              metric2: '${bTax.profile.vatLabel}: ${bTax.outputVat.format()}',
              status: b.totalSales > 0 ? 'ACTIVE' : 'IDLE',
            );
          }).toList(),
        );
    }
  }

  static String _csvEscape(String v) => '"${v.replaceAll('"', '""')}"';

  static String buildReportCsv(EnterpriseReportDocument doc) {
    final buf = StringBuffer();
    buf.writeln('Report,Business,GeneratedAt');
    buf.writeln(
      '${_csvEscape(doc.pack.title)},${_csvEscape(doc.businessName)},${_csvEscape(doc.generatedAt.toIso8601String())}',
    );
    buf.writeln();
    buf.writeln('KPI,Value');
    doc.summaryKpis.forEach((k, v) {
      buf.writeln('${_csvEscape(k)},${_csvEscape(v)}');
    });
    buf.writeln();
    buf.writeln('Item,Metric 1,Metric 2,Status');
    for (final r in doc.rows) {
      buf.writeln(
        [
          _csvEscape(r.label),
          _csvEscape(r.metric1),
          _csvEscape(r.metric2),
          _csvEscape(r.status),
        ].join(','),
      );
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
    buf.writeln(doc.pack.title);
    buf.writeln('TMG ENTERPRISE — ${doc.pack.title.toUpperCase()}');
    buf.writeln(
      'Business: ${doc.businessName} | Generated: ${fmt.format(doc.generatedAt)}',
    );
    buf.writeln('Executive Summary KPIs');
    doc.summaryKpis.forEach((k, v) {
      buf.writeln('$k: $v');
    });
    buf.writeln('Detailed Breakdown');
    buf.writeln('Item\tMetric 1\tMetric 2\tStatus');
    for (final r in doc.rows) {
      buf.writeln('${r.label}\t${r.metric1}\t${r.metric2}\t${r.status}');
    }
    buf.writeln();
    return buf.toString();
  }

  static Future<void> exportReportPdf(EnterpriseReportDocument doc) async {
    final lang = LanguageGovernancePolicyStore.defaultLanguageForBusiness(
      doc.businessId,
    );
    String tr(String s) {
      const ar = {
        'Executive Board Report': 'تقرير مجلس الإدارة',
        'Monthly Branch Report': 'تقرير الفروع الشهري',
        'Procurement Risk Report': 'تقرير مخاطر المشتريات',
        'Asset Utilization Report': 'تقرير استخدام الأصول',
        'CRM Conversion Report': 'تقرير تحويل العملاء',
        'Compliance & Audit Report': 'تقرير الامتثال والتدقيق',
        'Statutory Tax & Z-Report': 'تقرير الضرائب القانوني',
        'Business': 'النشاط التجاري',
        'Generated': 'تم الإنشاء',
        'No line records recorded for this report pack yet.':
            'لا توجد سجلات لهذا التقرير بعد.',
        'Consolidated Sales': 'المبيعات الموحدة',
        'Net Profit': 'صافي الربح',
        'Health Score': 'درجة الصحة',
        'Compliance Score': 'درجة الامتثال',
        'Active Branches': 'الفروع النشطة',
        'Total Sales': 'إجمالي المبيعات',
        'Total Expenses': 'إجمالي المصروفات',
        'Stock Transfers': 'تحويلات المخزون',
        'Total Requisitions': 'إجمالي الطلبات',
        'Open POs / PRs': 'طلبات مفتوحة',
        'Committed Spend': 'الإنفاق الملتزم',
        'Delayed Deliveries': 'التسليمات المتأخرة',
        'Registered Assets': 'الأصول المسجلة',
        'Asset Book Value': 'القيمة الدفترية للأصول',
        'Maintenance Spend': 'إنفاق الصيانة',
        'Work Orders': 'أوامر العمل',
        'Total Opportunities': 'إجمالي الفرص',
        'Open Pipeline': 'الفرص المفتوحة',
        'Won Revenue': 'إيرادات الفوز',
        'Conversion Rate': 'معدل التحويل',
        'Total Audit Events': 'إجمالي أحداث التدقيق',
        'Approvals Granted': 'الموافقات الممنوحة',
        'Backup Snapshots': 'النسخ الاحتياطية',
        'Tax Authority': 'السلطة الضريبية',
        'Gross POS Sales': 'إجمالي مبيعات نقاط البيع',
        'Withholding Provision': 'مخصص الاستقطاع',
        'Operating Expenses': 'المصروفات التشغيلية',
        'Net Cash After Tax': 'صافي النقد بعد الضريبة',
        'Sales:': 'المبيعات:',
        'Profit:': 'الربح:',
        'Rev:': 'الإيرادات:',
        'Exp:': 'المصروفات:',
        'Val:': 'القيمة:',
        'Maint:': 'الصيانة:',
        'By:': 'بواسطة:',
        'Score': 'الدرجة',
        'Low Stock:': 'مخزون منخفض:',
        'line(s)': 'بند',
        'ACTIVE': 'نشط',
        'IDLE': 'خامل',
      };
      const sw = {
        'Executive Board Report': 'Ripoti ya Bodi',
        'Monthly Branch Report': 'Ripoti ya Matawi ya Mwezi',
        'Procurement Risk Report': 'Ripoti ya Hatari ya Ununuzi',
        'Asset Utilization Report': 'Ripoti ya Matumizi ya Mali',
        'CRM Conversion Report': 'Ripoti ya Uongofu wa Wateja',
        'Compliance & Audit Report': 'Ripoti ya Uzingatiaji na Ukaguzi',
        'Statutory Tax & Z-Report': 'Ripoti ya Kodi',
        'Business': 'Biashara',
        'Generated': 'Imetengenezwa',
        'No line records recorded for this report pack yet.':
            'Hakuna kumbukumbu bado.',
        'Consolidated Sales': 'Mauzo Yaliyounganishwa',
        'Net Profit': 'Faida Halisi',
        'Health Score': 'Alama ya Afya',
        'Compliance Score': 'Alama ya Uzingatiaji',
        'Active Branches': 'Matawi Hai',
        'Total Sales': 'Jumla ya Mauzo',
        'Total Expenses': 'Jumla ya Matumizi',
        'Stock Transfers': 'Uhamisho wa Hisa',
        'Total Requisitions': 'Jumla ya Maombi',
        'Open POs / PRs': 'Maombi Wazi',
        'Committed Spend': 'Matumizi Yaliyoahidiwa',
        'Delayed Deliveries': 'Uwasilishaji Uliochelewa',
        'Registered Assets': 'Mali Zilizosajiliwa',
        'Asset Book Value': 'Thamani ya Mali',
        'Maintenance Spend': 'Matumizi ya Matengenezo',
        'Work Orders': 'Kazi za Matengenezo',
        'Total Opportunities': 'Jumla ya Fursa',
        'Open Pipeline': 'Fursa Wazi',
        'Won Revenue': 'Mapato Yaliyoshindwa',
        'Conversion Rate': 'Kiwango cha Uongofu',
        'Total Audit Events': 'Jumla ya Matukio ya Ukaguzi',
        'Approvals Granted': 'Idhini Zilizotolewa',
        'Backup Snapshots': 'Nakala za Akiba',
        'Tax Authority': 'Mamlaka ya Kodi',
        'Gross POS Sales': 'Mauzo ya POS',
        'Withholding Provision': 'Kizuizi cha Kodi',
        'Operating Expenses': 'Matumizi ya Uendeshaji',
        'Net Cash After Tax': 'Fedha Halisi Baada ya Kodi',
        'Sales:': 'Mauzo:',
        'Profit:': 'Faida:',
        'Rev:': 'Mapato:',
        'Exp:': 'Matumizi:',
        'Val:': 'Thamani:',
        'Maint:': 'Matengenezo:',
        'By:': 'Na:',
        'Score': 'Alama',
        'Low Stock:': 'Hisa Chache:',
        'line(s)': 'vipengele',
        'ACTIVE': 'HAI',
        'IDLE': 'TULI',
      };
      const lg = {
        'Executive Board Report': 'Alipota yAbakulu',
        'Monthly Branch Report': 'Alipota yEtaba eyOmwezi',
        'Procurement Risk Report': 'Alipota yObuzibu bwOkugula',
        'Asset Utilization Report': 'Alipota yOkukozesa Ebyobugagga',
        'CRM Conversion Report': 'Alipota yOkukyusa Abakiyaala',
        'Compliance & Audit Report': 'Alipota yObugondera Nokwekenneenya',
        'Statutory Tax & Z-Report': 'Omusolo ne Z-Report',
        'Business': 'Bizinesi',
        'Generated': 'Ekoleddwa',
        'No line records recorded for this report pack yet.':
            'Tewali biwandiiko bya alipota eno nate.',
        'Consolidated Sales': 'Okutunda Kwonna',
        'Net Profit': 'Amagoba Agasigadde',
        'Health Score': 'Obubonero bwObulamu',
        'Compliance Score': 'Obubonero bwObugondera',
        'Active Branches': 'Amatabi Agakola',
        'Total Sales': 'Okutunda Kwonna',
        'Total Expenses': 'Ensasanya Yonna',
        'Stock Transfers': 'Okusindika Ebyamaguzi',
        'Total Requisitions': 'Okusaba Kwonna',
        'Open POs / PRs': 'PO / PR Eziggule',
        'Committed Spend': 'Ensasanya Etegekeddwa',
        'Delayed Deliveries': 'Okutuusa Okulwawo',
        'Registered Assets': 'Ebyobugagga Ebiwandiisiddwa',
        'Asset Book Value': 'Omuwendo gwEbyobugagga',
        'Maintenance Spend': 'Ensasanya yOkuddaabiriza',
        'Work Orders': 'Emirimu',
        'Total Opportunities': 'Emikisa Gyonna',
        'Open Pipeline': 'Emikisa Egiggule',
        'Won Revenue': 'Enyingiza Ewanguddwa',
        'Conversion Rate': 'Omutindo gwOkukyusa',
        'Total Audit Events': 'Ebikole byOkwekenneenya Byonna',
        'Approvals Granted': 'Okukkiriza Okuweereddwa',
        'Backup Snapshots': 'Okutereka',
        'Tax Authority': 'Ekitongole kyOmusolo',
        'Gross POS Sales': 'Okutunda kwa POS Kwonna',
        'Withholding Provision': 'Okusala Omusolo',
        'Operating Expenses': 'Ensasanya yOkuddukanya',
        'Net Cash After Tax': 'Ensiiimbi Ezisigadde Oluvannyuma lwOmusolo',
        'Sales:': 'Okutunda:',
        'Profit:': 'Amagoba:',
        'Rev:': 'Enyingiza:',
        'Exp:': 'Ensasanya:',
        'Val:': 'Omuwendo:',
        'Maint:': 'Okuddaabiriza:',
        'By:': 'Nga:',
        'Score': 'Obubonero',
        'Low Stock:': 'Ebyamaguzi Bitono:',
        'line(s)': 'olunyiriri',
        'ACTIVE': 'EKOLA',
        'IDLE': 'TEKOLA',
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
            'TMG ENTERPRISE — ${tr(doc.pack.title).toUpperCase()}',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          TmgText(
            '${tr('Business')}: ${doc.businessName} • ${tr('Generated')}: ${fmt.format(doc.generatedAt)}',
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.Divider(),
          ...doc.summaryKpis.entries.map(
            (e) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: TmgText(
                '${tr(e.key)}: ${e.value}',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Divider(),
          if (doc.rows.isEmpty)
            TmgText(
              tr('No line records recorded for this report pack yet.'),
              style: const pw.TextStyle(fontSize: 11),
            )
          else
            ...doc.rows.map(
              (r) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 5),
                child: TmgText(
                  '• ${r.label} | ${tr(r.metric1)} | ${tr(r.metric2)} | [${tr(r.status)}]',
                  style: const pw.TextStyle(fontSize: 11),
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

  static Uint8List buildReportExcelBytes(EnterpriseReportDocument doc) {
    final workbook = xl.Excel.createExcel();
    final defaultSheet = workbook.getDefaultSheet() ?? 'Sheet1';
    final kpiSheet = workbook['Summary KPIs'];
    if (defaultSheet != 'Summary KPIs') {
      workbook.delete(defaultSheet);
    }
    final fmt = DateFormat('dd MMM yyyy HH:mm');
    kpiSheet.appendRow([
      xl.TextCellValue('TMG ENTERPRISE - ${doc.pack.title.toUpperCase()}'),
    ]);
    kpiSheet.appendRow([
      xl.TextCellValue('Business'),
      xl.TextCellValue(doc.businessName),
      xl.TextCellValue('Generated'),
      xl.TextCellValue(fmt.format(doc.generatedAt)),
    ]);
    kpiSheet.appendRow([xl.TextCellValue('')]);
    kpiSheet.appendRow([
      xl.TextCellValue('Executive Metric'),
      xl.TextCellValue('Value'),
    ]);
    doc.summaryKpis.forEach((k, v) {
      kpiSheet.appendRow([xl.TextCellValue(k), xl.TextCellValue(v)]);
    });

    final rowsSheet = workbook['Line Items'];
    rowsSheet.appendRow([
      xl.TextCellValue('Item / Reference'),
      xl.TextCellValue('Metric 1'),
      xl.TextCellValue('Metric 2'),
      xl.TextCellValue('Status'),
    ]);
    for (final r in doc.rows) {
      rowsSheet.appendRow([
        xl.TextCellValue(r.label),
        xl.TextCellValue(r.metric1),
        xl.TextCellValue(r.metric2),
        xl.TextCellValue(r.status),
      ]);
    }
    final encoded = workbook.encode();
    return Uint8List.fromList(encoded ?? const <int>[]);
  }

  static Future<void> exportReportExcel(EnterpriseReportDocument doc) async {
    final bytes = buildReportExcelBytes(doc);
    final fileName = 'TMG_${doc.pack.name}_${doc.businessId}.xlsx';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            name: fileName,
          ),
        ],
        subject: 'TMG Enterprise ${doc.pack.title}',
      ),
    );
  }

  static String buildWhatsAppDailySummary(EnterpriseReportDocument doc) {
    final fmt = DateFormat('dd MMM yyyy, HH:mm');
    final buf = StringBuffer()
      ..writeln('*TMG ENTERPRISE - DAILY EXECUTIVE SUMMARY*')
      ..writeln('*Business:* ${doc.businessName}')
      ..writeln('*Report:* ${doc.pack.title}')
      ..writeln('*Generated:* ${fmt.format(doc.generatedAt)}')
      ..writeln('------------------------------------');
    doc.summaryKpis.forEach((k, v) {
      buf.writeln('- *$k:* $v');
    });
    if (doc.rows.isNotEmpty) {
      buf.writeln('------------------------------------');
      buf.writeln('*Top Highlights (${doc.rows.length} items):*');
      for (final r in doc.rows.take(5)) {
        buf.writeln('* ${r.label}: ${r.metric1} (${r.status})');
      }
    }
    buf.writeln('------------------------------------');
    buf.writeln(
      '_Sent via TMG Business Operating System v${AppReleaseConfig.installedVersion}_',
    );
    return buf.toString();
  }

  static Future<void> shareWhatsAppDailySummary(
    EnterpriseReportDocument doc, {
    String? phoneDigits,
  }) async {
    final text = buildWhatsAppDailySummary(doc);
    final cleanPhone = (phoneDigits ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    final encodedText = Uri.encodeComponent(text);
    final waUri = Uri.parse(
      cleanPhone.isEmpty
          ? 'https://wa.me?text=$encodedText'
          : 'https://wa.me/$cleanPhone?text=$encodedText',
    );
    if (await canLaunchUrl(waUri)) {
      final launched = await launchUrl(
        waUri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return;
    }
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'TMG Daily Executive Summary - ${doc.businessName}',
      ),
    );
  }
}
