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
                child: pw.Text('TMG Business Suite • by TMG Business Consulting', style: const pw.TextStyle(fontSize: 7)),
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
                    '$voucherTitle • $referenceCode',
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
..writeln('${business.bossName.toUpperCase()} — $voucherTitle')
..writeln('Ref #: $referenceCode')
..writeln('$partyLabel: $partyName');
lineItems.forEach((k, v) => summary.writeln('• $k: $v'));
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
}




