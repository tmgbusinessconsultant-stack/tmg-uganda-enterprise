import '../../core/utils/currency_service.dart';

import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';

import 'pdf_unicode_theme_service.dart';

import 'package:printing/printing.dart';

import '../../core/constants/business_types.dart';
import '../../core/localization/language_governance_engine.dart';
import '../../core/localization/tmg_doc_labels.dart';
import '../../models/business_model.dart';
import '../../models/catalog_item_model.dart';
import '../../models/daily_record_model.dart';

import 'tmg_pdf_design.dart';

class ConsultingExportService {
  static String buildWhatsAppDailySummary({
    required BusinessModel business,
    required List<DailyRecordModel> records,
    List<CatalogItemModel> items = const [],
    SupportedLanguage language = SupportedLanguage.english,
  }) {
    final L = TmgConsultingLabels.of(language);
    final D = TmgDocLabels.of(language);
    final curr = business.currencyCode.trim().isEmpty
        ? 'UGX'
        : business.currencyCode.trim().toUpperCase();
    String money(double amount) => CurrencyService.format(amount, curr);
    final config = BusinessTypeConfig.configs[business.businessType]!;
    final totalSales = records.fold<double>(
      0,
      (sum, r) => sum + r.totalSalesUGX,
    );
    final totalExpenses = records.fold<double>(
      0,
      (sum, r) => sum + r.totalExpensesUGX,
    );
    final netProfit = totalSales - totalExpenses;
    final totalUnitsSold = items.fold<int>(0, (sum, i) => sum + i.unitsSold);
    final invValue = items.fold<double>(
      0,
      (sum, i) => sum + i.inventoryValueUGX,
    );
    final lowStockCount = items.where((i) => i.isLowStock).length;

    final buffer = StringBuffer();
    buffer.writeln('*${business.bossName.toUpperCase()} - ${L.dailySummary}*');
    buffer.writeln('${L.owner}: ${business.bossName} (${config.title})');
    buffer.writeln(
      '${D.date}: ${DateFormat('dd MMM yyyy').format(DateTime.now())}',
    );
    buffer.writeln('----------------------------------');
    buffer.writeln('${L.totalSales}: ${money(totalSales)}');
    buffer.writeln('${L.totalExpenses}: ${money(totalExpenses)}');
    buffer.writeln('*${L.netProfit}: ${money(netProfit)}*');
    if (items.isNotEmpty) {
      buffer.writeln('----------------------------------');
      buffer.writeln('${L.unitsSold}: $totalUnitsSold ${config.unitLabel}');
      buffer.writeln('${L.stockValue}: ${money(invValue)}');
      buffer.writeln('${L.lowStock}: $lowStockCount');
    }
    buffer.writeln('----------------------------------');
    for (final branch in business.branches) {
      final branchSales = records
          .where((r) => r.branchId == branch.id)
          .fold<double>(0, (sum, r) => sum + r.totalSalesUGX);
      buffer.writeln(
        '- ${branch.name} (${branch.openTime}-${branch.closeTime}): ${money(branchSales)}',
      );
    }
    buffer.writeln('----------------------------------');
    buffer.writeln(
      '${L.subscriptionBalance}: ${money(business.balanceRemainingUGX)} (${business.paymentStatusBadge})',
    );
    return buffer.toString();
  }

