import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/constants/business_types.dart';
import '../../models/business_model.dart';
import '../../models/pos_receipt_model.dart';

class ReceiptPrintService {
  static String buildWhatsAppReceiptText({
    required BusinessModel business,
    required PosReceiptModel receipt,
  }) {
    final fmt = NumberFormat('#,##0', 'en_US');
    final buf = StringBuffer();
    buf.writeln('*${business.bossName.toUpperCase()} - ${receipt.branchName}*');
    buf.writeln('Receipt #: ${receipt.receiptNumber}');
    buf.writeln('Date: ${DateFormat('dd MMM yyyy HH:mm').format(receipt.createdAt)}');
    buf.writeln('Cashier: ${receipt.cashierName}');
    buf.writeln('Customer: ${receipt.customerName}${receipt.customerPhone != null && receipt.customerPhone!.isNotEmpty ? " (${receipt.customerPhone})" : ""}');
    buf.writeln('----------------------------------');
    for (final line in receipt.items) {
      buf.writeln('${line.quantity}x ${line.name} @ ${fmt.format(line.unitPriceUGX)} = ${fmt.format(line.lineTotalUGX)} UGX');
      if (line.batchNumber != null && line.batchNumber!.isNotEmpty) {
        buf.writeln('   Batch: ${line.batchNumber}');
      }
    }
    buf.writeln('----------------------------------');
    buf.writeln('Subtotal: ${fmt.format(receipt.subtotalUGX)} UGX');
    if (receipt.discountUGX > 0) {
      buf.writeln('Discount (${receipt.discountLabel ?? "Promo"}): -${fmt.format(receipt.discountUGX)} UGX');
    }
    buf.writeln('*TOTAL PAID: ${fmt.format(receipt.finalTotalUGX)} UGX*');
    buf.writeln('Payment Method: ${receipt.paymentMethod.displayName}');
    if (receipt.isCreditSale) {
      buf.writeln('STATUS: CREDIT / PAY LATER DUE');
    }
    buf.writeln('----------------------------------');
    buf.writeln(_sectorFooter(business.businessType));
    return buf.toString();
  }

  static Future<void> printReceiptPdf({
    required BusinessModel business,
    required PosReceiptModel receipt,
  }) async {
    final pdf = pw.Document();
    final fmt = NumberFormat('#,##0', 'en_US');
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
                  business.bossName.toUpperCase(),
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
                ),
              ),
              pw.Center(
                child: pw.Text(receipt.branchName, style: const pw.TextStyle(fontSize: 9)),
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
                            pw.Text('${fmt.format(line.lineTotalUGX)} UGX', style: const pw.TextStyle(fontSize: 9)),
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
                  pw.Text('${fmt.format(receipt.subtotalUGX)} UGX', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
              if (receipt.discountUGX > 0)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Discount (${receipt.discountLabel ?? "Off"}):', style: const pw.TextStyle(fontSize: 9)),
                    pw.Text('-${fmt.format(receipt.discountUGX)} UGX', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
              pw.SizedBox(height: 3),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('TOTAL:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                  pw.Text('${fmt.format(receipt.finalTotalUGX)} UGX', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                ],
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                'Payment: ${receipt.paymentMethod.displayName}${receipt.isCreditSale ? " (BALANCE DUE)" : " (PAID)"}',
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
                child: pw.Text('Powered by TMG Uganda POS', style: const pw.TextStyle(fontSize: 7)),
              ),
            ],
          );
        },
      ),
    );
    await Printing.layoutPdf(
      name: 'Receipt_${receipt.receiptNumber}',
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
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


