import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';

import 'pdf_unicode_theme_service.dart';

import 'package:printing/printing.dart';

import '../../core/constants/business_types.dart';
import '../../core/localization/language_governance_engine.dart';
import '../../core/localization/tmg_doc_labels.dart';
import '../../core/utils/currency_service.dart';
import '../../models/business_model.dart';
import '../../models/pos_receipt_model.dart';
import '../customers/customer_service_hub_engine.dart';

class ReceiptPrintService {
  static String formatAmount(
    double amount, {
    bool isGlobal = false,
    String? currencyCode,
  }) {
    final code = currencyCode?.trim().toUpperCase();
    if (isGlobal || code == 'USD') {
      return NumberFormat.currency(
        locale: 'en_US',
        symbol: r'$',
        decimalDigits: 2,
      ).format(amount);
    }
    if (code != null && code.isNotEmpty && code != 'UGX') {
      return CurrencyService.format(amount, code);
    }
    return '${NumberFormat('#,##0', 'en_US').format(amount)} UGX';
  }

  static String buildWhatsAppReceiptText({
    required BusinessModel business,
    required PosReceiptModel receipt,
    bool isGlobal = false,
  }) {
    final policy = CustomerServiceHubEngine.policyForBusiness(business);
    final brand = policy.brandDisplayName;
    final curr =
        (receipt.currencyCode.isEmpty ||
            (receipt.currencyCode == 'UGX' && business.currencyCode != 'UGX'))
        ? business.currencyCode
        : receipt.currencyCode;
    final buf = StringBuffer();
    buf.writeln(
      business.isPersonal
          ? '*PERSONAL STATEMENT - ${brand.toUpperCase()}*'
          : '*BUSINESS RECEIPT - ${brand.toUpperCase()} (${receipt.branchName})*',
    );
    buf.writeln('Receipt #: ${receipt.receiptNumber}');
    buf.writeln(
      'Date: ${DateFormat('dd MMM yyyy HH:mm').format(receipt.createdAt)}',
    );
    buf.writeln('Cashier: ${receipt.cashierName}');
    buf.writeln(
      'Customer: ${receipt.customerName}${receipt.maskedCustomerPhone.isNotEmpty ? " (${receipt.maskedCustomerPhone})" : ""}',
    );
    buf.writeln('----------------------------------');
    for (final line in receipt.items) {
      buf.writeln(
        '${line.quantity}x ${line.name} @ ${formatAmount(line.unitPriceUGX, isGlobal: isGlobal, currencyCode: curr)} = ${formatAmount(line.lineTotalUGX, isGlobal: isGlobal, currencyCode: curr)}',
      );
      if (line.batchNumber != null && line.batchNumber!.isNotEmpty) {
        buf.writeln('   Batch: ${line.batchNumber}');
      }
    }
    buf.writeln('----------------------------------');
    buf.writeln(
      'Subtotal: ${formatAmount(receipt.subtotalUGX, isGlobal: isGlobal, currencyCode: curr)}',
    );
    if (receipt.discountUGX > 0) {
      buf.writeln(
        'Discount (${receipt.discountLabel ?? "Promo"}): -${formatAmount(receipt.discountUGX, isGlobal: isGlobal, currencyCode: curr)}',
      );
    }
    if (receipt.taxAmount > 0) {
      buf.writeln(
        'VAT/Tax (${receipt.taxRatePercent.toStringAsFixed(1)}%): ${formatAmount(receipt.taxAmount, isGlobal: isGlobal, currencyCode: curr)}',
      );
    }
    buf.writeln(
      '*TOTAL PAID: ${formatAmount(receipt.finalTotalUGX, isGlobal: isGlobal, currencyCode: curr)}*',
    );
    buf.writeln(
      'Payment Method: ${receipt.paymentMethod.displayNameFor(isGlobal: isGlobal)}',
    );
    if (receipt.receiptSignature != null) {
      buf.writeln('Verification Sig: ${receipt.receiptSignature}');
    }
    if (receipt.isCreditSale) buf.writeln('STATUS: CREDIT / PAY LATER DUE');
    buf.writeln('----------------------------------');
    buf.writeln('Digital Receipt & Product Passport: ${receipt.qrPassportUrl}');
    buf.writeln(policy.receiptFooter);
    return buf.toString();
  }