  static Future<void> exportConsultingPdf({
    required BusinessModel business,
    required List<DailyRecordModel> records,
    List<CatalogItemModel> items = const [],
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final L = TmgConsultingLabels.of(language);
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final pdf = pw.Document(theme: pdfTheme);
    final curr = business.currencyCode.trim().isEmpty
        ? 'UGX'
        : business.currencyCode.trim().toUpperCase();
    String money(double amount) => CurrencyService.format(amount, curr);
    final config = BusinessTypeConfig.configs[business.businessType]!;
    final totalSales = records.fold<double>(
      0,
      (sum, r) => sum + r.totalSalesUGX,
    );
    final totalExpenses = records.fold<double>(
      0,
      (sum, r) => sum + r.totalExpensesUGX,
    );
    final netProfit = totalSales - totalExpenses;
    final totalUnitsSold = items.fold<int>(0, (sum, i) => sum + i.unitsSold);
    final invValue = items.fold<double>(
      0,
      (sum, i) => sum + i.inventoryValueUGX,
    );

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                color: PdfColor.fromHex('#0F2942'),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    TmgText(
                      '${business.bossName.toUpperCase()} | TMG BUSINESS CONSULTING',
                      style: pw.TextStyle(
                        color: TmgPdfColors.onBrand,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    TmgText(
                      DateFormat('dd MMM yyyy').format(DateTime.now()),
                      style: const pw.TextStyle(
                        color: TmgPdfColors.onBrand,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
              TmgText(
                '${L.clientOwner}: ${business.bossName} (${business.phone})',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              TmgText('${L.businessSector}: ${config.title}'),
              TmgText('${L.kpis}: ${config.consultingKPIs.join(" | ")}'),
              pw.SizedBox(height: 16),
              TmgText(
                L.financialSummary,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              pw.Divider(),
              TmgText('${L.grossSales}: ${money(totalSales)}'),
              TmgText('${L.operatingExpenses}: ${money(totalExpenses)}'),
              TmgText(
                '${L.netProfit}: ${money(netProfit)}',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              if (items.isNotEmpty) ...[
                pw.SizedBox(height: 14),
                TmgText(
                  L.inventoryPerformance,
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                pw.Divider(),
                TmgText(
                  '${L.activeItems}: ${items.length} | ${L.unitsSold}: $totalUnitsSold ${config.unitLabel}',
                ),
                TmgText('${L.stockValuation}: ${money(invValue)}'),
                ...items
                    .take(8)
                    .map(
                      (it) => pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 2),
                        child: TmgText(
                          '| ${it.name}: ${it.stockQty} ${L.left} | ${it.unitsSold} ${L.sold} | ${L.sell}: ${money(it.sellingPriceUGX)} (${it.inventoryStatus})',
                          style: const pw.TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
              ],
              pw.SizedBox(height: 16),
              TmgText(
                L.branchBreakdown,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              pw.Divider(),
              ...business.branches.map((b) {
                final bSales = records
                    .where((r) => r.branchId == b.id)
                    .fold<double>(0, (s, r) => s + r.totalSalesUGX);
                return pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 4),
                  child: TmgText(
                    '${b.name} (${b.openTime} - ${b.closeTime}): ${money(bSales)}',
                  ),
                );
              }),
              pw.SizedBox(height: 20),
              TmgText(
                '${L.auditStatus}: ${business.paymentStatusBadge} | ${L.balanceRemaining}: ${money(business.balanceRemainingUGX)}',
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  static Future<void> exportConsultingExcel({
    required BusinessModel business,
    required List<DailyRecordModel> records,
    List<CatalogItemModel> items = const [],
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final L = TmgConsultingLabels.of(language);
    final D = TmgDocLabels.of(language);
    final excel = Excel.createExcel();
    final sheet = excel['TMG_Audit_Data'];
    excel.delete('Sheet1');

    sheet.appendRow([
      TextCellValue(D.date),
      TextCellValue(L.branchId),
      TextCellValue(L.worker),
      TextCellValue('${L.sales} (${business.currencyCode})'),
      TextCellValue('${L.expenses} (${business.currencyCode})'),
      TextCellValue('${L.netProfit} (${business.currencyCode})'),
      TextCellValue(L.dayStatus),
      TextCellValue(L.closedReason),
    ]);

    for (final r in records) {
      sheet.appendRow([
        TextCellValue(DateFormat('yyyy-MM-dd HH:mm').format(r.date)),
        TextCellValue(r.branchId),
        TextCellValue(r.recordedByWorkerName),
        DoubleCellValue(r.totalSalesUGX),
        DoubleCellValue(r.totalExpensesUGX),
        DoubleCellValue(r.netProfitUGX),
        TextCellValue(r.computedStatus.name),
        TextCellValue(r.closedReason ?? '-'),
      ]);
    }

    if (items.isNotEmpty) {
      final invSheet = excel['TMG_Inventory_POS'];
      invSheet.appendRow([
        TextCellValue(L.itemName),
        TextCellValue(L.barcode),
        TextCellValue(L.branchId),
        TextCellValue('${L.costPrice} (${business.currencyCode})'),
        TextCellValue('${L.sellingPrice} (${business.currencyCode})'),
        TextCellValue(L.stockRemaining),
        TextCellValue(L.unitsSold),
        TextCellValue('${L.inventoryValue} (${business.currencyCode})'),
        TextCellValue(D.status),
      ]);

      for (final it in items) {
        invSheet.appendRow([
          TextCellValue(it.name),
          TextCellValue(it.barcode ?? '-'),
          TextCellValue(it.branchId),
          DoubleCellValue(it.costPriceUGX),
          DoubleCellValue(it.sellingPriceUGX),
          IntCellValue(it.stockQty),
          IntCellValue(it.unitsSold),
          DoubleCellValue(it.inventoryValueUGX),
          TextCellValue(it.inventoryStatus),
        ]);
      }
    }

    final bytes = excel.save();
    if (bytes != null) {
      await Printing.sharePdf(
        bytes: Uint8List.fromList(bytes),
        filename:
            'TMG_Uganda_Consulting_${DateFormat('yyyyMMdd').format(DateTime.now())}.xlsx',
      );
    }
  }
}
