import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';
import 'package:printing/printing.dart';

import '../../core/localization/language_governance_engine.dart';
import '../../core/utils/currency_service.dart';
import '../customers/crm_pipeline_engine.dart';
import '../exports/pdf_font_service.dart';
import '../offline/tmg_store.dart';
import '../procurement/procurement_engine.dart';
import 'multi_branch_command_engine.dart';

enum ForecastScenario {
  bestCase(
    'Best Case',
    '+18% Revenue Growth • -4% Cost Efficiency',
    1.18,
    0.96,
    0.45,
  ),
  baseCase('Base Case', 'Current Run-Rate Trajectory', 1.00, 1.00, 0.28),
  worstCase(
    'Worst Case',
    '-15% Demand Contraction • +8% Cost Inflation',
    0.85,
    1.08,
    0.12,
  );

  final String label;
  final String subtitle;
  final double revenueMultiplier;
  final double expenseMultiplier;
  final double pipelineConversionWeight;
  const ForecastScenario(
    this.label,
    this.subtitle,
    this.revenueMultiplier,
    this.expenseMultiplier,
    this.pipelineConversionWeight,
  );
}

class HorizonProjection {
  final int days;
  final double projectedRevenue;
  final double projectedExpenses;
  final double projectedNetCashflow;
  final double projectedEndingCash;
  final double projectedProcurementDemand;

  const HorizonProjection({
    required this.days,
    required this.projectedRevenue,
    required this.projectedExpenses,
    required this.projectedNetCashflow,
    required this.projectedEndingCash,
    required this.projectedProcurementDemand,
  });
}

class InventoryRunwayItem {
  final String itemName;
  final int currentStock;
  final int reorderLevel;
  final int estimatedDaysRemaining;
  final bool highRisk;

  const InventoryRunwayItem({
    required this.itemName,
    required this.currentStock,
    required this.reorderLevel,
    required this.estimatedDaysRemaining,
    required this.highRisk,
  });
}

class ForecastEarlyWarning {
  final String code;
  final String severity;
  final String title;
  final String detail;

  const ForecastEarlyWarning({
    required this.code,
    required this.severity,
    required this.title,
    required this.detail,
  });
}

class EnterpriseForecastReport {
  final String businessId;
  final String businessName;
  final String currencyCode;
  final ForecastScenario scenario;
  final DateTime generatedAt;
  final int estimatedCashRunwayDays;
  final List<HorizonProjection> horizons;
  final List<InventoryRunwayItem> inventoryRunway;
  final List<ForecastEarlyWarning> warnings;

  const EnterpriseForecastReport({
    required this.businessId,
    required this.businessName,
    required this.currencyCode,
    required this.scenario,
    required this.generatedAt,
    required this.estimatedCashRunwayDays,
    required this.horizons,
    required this.inventoryRunway,
    required this.warnings,
  });
}