  static Future<Uint8List> buildReceiptPdfBytes({
    required BusinessModel business,
    required PosReceiptModel receipt,
    bool isGlobal = false,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    if (language == SupportedLanguage.arabic) {
      return buildArabicRtlReceiptPdfBytes(
        business: business,
        receipt: receipt,
        isGlobal: isGlobal,
      );
    }
    final l = TmgDocLabels.of(language);
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final pdf = pw.Document(theme: pdfTheme);
    final config = BusinessTypeConfig.configs[business.businessType]!;
    final policy = CustomerServiceHubEngine.policyForBusiness(business);
    final brand = policy.brandDisplayName;
    final curr =
        (receipt.currencyCode.isEmpty ||
            (receipt.currencyCode == 'UGX' && business.currencyCode != 'UGX'))
        ? business.currencyCode
        : receipt.currencyCode;
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(10),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: TmgText(
                  business.isPersonal
                      ? '${l.personalStatement} - ${brand.toUpperCase()}'
                      : '${l.receipt} - ${brand.toUpperCase()}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
              pw.Center(
                child: TmgText(
                  business.isPersonal
                      ? 'My Wallet (Personal Ledger)'
                      : receipt.branchName,
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
              pw.Center(
                child: TmgText(
                  '${config.title} | ${business.phone}',
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ),
              pw.Divider(),
              TmgText(
                '${l.receiptNo}: ${receipt.receiptNumber}',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9,
                ),
              ),
              TmgText(
                '${l.date}: ${DateFormat('dd MMM yyyy HH:mm').format(receipt.createdAt)}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              TmgText(
                '${l.servedBy}: ${receipt.cashierName}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              TmgText(
                '${l.customer}: ${receipt.customerName}${receipt.customerPhone != null && receipt.customerPhone!.isNotEmpty ? " (${receipt.customerPhone})" : ""}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Divider(),
              ...receipt.items.map(
                (line) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Expanded(
                            child: TmgText(
                              '${line.quantity}x ${line.name}',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          TmgText(
                            formatAmount(
                              line.lineTotalUGX,
                              isGlobal: isGlobal,
                              currencyCode: curr,
                            ),
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                        ],
                      ),
                      if (line.batchNumber != null &&
                          line.batchNumber!.isNotEmpty)
                        TmgText(
                          '  ${l.batch}: ${line.batchNumber}',
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                      if (line.description != null &&
                          line.description!.trim().isNotEmpty)
                        TmgText(
                          '  ${line.description!.trim()}',
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                      if (line.expiryDate != null)
                        TmgText(
                          '  ${l.expiry}: ${DateFormat('dd MMM yyyy').format(line.expiryDate!)}',
                          style: const pw.TextStyle(fontSize: 7),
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
                    '${l.subtotal}:',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                  TmgText(
                    formatAmount(
                      receipt.subtotalUGX,
                      isGlobal: isGlobal,
                      currencyCode: curr,
                    ),
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ],
              ),
              if (receipt.discountUGX > 0)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    TmgText(
                      '${l.discount} (${receipt.discountLabel ?? "Off"}):',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    TmgText(
                      '-${formatAmount(receipt.discountUGX, isGlobal: isGlobal, currencyCode: curr)}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ),
              pw.SizedBox(height: 3),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  TmgText(
                    '${l.total}:',
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  TmgText(
                    formatAmount(
                      receipt.finalTotalUGX,
                      isGlobal: isGlobal,
                      currencyCode: curr,
                    ),
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 3),
              TmgText(
                '${l.payment}: ${receipt.paymentMethod.displayNameFor(isGlobal: isGlobal)}${receipt.isCreditSale ? " (${l.balanceDue})" : " (${l.paid})"}',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9,
                ),
              ),
              pw.Divider(),
              pw.Center(
                child: TmgText(
                  policy.receiptFooter,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ),
              pw.Center(
                child: TmgText(
                  'TMG Business Suite \u2022 by TMG Business Consulting',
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

  static Future<void> printReceiptPdf({
    required BusinessModel business,
    required PosReceiptModel receipt,
    bool isGlobal = false,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final bytes = await buildReceiptPdfBytes(
      business: business,
      receipt: receipt,
      isGlobal: isGlobal,
      language: language,
    );
    await Printing.layoutPdf(
      format: PdfPageFormat.roll80,
      name: 'Receipt_${receipt.receiptNumber}',
      onLayout: (PdfPageFormat format) async => bytes,
    );
  }

  static Future<void> shareReceiptPdf({
    required BusinessModel business,
    required PosReceiptModel receipt,
    bool isGlobal = false,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final bytes = await buildReceiptPdfBytes(
      business: business,
      receipt: receipt,
      isGlobal: isGlobal,
      language: language,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Receipt_${receipt.receiptNumber}.pdf',
    );
  }

  static String? normalizeUgandaWhatsAppDigits(
    String? phone, {
    String currencyCode = 'UGX',
  }) {
    return GlobalPhoneNormalizationEngine.normalize(
      phone,
      currencyCode: currencyCode,
    );
  }

  static String buildLocalizedWhatsAppReceiptText({
    required BusinessModel business,
    required PosReceiptModel receipt,
    required SupportedLanguage language,
    bool isGlobal = false,
  }) {
    if (language == SupportedLanguage.english) {
      return buildWhatsAppReceiptText(
        business: business,
        receipt: receipt,
        isGlobal: isGlobal,
      );
    }
    final policy = CustomerServiceHubEngine.policyForBusiness(business);
    final curr =
        (receipt.currencyCode.isEmpty ||
            (receipt.currencyCode == 'UGX' && business.currencyCode != 'UGX'))
        ? business.currencyCode
        : receipt.currencyCode;
    final dateStr = DateFormat(
      'dd MMM yyyy HH:mm',
      'en_US',
    ).format(receipt.createdAt);
    final totalStr = formatAmount(
      receipt.finalTotalUGX,
      isGlobal: isGlobal,
      currencyCode: curr,
    );
    final footer = RegulatedTemplateVault.requireVerified(
      templateKey: 'receipt_legal_footer',
      language: language,
    ).verifiedBody;
    if (language == SupportedLanguage.swahili) {
      final buf = StringBuffer();
      buf.writeln('RISITI RASMI YA MAUZO - ${policy.brandDisplayName}');
      buf.writeln('Nambari ya Risiti: ${receipt.receiptNumber}');
      buf.writeln('Tarehe: $dateStr');
      buf.writeln('Mteja: ${receipt.customerName}');
      buf.writeln('----------------------------------');
      for (final line in receipt.items) {
        final lineAmt = formatAmount(
          line.lineTotalUGX,
          isGlobal: isGlobal,
          currencyCode: curr,
        );
        buf.writeln('${line.quantity}x ${line.name} = $lineAmt');
      }
      buf.writeln('----------------------------------');
      buf.writeln('JUMLA ILIYOLIPWA: $totalStr');
      buf.writeln('----------------------------------');
      buf.writeln(footer);
      return buf.toString();
    }
    if (language == SupportedLanguage.luganda) {
      final buf = StringBuffer();
      buf.writeln('LISIITI ENTONGOLE - ${policy.brandDisplayName}');
      buf.writeln('Ennamba ya Lisiiti: ${receipt.receiptNumber}');
      buf.writeln('Olunaku: $dateStr');
      buf.writeln('Kasitoma: ${receipt.customerName}');
      buf.writeln('----------------------------------');
      for (final line in receipt.items) {
        final lineAmt = formatAmount(
          line.lineTotalUGX,
          isGlobal: isGlobal,
          currencyCode: curr,
        );
        buf.writeln('${line.quantity}x ${line.name} = $lineAmt');
      }
      buf.writeln('----------------------------------');
      buf.writeln('OMUWENDO GWONNA OGUSASUDDWA: $totalStr');
      buf.writeln('----------------------------------');
      buf.writeln(footer);
      return buf.toString();
    }
    final brandIso = BidiTextIsolator.isolateLtr(policy.brandDisplayName);
    final refIso = BidiTextIsolator.isolateLtr(receipt.receiptNumber);
    final dateIso = BidiTextIsolator.isolateLtr(dateStr);
    final totalIso = BidiTextIsolator.isolateLtr(totalStr);
    final buf = StringBuffer();
    buf.writeln('إيصال مبيعات رسمي - $brandIso');
    buf.writeln('رقم الإيصال: $refIso');
    buf.writeln('التاريخ: $dateIso');
    buf.writeln('العميل: ${receipt.customerName}');
    buf.writeln('----------------------------------');
    for (final line in receipt.items) {
      final lineAmt = BidiTextIsolator.isolateLtr(
        formatAmount(line.lineTotalUGX, isGlobal: isGlobal, currencyCode: curr),
      );
      buf.writeln('${line.quantity}x ${line.name} = $lineAmt');
    }
    buf.writeln('----------------------------------');
    buf.writeln('الإجمالي المدفوع: $totalIso');
    buf.writeln('----------------------------------');
    buf.writeln(footer);
    return buf.toString();
  }

  static Future<Uint8List> buildArabicRtlReceiptPdfBytes({
    required BusinessModel business,
    required PosReceiptModel receipt,
    bool isGlobal = false,
  }) async {
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final arabicFont =
        PdfUnicodeThemeService.cachedArabicBaseFont ??
        PdfUnicodeThemeService.cachedBaseFont;
    final arabicBold =
        PdfUnicodeThemeService.cachedArabicBoldFont ??
        PdfUnicodeThemeService.cachedBoldFont;
    final latinBold = PdfUnicodeThemeService.cachedBoldFont;
    final policy = CustomerServiceHubEngine.policyForBusiness(business);
    final curr =
        (receipt.currencyCode.isEmpty ||
            (receipt.currencyCode == 'UGX' && business.currencyCode != 'UGX'))
        ? business.currencyCode
        : receipt.currencyCode;
    final totalStr = formatAmount(
      receipt.finalTotalUGX,
      isGlobal: isGlobal,
      currencyCode: curr,
    );
    final footerAr = RegulatedTemplateVault.requireVerified(
      templateKey: 'receipt_legal_footer',
      language: SupportedLanguage.arabic,
    ).verifiedBody;
    final rtlTheme = (arabicFont != null && arabicBold != null)
        ? pw.ThemeData.withFont(
            base: arabicFont,
            bold: arabicBold,
            fontFallback: [?latinBold, arabicFont],
          )
        : pdfTheme;
    final doc = pw.Document(theme: rtlTheme);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(10),
        build: (context) {
          return pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Directionality(
                  textDirection: pw.TextDirection.ltr,
                  child: TmgText(
                    policy.brandDisplayName,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      font: latinBold ?? arabicBold,
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 2),
                TmgText(
                  'إيصال مبيعات رسمي',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    font: arabicBold,
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Divider(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Directionality(
                      textDirection: pw.TextDirection.ltr,
                      child: TmgText(
                        receipt.receiptNumber,
                        style: pw.TextStyle(font: latinBold, fontSize: 9),
                      ),
                    ),
                    TmgText(
                      'رقم الإيصال:',
                      style: pw.TextStyle(font: arabicFont, fontSize: 9),
                    ),
                  ],
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    TmgText(
                      receipt.customerName,
                      style: pw.TextStyle(font: arabicFont, fontSize: 9),
                    ),
                    TmgText(
                      'العميل:',
                      style: pw.TextStyle(font: arabicFont, fontSize: 9),
                    ),
                  ],
                ),
                pw.Divider(),
                for (final item in receipt.items)
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Directionality(
                          textDirection: pw.TextDirection.ltr,
                          child: TmgText(
                            formatAmount(
                              item.lineTotalUGX,
                              isGlobal: isGlobal,
                              currencyCode: curr,
                            ),
                            style: pw.TextStyle(font: latinBold, fontSize: 9),
                          ),
                        ),
                        pw.Expanded(
                          child: TmgText(
                            '${item.quantity}x ${item.name}',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(font: arabicFont, fontSize: 9),
                          ),
                        ),
                      ],
                    ),
                  ),
                pw.Divider(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Directionality(
                      textDirection: pw.TextDirection.ltr,
                      child: TmgText(
                        totalStr,
                        style: pw.TextStyle(
                          font: latinBold ?? arabicBold,
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    TmgText(
                      'الإجمالي المدفوع:',
                      style: pw.TextStyle(
                        font: arabicBold,
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Center(
                  child: pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data:
                        'TMG|${receipt.receiptNumber}|$curr|$totalStr|${receipt.receiptSignature ?? "UNSIGNED"}',
                    width: 64,
                    height: 64,
                  ),
                ),
                pw.SizedBox(height: 6),
                TmgText(
                  footerAr,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(font: arabicFont, fontSize: 8),
                ),
              ],
            ),
          );
        },
      ),
    );
    return doc.save();
  }
}
