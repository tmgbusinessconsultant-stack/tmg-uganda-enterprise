import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'pdf_unicode_theme_service.dart';
import 'package:printing/printing.dart';
import '../../core/constants/business_types.dart';
import '../../models/business_model.dart';
import '../../models/pos_receipt_model.dart';

class ReceiptPrintService {
  static String formatAmount(double amount, {bool isGlobal = false}) {
    if (isGlobal) {
      return NumberFormat.currency(locale: 'en_US', symbol: r'$', decimalDigits: 2).format(amount);
    }
    return '${NumberFormat('#,##0', 'en_US').format(amount)} UGX';
  }

  static String buildWhatsAppReceiptText({
    required BusinessModel business,
    required PosReceiptModel receipt,
    bool isGlobal = false,
  }) {
    final buf = StringBuffer();
    buf.writeln(business.isPersonal ? '*PERSONAL STATEMENT - ${business.bossName.toUpperCase()}*' : '*BUSINESS RECEIPT - ${business.bossName.toUpperCase()} (${receipt.branchName})*');
    buf.writeln('Receipt #: ${receipt.receiptNumber}');
    buf.writeln('Date: ${DateFormat('dd MMM yyyy HH:mm').format(receipt.createdAt)}');
    buf.writeln('Cashier: ${receipt.cashierName}');
    buf.writeln('Customer: ${receipt.customerName}${receipt.customerPhone != null && receipt.customerPhone!.isNotEmpty ? " (${receipt.customerPhone})" : ""}');
    buf.writeln('----------------------------------');
    for (final line in receipt.items) {
      buf.writeln('${line.quantity}x ${line.name} @ ${formatAmount(line.unitPriceUGX, isGlobal: isGlobal)} = ${formatAmount(line.lineTotalUGX, isGlobal: isGlobal)}');
      if (line.batchNumber != null && line.batchNumber!.isNotEmpty) {
        buf.writeln('   Batch: ${line.batchNumber}');
      }
    }
    buf.writeln('----------------------------------');
    buf.writeln('Subtotal: ${formatAmount(receipt.subtotalUGX, isGlobal: isGlobal)}');
    if (receipt.discountUGX > 0) {
      buf.writeln('Discount (${receipt.discountLabel ?? "Promo"}): -${formatAmount(receipt.discountUGX, isGlobal: isGlobal)}');
    }
    buf.writeln('*TOTAL PAID: ${formatAmount(receipt.finalTotalUGX, isGlobal: isGlobal)}*');
    buf.writeln('Payment Method: ${receipt.paymentMethod.displayNameFor(isGlobal: isGlobal)}');
    if (receipt.isCreditSale) {
      buf.writeln('STATUS: CREDIT / PAY LATER DUE');
    }
    buf.writeln('----------------------------------');
    buf.writeln(_sectorFooter(business.businessType));
    return buf.toString();
  }