class EnterpriseForecastingEngine {
  static EnterpriseForecastReport buildForecast({
    required TmgStore store,
    ForecastScenario scenario = ForecastScenario.baseCase,
  }) {
    final biz = store.activeBusiness;
    final curr = biz.currencyCode;
    final now = DateTime.now();

    final matrix = MultiBranchCommandEngine.buildBranchMatrix(store);
    final prs = ProcurementEngine.requisitionsForBusiness(biz.id);
    final leads = CrmPipelineEngine.opportunitiesForBusiness(biz.id);

    final baselineSales = matrix.fold<double>(0, (s, b) => s + b.totalSales);
    final baselineExpenses = matrix.fold<double>(
      0,
      (s, b) => s + b.totalExpenses,
    );
    final openPipeline = leads
        .where((l) => !l.isWon && l.stage != CrmLeadStage.lost)
        .fold<double>(0, (s, l) => s + l.estimatedValue);
    final openProcurement = prs
        .where(
          (p) =>
              p.stage != ProcurementStage.invoicedAndPaid &&
              p.stage != ProcurementStage.rejected,
        )
        .fold<double>(0, (s, p) => s + p.totalAmount);

    final effectiveMonthlyRev = baselineSales > 0 ? baselineSales : 15000000.0;
    final effectiveMonthlyExp = baselineExpenses > 0
        ? baselineExpenses
        : 9500000.0;
    final startingCash = (effectiveMonthlyRev - effectiveMonthlyExp).clamp(
      2500000.0,
      double.infinity,
    );

    final dailyRevBase = effectiveMonthlyRev / 30.0;
    final dailyExpBase = effectiveMonthlyExp / 30.0;

    final horizons = <HorizonProjection>[];
    for (final days in const [30, 60, 90]) {
      final horizonFactor = days / 30.0;
      final pipelineLift =
          openPipeline *
          scenario.pipelineConversionWeight *
          (horizonFactor / 3.0);
      final rev =
          (dailyRevBase * days * scenario.revenueMultiplier) + pipelineLift;
      final exp =
          (dailyExpBase * days * scenario.expenseMultiplier) +
          (openProcurement * 0.35 * horizonFactor);
      final net = rev - exp;
      final endingCash = startingCash + net;
      final procDemand = (exp * 0.42) + (openProcurement * 0.5);

      horizons.add(
        HorizonProjection(
          days: days,
          projectedRevenue: rev,
          projectedExpenses: exp,
          projectedNetCashflow: net,
          projectedEndingCash: endingCash,
          projectedProcurementDemand: procDemand,
        ),
      );
    }

    final branchId = biz.branches.isNotEmpty ? biz.branches.first.id : 'main';
    final items = store.itemsForBranch(branchId);
    final runwayList = <InventoryRunwayItem>[];
    for (final item in items.take(8)) {
      final dailyBurn = (item.reorderLevel / 7.0).clamp(1.0, 50.0);
      final daysLeft = (item.stockQty / dailyBurn).floor();
      runwayList.add(
        InventoryRunwayItem(
          itemName: item.name,
          currentStock: item.stockQty,
          reorderLevel: item.reorderLevel,
          estimatedDaysRemaining: daysLeft,
          highRisk: daysLeft <= 14 || item.isLowStock,
        ),
      );
    }

    final thirtyDay = horizons.first;
    final monthlyBurn = thirtyDay.projectedNetCashflow < 0
        ? thirtyDay.projectedNetCashflow.abs()
        : (dailyExpBase * 30 * scenario.expenseMultiplier);
    final cashRunwayDays = monthlyBurn > 0
        ? ((startingCash / monthlyBurn) * 30).round().clamp(1, 365)
        : 180;

    final warnings = <ForecastEarlyWarning>[];
    if (cashRunwayDays < 60 || thirtyDay.projectedNetCashflow < 0) {
      warnings.add(
        ForecastEarlyWarning(
          code: 'CASH_RUNWAY_LOW',
          severity: 'CRITICAL',
          title: 'Cash Runway Alert ($cashRunwayDays Days)',
          detail:
              'Under ${scenario.label}, projected 30-day net cashflow is ${CurrencyService.format(thirtyDay.projectedNetCashflow, curr)}. Tighten discretionary spend and accelerate AR collections.',
        ),
      );
    }

    final highRiskSkus = runwayList.where((r) => r.highRisk).length;
    if (highRiskSkus > 0) {
      warnings.add(
        ForecastEarlyWarning(
          code: 'STOCKOUT_PROBABILITY_HIGH',
          severity: 'WARNING',
          title: 'High-Probability Stockout ($highRiskSkus SKU(s) <= 14 Days)',
          detail:
              '$highRiskSkus inventory item(s) face stock depletion within 14 days at current sales velocity.',
        ),
      );
    }

    final marginPct = thirtyDay.projectedRevenue > 0
        ? (thirtyDay.projectedNetCashflow / thirtyDay.projectedRevenue) * 100
        : 0.0;
    if (marginPct < 12.0) {
      warnings.add(
        ForecastEarlyWarning(
          code: 'MARGIN_COMPRESSION',
          severity: 'WARNING',
          title:
              'Operating Margin Compression (${marginPct.toStringAsFixed(1)}%)',
          detail: 'Projected operating margin is below the 12.0% enterprise target threshold.',
        ),
      );
    }

    if (warnings.isEmpty) {
      warnings.add(
        ForecastEarlyWarning(
          code: 'GROWTH_TRAJECTORY_HEALTHY',
          severity: 'INFO',
          title: 'Healthy 90-Day Cash & Margin Trajectory',
          detail:
              'Projected 90-day ending cash reaches ${CurrencyService.format(horizons.last.projectedEndingCash, curr)} with strong runway ($cashRunwayDays days).',
        ),
      );
    }

    return EnterpriseForecastReport(
      businessId: biz.id,
      businessName: biz.businessName.trim().isNotEmpty
          ? biz.businessName.trim()
          : biz.bossName,
      currencyCode: curr,
      scenario: scenario,
      generatedAt: now,
      estimatedCashRunwayDays: cashRunwayDays,
      horizons: horizons,
      inventoryRunway: runwayList,
      warnings: warnings,
    );
  }

