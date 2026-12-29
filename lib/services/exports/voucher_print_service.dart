import '../../models/water_billing_models.dart';
import '../../models/water_customer_model.dart';
import '../../core/utils/currency_service.dart';
import '../../models/supplier_order.dart';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';

import 'pdf_unicode_theme_service.dart';

import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/business_model.dart';
import 'receipt_print_service.dart';
import 'tmg_pdf_design.dart';
import '../../core/localization/language_governance_engine.dart';
import '../../core/localization/tmg_doc_labels.dart';

class VoucherPrintService {
  static String _fmtVoucherMoney(double amount, BusinessModel business) {
    final code = business.currencyCode.trim().isEmpty
        ? 'UGX'
        : business.currencyCode.trim().toUpperCase();
    return CurrencyService.format(amount, code);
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
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final l = TmgDocLabels.of(language);
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final pdf = pw.Document(theme: pdfTheme);

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(10),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#0F2942'),
                  borderRadius: const pw.BorderRadius.all(
                    pw.Radius.circular(4),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    TmgText(
                      business.bossName.toUpperCase(),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 11.5,
                        color: TmgPdfColors.onBrand,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                    if (business.address.isNotEmpty)
                      TmgText(
                        business.address,
                        style: const pw.TextStyle(
                          fontSize: 7.5,
                          color: TmgPdfColors.onBrand,
                        ),
                        textAlign: pw.TextAlign.center,
                      ),
                    TmgText(
                      'Tel: ${business.phone}${business.email.isNotEmpty ? " | ${business.email}" : ""}',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: TmgPdfColors.onBrand,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                    if (business.taxNumber.isNotEmpty ||
                        business.vatNumber.isNotEmpty)
                      TmgText(
                        '${business.taxNumber.isNotEmpty ? "TIN: ${business.taxNumber}" : ""}${business.taxNumber.isNotEmpty && business.vatNumber.isNotEmpty ? " | " : ""}${business.vatNumber.isNotEmpty ? "VAT: ${business.vatNumber}" : ""}',
                        style: pw.TextStyle(
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#F4D03F'),
                        ),
                        textAlign: pw.TextAlign.center,
                      ),
                  ],
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(
                  vertical: 4,
                  horizontal: 6,
                ),
                color: PdfColor.fromHex('#EEF3F8'),
                child: pw.Center(
                  child: TmgText(
                    l.translateKnown(voucherTitle).toUpperCase(),
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 9.5,
                      color: PdfColor.fromHex('#0F2942'),
                    ),
                  ),
                ),
              ),
              pw.Divider(),
              TmgText(
                '${l.ref}: $referenceCode',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8.5,
                ),
              ),
              TmgText(
                '${l.date}: ${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              TmgText(
                '${l.translateKnown(partyLabel)}: $partyName${partyPhone != null && partyPhone.isNotEmpty ? " ($partyPhone)" : ""}',
                style: const pw.TextStyle(fontSize: 8.5),
              ),
              pw.Divider(),
              ...lineItems.entries.map(
                (entry) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: TmgText(
                          l.translateKnown(entry.key),
                          style: const pw.TextStyle(fontSize: 8.5),
                        ),
                      ),
                      TmgText(
                        entry.value,
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              pw.Divider(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  TmgText(
                    l.translateKnown(totalLabel),
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 10.5,
                    ),
                  ),
                  TmgText(
                    _fmtVoucherMoney(totalAmountUGX, business),
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
              pw.Divider(),
              if (footerNote != null && footerNote.isNotEmpty)
                pw.Center(
                  child: TmgText(
                    l.translateKnown(footerNote),
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                ),
              pw.Center(
                child: TmgText(
                  'TMG Business Suite | by TMG Business Consulting',
                  style: const pw.TextStyle(fontSize: 7),
                ),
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
    SupportedLanguage initialLanguage = SupportedLanguage.english,
  }) {
    var selectedLang = initialLanguage;
    final waDigits = ReceiptPrintService.normalizeUgandaWhatsAppDigits(
      partyPhone,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final l = TmgDocLabels.of(selectedLang);
          return Padding(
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
                        '${l.translateKnown(voucherTitle)} | $referenceCode',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                Text(
                  '${l.translateKnown(partyLabel)}: $partyName${partyPhone != null && partyPhone.isNotEmpty ? " ($partyPhone)" : ""}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: TmgColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final lang in SupportedLanguage.values)
                      ChoiceChip(
                        label: Text(lang.code.toUpperCase()),
                        selected: selectedLang == lang,
                        onSelected: (_) =>
                            setSheetState(() => selectedLang = lang),
                      ),
                  ],
                ),
                const Divider(),
                ...lineItems.entries.map(
                  (e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l.translateKnown(e.key),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        Text(
                          e.value,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l.translateKnown(totalLabel),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      _fmtVoucherMoney(totalAmountUGX, business),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: TmgColors.statusGreen,
                      ),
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
                          foregroundColor: TmgColors.onBrand,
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
                            language: selectedLang,
                          );
                          await Printing.layoutPdf(
                            name: '${referenceCode}_Voucher',
                            onLayout: (_) async => bytes,
                          );
                        },
                        icon: const Icon(Icons.print, size: 20),
                        label: const Text('Print PDF'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.statusGreen,
                          foregroundColor: TmgColors.onBrand,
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
                            language: selectedLang,
                          );
                          await Printing.sharePdf(
                            bytes: bytes,
                            filename: '${referenceCode}_Voucher.pdf',
                          );
                        },
                        icon: const Icon(Icons.picture_as_pdf, size: 20),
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
                          ..writeln(
                            '${business.bossName.toUpperCase()} | ${l.translateKnown(voucherTitle)}',
                          )
                          ..writeln('${l.ref}: $referenceCode')
                          ..writeln(
                            '${l.translateKnown(partyLabel)}: $partyName',
                          );
                        lineItems.forEach(
                          (k, v) =>
                              summary.writeln('| ${l.translateKnown(k)}: $v'),
                        );
                        summary.writeln(
                          '${l.translateKnown(totalLabel)}: ${_fmtVoucherMoney(totalAmountUGX, business)}',
                        );
                        final uri = Uri.https('wa.me', '/$waDigits', {
                          'text': summary.toString(),
                        });
                        launchUrl(
                          uri,
                          mode: kIsWeb
                              ? LaunchMode.platformDefault
                              : LaunchMode.externalApplication,
                          webOnlyWindowName: '_blank',
                        );
                      },
                      icon: const Icon(Icons.chat, size: 16),
                      label: Text('Send Direct WhatsApp to $partyPhone'),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  static String buildPurchaseOrderWhatsappText({
    required SupplierOrder order,
    SupportedLanguage language = SupportedLanguage.english,
  }) {
    final l = TmgDocLabels.of(language);
    final itemsSummary = order.items
        .map((it) => '${it.name} x${it.qty} ${it.unit}')
        .join(', ');
    final neededStr = DateFormat('dd MMM yyyy').format(order.neededBy);
    final totalStr = CurrencyService.format(
      order.totalAmount,
      order.currencyCode,
    );
    return '${l.purchaseOrder} ${order.id} - ${order.supplierName}\n'
        '${l.deliverTo}: ${order.branchName}\n'
        '${l.items}: $itemsSummary\n'
        '${l.total}: $totalStr\n'
        '${l.neededBy}: $neededStr\n'
        'PO PDF attached / See app for details.';
  }

  static Future<Uint8List> buildPurchaseOrderPdfBytes({
    required BusinessModel business,
    required SupplierOrder order,
    String supplierPhone = '',
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final l = TmgDocLabels.of(language);
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final pdf = pw.Document(theme: pdfTheme);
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
              TmgText(
                '${l.purchaseOrder} - ${business.bossName.toUpperCase()}',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              pw.SizedBox(height: 6),
              TmgText('${l.orderNo}: ${order.id}  |  ${l.date}: $dateStr'),
              TmgText(
                '${l.supplier}: ${order.supplierName}${supplierPhone.trim().isNotEmpty ? ' | ${l.phone}: $supplierPhone' : ''}',
              ),
              TmgText('${l.deliverTo}: ${order.branchName}'),
              TmgText(
                '${l.payment}: ${order.paymentMethod}  |  ${l.neededBy}: $neededStr',
              ),
              pw.Divider(),
              TmgText(
                l.items,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              pw.SizedBox(height: 4),
              ...order.items.map(
                (it) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: TmgText(
                          '${it.name} | ${it.qty} ${it.unit} @ ${CurrencyService.format(it.expectedPrice, order.currencyCode)}',
                        ),
                      ),
                      TmgText(
                        CurrencyService.format(
                          it.lineTotal,
                          order.currencyCode,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              pw.Divider(),
              TmgText(
                '${l.total}: ${CurrencyService.format(order.totalAmount, order.currencyCode)}',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              pw.SizedBox(height: 8),
              TmgText(
                '${l.photosAttached}: ${order.bossPhotoUrls.length} (${order.bossPhotoUrls.join(', ')})',
              ),
              if (order.note.trim().isNotEmpty)
                TmgText('${l.note}: ${order.note}'),
              pw.SizedBox(height: 10),
              TmgText('${l.preparedBy}: ${business.bossName}'),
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
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final bytes = await buildPurchaseOrderPdfBytes(
      business: business,
      order: order,
      supplierPhone: supplierPhone,
      language: language,
    );
    await Printing.sharePdf(bytes: bytes, filename: 'PO_${order.id}.pdf');
  }

  static Future<bool> sendPurchaseOrderViaWhatsapp({
    required SupplierOrder order,
    required String supplierPhone,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final digits = supplierPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7) return false;
    final msg = buildPurchaseOrderWhatsappText(
      order: order,
      language: language,
    );
    final uri = Uri.https('wa.me', '/$digits', {'text': msg});
    return launchUrl(
      uri,
      mode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }

  static Future<Uint8List> buildWaterBillPdfBytes({
    required BusinessModel business,
    required WaterCustomerModel customer,
    required WaterBillModel bill,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final l = TmgDocLabels.of(language);
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final doc = pw.Document(theme: pdfTheme);
    final df = DateFormat('dd MMM yyyy');
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            TmgText(
              business.bossName.toUpperCase(),
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            TmgText('${l.phone}: ${business.phone}'),
            if (business.address.isNotEmpty)
              TmgText('${l.address}: ${business.address}'),
            if (business.taxNumber.isNotEmpty)
              TmgText('TIN: ${business.taxNumber}'),
            if (business.vatNumber.isNotEmpty)
              TmgText('VAT: ${business.vatNumber}'),
            pw.SizedBox(height: 12),
            pw.Divider(),
            TmgText(
              l.waterBill,
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            TmgText(
              '${l.billNumber}: ${bill.billNumber}   |   ${l.status}: ${bill.status.label.toUpperCase()}',
            ),
            TmgText(
              '${l.billingPeriod}: ${bill.billingPeriod}   |   ${l.dueDate}: ${df.format(bill.dueDate)}',
            ),
            pw.SizedBox(height: 10),
            TmgText(
              '${l.customer}: ${customer.fullName} (${customer.customerCode})',
            ),
            TmgText(
              '${l.phone}: ${customer.phone}   |   ${l.zone}: ${customer.zoneName}',
            ),
            TmgText('${l.meterNumber}: ${bill.meterNumber}'),
            pw.SizedBox(height: 12),
            pw.Divider(),
            TmgText(
              l.consumptionSnapshot,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            TmgText(
              '${l.previousReading}: ${bill.previousReading.toStringAsFixed(2)} m3',
            ),
            TmgText(
              '${l.currentReading}: ${bill.currentReading.toStringAsFixed(2)} m3',
            ),
            TmgText(
              '${l.consumption}: ${bill.consumption.toStringAsFixed(2)} m3',
            ),
            TmgText(
              '${l.tariff}: ${bill.currencyCode} ${bill.tariffPerUnit.toStringAsFixed(2)} / m3 (v${bill.tariffVersion})',
            ),
            pw.SizedBox(height: 12),
            pw.Divider(),
            TmgText(
              '${l.currentCharge}: ${bill.currencyCode} ${bill.currentCharge.toStringAsFixed(2)}',
            ),
            TmgText(
              '${l.arrears}: ${bill.currencyCode} ${bill.arrearsCarriedForward.toStringAsFixed(2)}',
            ),
            TmgText(
              '${l.totalAmount}: ${bill.currencyCode} ${bill.totalAmount.toStringAsFixed(2)}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13),
            ),
            TmgText(
              '${l.amountPaid}: ${bill.currencyCode} ${bill.amountPaid.toStringAsFixed(2)}',
            ),
            TmgText(
              '${l.balanceDue}: ${bill.currencyCode} ${bill.balanceDue.toStringAsFixed(2)}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13),
            ),
            pw.SizedBox(height: 18),
            TmgText(
              'Generated offline by TMG Enterprise Water Utility Module.',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static Future<void> shareWaterBillPdf({
    required BusinessModel business,
    required WaterCustomerModel customer,
    required WaterBillModel bill,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final bytes = await buildWaterBillPdfBytes(
      business: business,
      customer: customer,
      bill: bill,
      language: language,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: '${bill.billNumber}_${customer.customerCode}.pdf',
    );
  }

  static Future<Uint8List> buildWaterMeterQrTagPdfBytes({
    required BusinessModel business,
    required WaterCustomerModel customer,
  }) async {
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final doc = pw.Document(theme: pdfTheme);
    final qrPayload = 'TMG-METER:${customer.meterNumber}';
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a6,
        margin: const pw.EdgeInsets.all(16),
        build: (context) => pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColor.fromHex('#0F2942'), width: 2),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
          ),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              TmgText(
                business.bossName.toUpperCase(),
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 11,
                  color: PdfColor.fromHex('#0F2942'),
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 4),
              TmgText(
                'OFFICIAL WATER METER TAG',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8.5,
                ),
              ),
              pw.SizedBox(height: 10),
              pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: qrPayload,
                width: 110,
                height: 110,
                drawText: false,
              ),
              pw.SizedBox(height: 10),
              TmgText(
                'METER #: ${customer.meterNumber}',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              TmgText(
                '${customer.customerCode} | ${customer.fullName}',
                style: const pw.TextStyle(fontSize: 9),
              ),
              TmgText(
                'Zone: ${customer.zoneName}',
                style: const pw.TextStyle(fontSize: 8.5),
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }

  static Future<void> shareWaterMeterQrTagPdf({
    required BusinessModel business,
    required WaterCustomerModel customer,
  }) async {
    final bytes = await buildWaterMeterQrTagPdfBytes(
      business: business,
      customer: customer,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'QR_TAG_${customer.meterNumber}.pdf',
    );
  }
}