  static Future<Uint8List> buildReceiptPdfBytes({
    required BusinessModel business,
    required PosReceiptModel receipt,
    bool isGlobal = false,
  }) async {
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final pdf = pw.Document(theme: pdfTheme);
    final config = BusinessTypeConfig.configs[business.businessType]!;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(10),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  business.isPersonal ? 'PERSONAL STATEMENT - ${business.bossName.toUpperCase()}' : 'BUSINESS RECEIPT - ${business.bossName.toUpperCase()}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
                ),
              ),
              pw.Center(
                child: pw.Text(business.isPersonal ? 'My Wallet (Personal Ledger)' : receipt.branchName, style: const pw.TextStyle(fontSize: 9)),
              ),
              pw.Center(
                child: pw.Text('${config.title} | ${business.phone}', style: const pw.TextStyle(fontSize: 8)),
              ),
              pw.Divider(),
              pw.Text('Receipt: ${receipt.receiptNumber}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
              pw.Text('Date: ${DateFormat('dd MMM yyyy HH:mm').format(receipt.createdAt)}', style: const pw.TextStyle(fontSize: 8)),
              pw.Text('Served By: ${receipt.cashierName}', style: const pw.TextStyle(fontSize: 8)),
              pw.Text(
                'Customer: ${receipt.customerName}${receipt.customerPhone != null && receipt.customerPhone!.isNotEmpty ? " (${receipt.customerPhone})" : ""}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Divider(),
              ...receipt.items.map((line) => pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Expanded(
                              child: pw.Text('${line.quantity}x ${line.name}', style: const pw.TextStyle(fontSize: 9)),
                            ),
                            pw.Text(formatAmount(line.lineTotalUGX, isGlobal: isGlobal), style: const pw.TextStyle(fontSize: 9)),
                          ],
                        ),
                        if (line.batchNumber != null && line.batchNumber!.isNotEmpty)
                          pw.Text('  Batch: ${line.batchNumber}', style: const pw.TextStyle(fontSize: 7)),
                      ],
                    ),
                  )),
              pw.Divider(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Subtotal:', style: const pw.TextStyle(fontSize: 9)),
                  pw.Text(formatAmount(receipt.subtotalUGX, isGlobal: isGlobal), style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
              if (receipt.discountUGX > 0)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Discount (${receipt.discountLabel ?? "Off"}):', style: const pw.TextStyle(fontSize: 9)),
                    pw.Text('-${formatAmount(receipt.discountUGX, isGlobal: isGlobal)}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
              pw.SizedBox(height: 3),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('TOTAL:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                  pw.Text(formatAmount(receipt.finalTotalUGX, isGlobal: isGlobal), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                ],
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                'Payment: ${receipt.paymentMethod.displayNameFor(isGlobal: isGlobal)}${receipt.isCreditSale ? " (BALANCE DUE)" : " (PAID)"}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              ),
              pw.Divider(),
              pw.Center(
                child: pw.Text(
                  _sectorFooter(business.businessType),
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ),
              pw.Center(
                child: pw.Text('TMG Business Suite \u2022 by TMG Business Consulting', style: const pw.TextStyle(fontSize: 7)),
              ),
            ],
          );
        },
      ),
    );
    return pdf.save();
  }

  static Future<void> printReceiptPdf({
    required BusinessModel business,
    required PosReceiptModel receipt,
    bool isGlobal = false,
  }) async {
    final bytes = await buildReceiptPdfBytes(business: business, receipt: receipt, isGlobal: isGlobal);
    await Printing.layoutPdf(
      name: 'Receipt_${receipt.receiptNumber}',
      onLayout: (PdfPageFormat format) async => bytes,
    );
  }

  static Future<void> shareReceiptPdf({
    required BusinessModel business,
    required PosReceiptModel receipt,
    bool isGlobal = false,
  }) async {
    final bytes = await buildReceiptPdfBytes(business: business, receipt: receipt, isGlobal: isGlobal);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Receipt_${receipt.receiptNumber}.pdf',
    );
  }

  /// Normalizes Uganda (+256 / 07...) and International E.164 phone numbers for wa.me links.
  static String? normalizeUgandaWhatsAppDigits(String? phone) {
    if (phone == null) return null;
    final trimmed = phone.trim();
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('256') && digits.length >= 12) return digits;
    if (digits.startsWith('0') && digits.length == 10) return '256${digits.substring(1)}';
    if (digits.length == 9 && digits.startsWith('7')) return '256$digits';
    if (trimmed.startsWith('+') && digits.length >= 10 && digits.length <= 15) return digits;
    return null;
  }

  static String _sectorFooter(BusinessType type) {
    switch (type) {
      case BusinessType.pharmacy:
        return 'Keep all medicines out of reach of children. Wishing you quick recovery!';
      case BusinessType.restaurant:
        return 'Thank you for dining with us! Come again soon.';
      case BusinessType.hardware:
        return 'Goods checked in good condition. Thank you for building with us!';
      case BusinessType.service:
        return 'Thank you for choosing our service! Book your next session anytime.';
      default:
        return 'Thank you for shopping with us! Goods once sold are subject to store policy.';
    }
  }
}