  static Future<void> exportForecastPdf(EnterpriseForecastReport report) async {
    final lang = LanguageGovernancePolicyStore.defaultLanguageForBusiness(
      report.businessId,
    );
    String tr(String s) {
      const ar = {
        '30 / 60 / 90-DAY PREDICTIVE FORECAST': 'توقعات 30 / 60 / 90 يوماً',
        'Business': 'النشاط التجاري',
        'Scenario': 'السيناريو',
        'Generated': 'تم الإنشاء',
        'Best Case': 'أفضل حالة',
        'Base Case': 'الحالة الأساسية',
        'Worst Case': 'أسوأ حالة',
        'Estimated Cash Runway': 'مدة السيولة النقدية المقدرة',
        'Days': 'أيام',
        'Day Horizon': 'أفق يوم',
        'Revenue': 'الإيرادات',
        'Expenses': 'المصروفات',
        'Net Cashflow': 'صافي التدفق النقدي',
        'Ending Cash': 'النقد الختامي',
        'EXECUTIVE EARLY-WARNING ALERTS': 'تنبيهات الإنذار المبكر',
        'CRITICAL': 'حرج',
        'WARNING': 'تحذير',
        'INFO': 'معلومات',
        'Cash Runway Alert': 'تنبيه السيولة النقدية',
        'High-Probability Stockout': 'احتمال عالٍ لنفاد المخزون',
        'Operating Margin Compression': 'انخفاض هامش التشغيل',
        'Healthy 90-Day Cash & Margin Trajectory':
            'مسار نقدي وهامش صحي لمدة 90 يوماً',
        'Under': 'في ظل',
        'projected 30-day net cashflow is':
            'صافي التدفق النقدي المتوقع لمدة 30 يوماً هو',
        'Tighten discretionary spend and accelerate AR collections.':
            'قلل الإنفاق التقديري وسرع تحصيل الذمم.',
        'inventory item(s) face stock depletion within 14 days at current sales velocity.':
            'عنصر مخزون يواجه النفاد خلال 14 يوماً.',
        'Projected operating margin is below the 12.0% enterprise target threshold.':
            'هامش التشغيل المتوقع أقل من عتبة 12.0%.',
        'Projected 90-day ending cash reaches':
            'يصل النقد الختامي المتوقع لمدة 90 يوماً إلى',
        'with strong runway': 'مع سيولة قوية',
        'days': 'أيام',
      };
      const sw = {
        '30 / 60 / 90-DAY PREDICTIVE FORECAST': 'UTABIRI WA SIKU 30 / 60 / 90',
        'Business': 'Biashara',
        'Scenario': 'Hali',
        'Generated': 'Imetengenezwa',
        'Best Case': 'Hali Bora',
        'Base Case': 'Hali ya Msingi',
        'Worst Case': 'Hali Mbaya',
        'Estimated Cash Runway': 'Muda wa Fedha Unaokadiriwa',
        'Days': 'Siku',
        'Day Horizon': 'Muda wa Siku',
        'Revenue': 'Mapato',
        'Expenses': 'Matumizi',
        'Net Cashflow': 'Mtiririko Halisi wa Fedha',
        'Ending Cash': 'Fedha ya Mwisho',
        'EXECUTIVE EARLY-WARNING ALERTS': 'TAHADHARI ZA MAPEMA',
        'CRITICAL': 'MUHIMU',
        'WARNING': 'ONYO',
        'INFO': 'TAARIFA',
        'Cash Runway Alert': 'Tahadhari ya Fedha',
        'High-Probability Stockout': 'Uwezekano Mkubwa wa Kuisha Hisa',
        'Operating Margin Compression': 'Kupungua kwa Faida ya Uendeshaji',
        'Healthy 90-Day Cash & Margin Trajectory':
            'Mwelekeo Mzuri wa Fedha wa Siku 90',
        'Under': 'Chini ya',
        'projected 30-day net cashflow is':
            'mtiririko halisi wa fedha wa siku 30 unaokadiriwa ni',
        'Tighten discretionary spend and accelerate AR collections.':
            'Punguza matumizi na harakisha ukusanyaji wa madeni.',
        'inventory item(s) face stock depletion within 14 days at current sales velocity.':
            'vipengele vya hisa vitakwisha ndani ya siku 14.',
        'Projected operating margin is below the 12.0% enterprise target threshold.':
            'Faida ya uendeshaji iko chini ya 12.0%.',
        'Projected 90-day ending cash reaches':
            'Fedha ya mwisho ya siku 90 inafikia',
        'with strong runway': 'na muda mzuri',
        'days': 'siku',
      };
      const lg = {
        '30 / 60 / 90-DAY PREDICTIVE FORECAST':
            'OKULAGULA KWENNAKU 30 / 60 / 90',
        'Business': 'Bizinesi',
        'Scenario': 'Embeera',
        'Generated': 'Ekoleddwa',
        'Best Case': 'Ekirungi Ennyo',
        'Base Case': 'Ekyabulijjo',
        'Worst Case': 'Ekibi Ennyo',
        'Estimated Cash Runway': 'Obuwangaazi bwEnsiiimbi',
        'Days': 'Ennaku',
        'Day Horizon': 'Ennaku',
        'Revenue': 'Enyingiza',
        'Expenses': 'Ensasanya',
        'Net Cashflow': 'Ensiiimbi Ezisigadde',
        'Ending Cash': 'Ensiiimbi Ezisembayo',
        'EXECUTIVE EARLY-WARNING ALERTS': 'OKULABULA KWABAKULU',
        'CRITICAL': 'OBUZIBU',
        'WARNING': 'OKULABULA',
        'INFO': 'AMAWULIRE',
        'Cash Runway Alert': 'Okulabula kwEnsiiimbi',
        'High-Probability Stockout': 'Ebyamaguzi Binaaweerawo',
        'Operating Margin Compression': 'Amagoba Gakendeera',
        'Healthy 90-Day Cash & Margin Trajectory':
            'Ensiiimbi Namagoba Birungi mu Nnaku 90',
        'Under': 'Wansi wa',
        'projected 30-day net cashflow is':
            'ensiiimbi ezisuubirwa mu nnaku 30 ze',
        'Tighten discretionary spend and accelerate AR collections.':
            'Kendeza ensasanya era oyanguye okusolooza ensiiimbi.',
        'inventory item(s) face stock depletion within 14 days at current sales velocity.':
            'ebyamaguzi binaaweerawo mu nnaku 14 ku mutindo gwokutunda.',
        'Projected operating margin is below the 12.0% enterprise target threshold.':
            'Amagoba agasuubirwa gali wansi wa 12.0%.',
        'Projected 90-day ending cash reaches':
            'Ensiiimbi ezisembayo mu nnaku 90 zituuka ku',
        'with strong runway': 'nobuwaangaazi obulungi',
        'days': 'ennaku',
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
    final curr = report.currencyCode;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          TmgText(
            'TMG ENTERPRISE — ${tr('30 / 60 / 90-DAY PREDICTIVE FORECAST')}',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          TmgText(
            '${tr('Business')}: ${report.businessName} • ${tr('Scenario')}: ${tr(report.scenario.label)} • ${tr('Generated')}: ${fmt.format(report.generatedAt)}',
            style: const pw.TextStyle(fontSize: 11),
          ),
          TmgText(
            '${tr('Estimated Cash Runway')}: ${report.estimatedCashRunwayDays} ${tr('Days')}',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.Divider(),
          ...report.horizons.map(
            (h) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: TmgText(
                '${h.days}-${tr('Day Horizon')}: ${tr('Revenue')} ${CurrencyService.format(h.projectedRevenue, curr)} | ${tr('Expenses')} ${CurrencyService.format(h.projectedExpenses, curr)} | ${tr('Net Cashflow')} ${CurrencyService.format(h.projectedNetCashflow, curr)} | ${tr('Ending Cash')} ${CurrencyService.format(h.projectedEndingCash, curr)}',
                style: const pw.TextStyle(fontSize: 11),
              ),
            ),
          ),
          pw.Divider(),
          TmgText(
            tr('EXECUTIVE EARLY-WARNING ALERTS'),
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          ...report.warnings.map(
            (w) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 5),
              child: TmgText(
                '• [${tr(w.severity)}] ${tr(w.title)}: ${tr(w.detail)}',
                style: const pw.TextStyle(fontSize: 11),
              ),
            ),
          ),
        ],
      ),
    );
    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: 'TMG_Forecast_${report.scenario.name}_${report.businessId}.pdf',
    );
  }
}
