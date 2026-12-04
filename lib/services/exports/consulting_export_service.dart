import '../../core/utils/currency_service.dart';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'pdf_unicode_theme_service.dart';
import 'package:printing/printing.dart';
import '../../core/constants/business_types.dart';
import '../../models/business_model.dart';
import '../../models/catalog_item_model.dart';
import '../../models/daily_record_model.dart';

class ConsultingExportService {
  static String buildWhatsAppDailySummary({
    required BusinessModel business,
    required List<DailyRecordModel> records,
    List<CatalogItemModel> items = const [],
  }) {
    final curr = business.currencyCode.trim().isEmpty ? 'UGX' : business.currencyCode.trim().toUpperCase();
    String money(double amount) => CurrencyService.format(amount, curr);
    final config = BusinessTypeConfig.configs[business.businessType]!;
    final totalSales = records.fold<double>(0, (sum, r) => sum + r.totalSalesUGX);
    final totalExpenses = records.fold<double>(0, (sum, r) => sum + r.totalExpensesUGX);
    final netProfit = totalSales - totalExpenses;
    final totalUnitsSold = items.fold<int>(0, (sum, i) => sum + i.unitsSold);
    final invValue = items.fold<double>(0, (sum, i) => sum + i.inventoryValueUGX);
    final lowStockCount = items.where((i) => i.isLowStock).length;

    final buffer = StringBuffer();
    buffer.writeln('*${business.bossName.toUpperCase()} - DAILY EXECUTIVE SUMMARY*');
    buffer.writeln('Owner: ${business.bossName} (${config.title})');
    buffer.writeln('Date: ${DateFormat('dd MMM yyyy').format(DateTime.now())}');
    buffer.writeln('----------------------------------');
    buffer.writeln('Total Sales: ${money(totalSales)}');
    buffer.writeln('Total Expenses: ${money(totalExpenses)}');
    buffer.writeln('*Net Profit: ${money(netProfit)}*');
    if (items.isNotEmpty) {
      buffer.writeln('----------------------------------');
      buffer.writeln('POS Units Sold: $totalUnitsSold ${config.unitLabel}');
      buffer.writeln('Stock Value: ${money(invValue)}');
      buffer.writeln('Low/Out of Stock Items: $lowStockCount');
    }
    buffer.writeln('----------------------------------');
    for (final branch in business.branches) {
      final branchSales = records
          .where((r) => r.branchId == branch.id)
          .fold<double>(0, (sum, r) => sum + r.totalSalesUGX);
      buffer.writeln('- ${branch.name} (${branch.openTime}-${branch.closeTime}): ${money(branchSales)}');
    }
    buffer.writeln('----------------------------------');
    buffer.writeln('TMG Subscription Balance: ${money(business.balanceRemainingUGX)} (${business.paymentStatusBadge})');
    return buffer.toString();
  }

  static Future<void> exportConsultingPdf({
    required BusinessModel business,
    required List<DailyRecordModel> records,
    List<CatalogItemModel> items = const [],
  }) async {
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final pdf = pw.Document(theme: pdfTheme);
    final curr = business.currencyCode.trim().isEmpty ? 'UGX' : business.currencyCode.trim().toUpperCase();
    String money(double amount) => CurrencyService.format(amount, curr);
    final config = BusinessTypeConfig.configs[business.businessType]!;
    final totalSales = records.fold<double>(0, (sum, r) => sum + r.totalSalesUGX);
    final totalExpenses = records.fold<double>(0, (sum, r) => sum + r.totalExpensesUGX);
    final netProfit = totalSales - totalExpenses;
    final totalUnitsSold = items.fold<int>(0, (sum, i) => sum + i.unitsSold);
    final invValue = items.fold<double>(0, (sum, i) => sum + i.inventoryValueUGX);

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
                    pw.Text('${business.bossName.toUpperCase()} | TMG BUSINESS CONSULTING',
                        style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 14)),
                    pw.Text(DateFormat('dd MMM yyyy').format(DateTime.now()),
                        style: const pw.TextStyle(color: PdfColors.white, fontSize: 11)),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
              pw.Text('Client / Owner: ${business.bossName} (${business.phone})', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Text('Business Sector: ${config.title}'),
              pw.Text('Consulting KPIs Tracked: ${config.consultingKPIs.join(" | ")}'),
              pw.SizedBox(height: 16),
              pw.Text('FINANCIAL PERFORMANCE SUMMARY', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)),
              pw.Divider(),
              pw.Text('Total Gross Sales: ${money(totalSales)}'),
              pw.Text('Total Operating Expenses: ${money(totalExpenses)}'),
              pw.Text('Net Profit: ${money(netProfit)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)),
              if (items.isNotEmpty) ...[
                pw.SizedBox(height: 14),
                pw.Text('INVENTORY & POS PERFORMANCE', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)),
                pw.Divider(),
                pw.Text('Active Catalog Items: ${items.length} | Total Units Sold: $totalUnitsSold ${config.unitLabel}'),
                pw.Text('Current Stock Valuation: ${money(invValue)}'),
                ...items.take(8).map((it) => pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2),
                      child: pw.Text(
                        '| ${it.name}: ${it.stockQty} left | ${it.unitsSold} sold | Sell: ${money(it.sellingPriceUGX)} (${it.inventoryStatus})',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    )),
              ],
              pw.SizedBox(height: 16),
              pw.Text('BRANCH BREAKDOWN & HOURS', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)),
              pw.Divider(),
              ...business.branches.map((b) {
                final bSales = records.where((r) => r.branchId == b.id).fold<double>(0, (s, r) => s + r.totalSalesUGX);
                return pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 4),
                  child: pw.Text('${b.name} (${b.openTime} - ${b.closeTime}): ${money(bSales)}'),
                );
              }),
              pw.SizedBox(height: 20),
              pw.Text('Audit Status: ${business.paymentStatusBadge} | Balance Remaining: ${money(business.balanceRemainingUGX)}'),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => pdf.save());
  }

  static Future<void> exportConsultingExcel({
    required BusinessModel business,
    required List<DailyRecordModel> records,
    List<CatalogItemModel> items = const [],
  }) async {
    final excel = Excel.createExcel();
    final sheet = excel['TMG_Audit_Data'];
    excel.delete('Sheet1');

    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Branch ID'),
      TextCellValue('Worker'),
      TextCellValue('Sales (${business.currencyCode})'),
      TextCellValue('Expenses (${business.currencyCode})'),
      TextCellValue('Net Profit (${business.currencyCode})'),
      TextCellValue('Day Status'),
      TextCellValue('Closed Reason'),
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
        TextCellValue('Item Name'),
        TextCellValue('Barcode'),
        TextCellValue('Branch ID'),
        TextCellValue('Cost Price (${business.currencyCode})'),
        TextCellValue('Selling Price (${business.currencyCode})'),
        TextCellValue('Stock Remaining'),
        TextCellValue('Units Sold'),
        TextCellValue('Inventory Value (${business.currencyCode})'),
        TextCellValue('Status'),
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
        filename: 'TMG_Uganda_Consulting_${DateFormat('yyyyMMdd').format(DateTime.now())}.xlsx',
      );
    }
  }
}




