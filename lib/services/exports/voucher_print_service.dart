import '../../core/utils/currency_service.dart';
import '../../models/supplier_order.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../models/business_model.dart';
import 'receipt_print_service.dart';

class VoucherPrintService {
  static String _fmtVoucherMoney(double amount, BusinessModel business) {
    if (business.currencyCode.toUpperCase() == 'USD') {
      return NumberFormat.currency(locale: 'en_US', symbol: r'$', decimalDigits: 2).format(amount);
    }
    return ' UGX';
  }
  static Future<Uint8List> buildVoucherPdfBytes({
    required BusinessModel business,
    required String voucherTitle,
    required String referenceCode,
    required String partyLabel,
    required String partyName,
    String? partyPhone,
    required Map<String, String> lineItems,
    required String totalLabel,
    required double totalAmountUGX,
    String? footerNote,
  }) async {
    final pdf = pw.Document();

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
                child: pw.Text(business.phone, style: const pw.TextStyle(fontSize: 8)),
              ),
              pw.SizedBox(height: 4),
              pw.Center(
                child: pw.Text(
                  voucherTitle.toUpperCase(),
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                ),
              ),
              pw.Divider(),
              pw.Text('Ref #: $referenceCode', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5)),
              pw.Text('Date: ${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}', style: const pw.TextStyle(fontSize: 8)),
              pw.Text(
                '$partyLabel: $partyName${partyPhone != null && partyPhone.isNotEmpty ? " ($partyPhone)" : ""}',
                style: const pw.TextStyle(fontSize: 8.5),
              ),
              pw.Divider(),
              ...lineItems.entries.map(
                (entry) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(child: pw.Text(entry.key, style: const pw.TextStyle(fontSize: 8.5))),
                      pw.Text(entry.value, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5)),
                    ],
                  ),
                ),
              ),
              pw.Divider(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(totalLabel, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5)),
                  pw.Text(_fmtVoucherMoney(totalAmountUGX, business), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5)),
                ],
              ),
              pw.Divider(),
              if (footerNote != null && footerNote.isNotEmpty)
                pw.Center(
                  child: pw.Text(
                    footerNote,
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                ),
              pw.Center(
                child: pw.Text('TMG Business Suite â€¢ by TMG Business Consulting', style: const pw.TextStyle(fontSize: 7)),
              ),
            ],
          );
        },
      ),
    );
    return pdf.save();
  }

  static void showVoucherPreviewSheet({
    required BuildContext context,
    required BusinessModel business,
    required String voucherTitle,
    required String referenceCode,
    required String partyLabel,
    required String partyName,
    String? partyPhone,
    required Map<String, String> lineItems,
    required String totalLabel,
    required double totalAmountUGX,
    String? footerNote,
  }) {
    final waDigits = ReceiptPrintService.normalizeUgandaWhatsAppDigits(partyPhone);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '$voucherTitle â€¢ $referenceCode',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TmgColors.primaryNavy),
                  ),
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
              ],
            ),
            Text(
              '$partyLabel: $partyName${partyPhone != null && partyPhone.isNotEmpty ? " ($partyPhone)" : ""}',
              style: const TextStyle(fontSize: 12, color: Colors.black87, fontWeight: FontWeight.w600),
            ),
            const Divider(),
            ...lineItems.entries.map(
              (e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(e.key, style: const TextStyle(fontSize: 12.5)),
                    Text(e.value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                  ],
                ),
              ),
            ),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(totalLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                Text(
                  _fmtVoucherMoney(totalAmountUGX, business),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TmgColors.statusGreen),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () async {
                      final bytes = await buildVoucherPdfBytes(
                        business: business,
                        voucherTitle: voucherTitle,
                        referenceCode: referenceCode,
                        partyLabel: partyLabel,
                        partyName: partyName,
                        partyPhone: partyPhone,
                        lineItems: lineItems,
                        totalLabel: totalLabel,
                        totalAmountUGX: totalAmountUGX,
                        footerNote: footerNote,
                      );
                      await Printing.layoutPdf(name: '${referenceCode}_Voucher', onLayout: (_) async => bytes);
                    },
                    icon: const Icon(Icons.print, size: 18),
                    label: const Text('Print PDF'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.statusGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () async {
                      final bytes = await buildVoucherPdfBytes(
                        business: business,
                        voucherTitle: voucherTitle,
                        referenceCode: referenceCode,
                        partyLabel: partyLabel,
                        partyName: partyName,
                        partyPhone: partyPhone,
                        lineItems: lineItems,
                        totalLabel: totalLabel,
                        totalAmountUGX: totalAmountUGX,
                        footerNote: footerNote,
                      );
                      await Printing.sharePdf(bytes: bytes, filename: '${referenceCode}_Voucher.pdf');
                    },
                    icon: const Icon(Icons.picture_as_pdf, size: 18),
                    label: const Text('Share PDF (WhatsApp)'),
                  ),
                ),
              ],
            ),
            if (waDigits != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF15803D),
                    side: const BorderSide(color: Color(0xFF16A34A)),
                  ),
                  onPressed: () {
final summary = StringBuffer()
..writeln('${business.bossName.toUpperCase()} â€” $voucherTitle')
..writeln('Ref #: $referenceCode')
..writeln('$partyLabel: $partyName');
lineItems.forEach((k, v) => summary.writeln('â€¢ $k: $v'));
summary.writeln('$totalLabel: ${_fmtVoucherMoney(totalAmountUGX, business)}');
final uri = Uri.https('wa.me', '/$waDigits', {'text': summary.toString()});
launchUrl(
uri,
mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
webOnlyWindowName: '_blank',
);
},
icon: const Icon(Icons.chat, size: 17),
label: Text('Send Direct WhatsApp to $partyPhone'),
),
),
],
],
),
),
);
}

  static String buildPurchaseOrderWhatsappText({
    required SupplierOrder order,
  }) {
    final itemsSummary = order.items.map((it) => '${it.name} x${it.qty} ${it.unit}').join(', ');
    final neededStr = DateFormat('dd MMM yyyy').format(order.neededBy);
    final totalStr = CurrencyService.format(order.totalAmount, order.currencyCode);
    return 'Hello ${order.supplierName}, New Purchase Order ${order.id}\n'
        'Deliver To: ${order.branchName}\n'
        'Items: $itemsSummary\n'
        'Total: $totalStr\n'
        'Needed By: $neededStr\n'
        'PO PDF attached / See app for details.';
  }

  static Future<Uint8List> buildPurchaseOrderPdfBytes({
    required BusinessModel business,
    required SupplierOrder order,
    String supplierPhone = '',
  }) async {
    final pdf = pw.Document();
    final dateStr = DateFormat('dd MMM yyyy').format(order.createdAt);
    final neededStr = DateFormat('dd MMM yyyy').format(order.neededBy);

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'PURCHASE ORDER - ${business.bossName.toUpperCase()}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16),
              ),
              pw.SizedBox(height: 6),
              pw.Text('Order #: ${order.id}  |  Date: $dateStr'),
              pw.Text('Supplier: ${order.supplierName}${supplierPhone.trim().isNotEmpty ? ' | Phone: $supplierPhone' : ''}'),
              pw.Text('Deliver To: ${order.branchName}'),
              pw.Text('Payment: ${order.paymentMethod}  |  Needed By: $neededStr'),
              pw.Divider(),
              pw.Text('ITEMS', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
              pw.SizedBox(height: 4),
              ...order.items.map(
                (it) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(child: pw.Text('${it.name} | ${it.qty} ${it.unit} @ ${CurrencyService.format(it.expectedPrice, order.currencyCode)}')),
                      pw.Text(CurrencyService.format(it.lineTotal, order.currencyCode)),
                    ],
                  ),
                ),
              ),
              pw.Divider(),
              pw.Text(
                'TOTAL: ${CurrencyService.format(order.totalAmount, order.currencyCode)}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14),
              ),
              pw.SizedBox(height: 8),
              pw.Text('Photos Attached: ${order.bossPhotoUrls.length} Photo(s) (${order.bossPhotoUrls.join(', ')})'),
              if (order.note.trim().isNotEmpty) pw.Text('Note: ${order.note}'),
              pw.SizedBox(height: 10),
              pw.Text('Prepared By: ${business.bossName}'),
            ],
          );
        },
      ),
    );
    return pdf.save();
  }

  static Future<void> sharePurchaseOrderPdf({
    required BusinessModel business,
    required SupplierOrder order,
    String supplierPhone = '',
  }) async {
    final bytes = await buildPurchaseOrderPdfBytes(
      business: business,
      order: order,
      supplierPhone: supplierPhone,
    );
    await Printing.sharePdf(bytes: bytes, filename: 'PO_${order.id}.pdf');
  }

  static Future<bool> sendPurchaseOrderViaWhatsapp({
    required SupplierOrder order,
    required String supplierPhone,
  }) async {
    final digits = supplierPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7) return false;
    final msg = buildPurchaseOrderWhatsappText(order: order);
    final uri = Uri.https('wa.me', '/$digits', {'text': msg});
    return launchUrl(
      uri,
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }
}

