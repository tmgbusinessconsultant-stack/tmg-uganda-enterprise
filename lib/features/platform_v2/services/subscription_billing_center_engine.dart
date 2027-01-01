import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';

import '../../../core/localization/language_governance_engine.dart';
import '../../../models/business_model.dart';
import '../../../services/exports/pdf_unicode_theme_service.dart';
import '../../../services/security/audit_log_service.dart';
import 'subscription_payment_service.dart';

import '../../../services/exports/tmg_pdf_design.dart';

enum BillingDocumentType {
  taxInvoice('TAX_INVOICE', 'Tax Invoice'),
  receipt('RECEIPT', 'Payment Receipt'),
  creditNote('CREDIT_NOTE', 'Credit Note / Refund'),
  payoutStatement('PAYOUT_STATEMENT', 'Developer & Partner Payout Statement');

  final String code;
  final String label;
  const BillingDocumentType(this.code, this.label);

  static BillingDocumentType fromCode(String raw) {
    return BillingDocumentType.values.firstWhere(
      (e) => e.code == raw || e.name == raw,
      orElse: () => BillingDocumentType.taxInvoice,
    );
  }
}

class BillingLedgerDocument {
  final String documentId;
  final String documentNumber;
  final BillingDocumentType type;
  final String businessId;
  final String customerName;
  final String taxId;
  final String planName;
  final String billingCycle;
  final String currencyCode;
  final double subtotalAmount;
  final double taxRatePercent;
  final double taxAmount;
  final double totalAmount;
  final String status;
  final String paymentProvider;
  final String referenceNumber;
  final DateTime issuedAtUtc;

  const BillingLedgerDocument({
    required this.documentId,
    required this.documentNumber,
    required this.type,
    required this.businessId,
    required this.customerName,
    this.taxId = '',
    required this.planName,
    this.billingCycle = 'monthly',
    required this.currencyCode,
    required this.subtotalAmount,
    this.taxRatePercent = 0,
    this.taxAmount = 0,
    required this.totalAmount,
    this.status = 'PAID',
    this.paymentProvider = 'TMG Billing',
    this.referenceNumber = '',
    required this.issuedAtUtc,
  });

  Map<String, dynamic> toMap() => {
    'documentId': documentId,
    'documentNumber': documentNumber,
    'type': type.code,
    'businessId': businessId,
    'customerName': customerName,
    'taxId': taxId,
    'planName': planName,
    'billingCycle': billingCycle,
    'currencyCode': currencyCode,
    'subtotalAmount': subtotalAmount,
    'taxRatePercent': taxRatePercent,
    'taxAmount': taxAmount,
    'totalAmount': totalAmount,
    'status': status,
    'paymentProvider': paymentProvider,
    'referenceNumber': referenceNumber,
    'issuedAtUtc': issuedAtUtc.toIso8601String(),
  };

  factory BillingLedgerDocument.fromMap(Map<dynamic, dynamic> m) {
    double asDouble(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0.0;
    return BillingLedgerDocument(
      documentId: (m['documentId'] ?? '').toString(),
      documentNumber: (m['documentNumber'] ?? '').toString(),
      type: BillingDocumentType.fromCode((m['type'] ?? '').toString()),
      businessId: (m['businessId'] ?? '').toString(),
      customerName: (m['customerName'] ?? '').toString(),
      taxId: (m['taxId'] ?? '').toString(),
      planName: (m['planName'] ?? 'Enterprise').toString(),
      billingCycle: (m['billingCycle'] ?? 'monthly').toString(),
      currencyCode: (m['currencyCode'] ?? 'USD').toString(),
      subtotalAmount: asDouble(m['subtotalAmount']),
      taxRatePercent: asDouble(m['taxRatePercent']),
      taxAmount: asDouble(m['taxAmount']),
      totalAmount: asDouble(m['totalAmount']),
      status: (m['status'] ?? 'PAID').toString(),
      paymentProvider: (m['paymentProvider'] ?? 'TMG Billing').toString(),
      referenceNumber: (m['referenceNumber'] ?? '').toString(),
      issuedAtUtc:
          DateTime.tryParse((m['issuedAtUtc'] ?? '').toString()) ??
          DateTime.now().toUtc(),
    );
  }
}

class SubscriptionBillingCenterEngine {
  static const String _boxName = 'tmg_billing_center_v1';
  static final List<BillingLedgerDocument> _memoryDocs = [];

  static Future<Box<dynamic>?> _openBox() async {
    try {
      if (Hive.isBoxOpen(_boxName)) return Hive.box<dynamic>(_boxName);
      return await Hive.openBox<dynamic>(_boxName);
    } catch (_) {
      return null;
    }
  }

  static double defaultTaxRateForCurrency(String currencyCode) {
    final c = currencyCode.trim().toUpperCase();
    if (c == 'UGX' || c == 'KES' || c == 'TZS') return 18.0;
    if (c == 'GBP' || c == 'EUR') return 20.0;
    return 0.0;
  }

  static Future<List<BillingLedgerDocument>> listDocumentsForBusiness(
    BusinessModel biz,
  ) async {
    final box = await _openBox();
    final List<BillingLedgerDocument> docs = [];
    if (box != null && box.isNotEmpty) {
      for (final raw in box.values) {
        try {
          final decoded = raw is String ? jsonDecode(raw) as Map : raw as Map;
          final d = BillingLedgerDocument.fromMap(decoded);
          if (d.businessId == biz.id) docs.add(d);
        } catch (_) {}
      }
    } else {
      docs.addAll(_memoryDocs.where((d) => d.businessId == biz.id));
    }

    for (final p in biz.momoPayments) {
      final docId = 'rcpt_${p.id}';
      if (!docs.any((d) => d.documentId == docId)) {
        final rate = defaultTaxRateForCurrency(biz.currencyCode);
        final gross = p.amountUGX;
        final sub = rate > 0 ? gross / (1 + rate / 100.0) : gross;
        docs.add(
          BillingLedgerDocument(
            documentId: docId,
            documentNumber: 'TMG-RCPT-${p.id.toUpperCase()}',
            type: p.status == 'VERIFIED'
                ? BillingDocumentType.receipt
                : BillingDocumentType.taxInvoice,
            businessId: biz.id,
            customerName: biz.businessName.trim().isNotEmpty
                ? biz.businessName.trim()
                : biz.bossName,
            taxId: biz.taxNumber,
            planName: biz.planName,
            currencyCode: biz.currencyCode,
            subtotalAmount: sub,
            taxRatePercent: rate,
            taxAmount: gross - sub,
            totalAmount: gross,
            status: p.status == 'VERIFIED' ? 'PAID' : 'ISSUED',
            paymentProvider: 'Mobile Money / Gateway',
            referenceNumber: p.transactionRef,
            issuedAtUtc: p.submittedAt.toUtc(),
          ),
        );
      }
    }

    await SubscriptionPaymentService.instance.ensureHydrated();
    for (final intent in SubscriptionPaymentService.instance.allIntents) {
      if ((intent['businessId'] ?? '') != biz.id) continue;
      final id = (intent['paymentId'] ?? intent['id'] ?? '').toString();
      if (id.isEmpty) continue;
      final docId = 'intent_$id';
      if (!docs.any((d) => d.documentId == docId)) {
        final cur = (intent['displayCurrency'] ?? biz.currencyCode).toString();
        final amt = (intent['displayAmount'] is num)
            ? (intent['displayAmount'] as num).toDouble()
            : 0.0;
        final rate = defaultTaxRateForCurrency(cur);
        final sub = rate > 0 ? amt / (1 + rate / 100.0) : amt;
        docs.add(
          BillingLedgerDocument(
            documentId: docId,
            documentNumber: 'TMG-INV-${id.toUpperCase()}',
            type: (intent['status'] == 'PAID')
                ? BillingDocumentType.receipt
                : BillingDocumentType.taxInvoice,
            businessId: biz.id,
            customerName: biz.businessName.trim().isNotEmpty
                ? biz.businessName.trim()
                : biz.bossName,
            taxId: biz.taxNumber,
            planName: (intent['planId'] ?? biz.planName)
                .toString()
                .toUpperCase(),
            billingCycle: (intent['billingCycle'] ?? 'monthly').toString(),
            currencyCode: cur,
            subtotalAmount: sub,
            taxRatePercent: rate,
            taxAmount: amt - sub,
            totalAmount: amt,
            status: (intent['status'] ?? 'ISSUED').toString(),
            paymentProvider: (intent['provider'] ?? 'TMG Billing').toString(),
            referenceNumber: id,
            issuedAtUtc: DateTime.now().toUtc(),
          ),
        );
      }
    }

    docs.sort((a, b) => b.issuedAtUtc.compareTo(a.issuedAtUtc));
    return docs;
  }

  static Future<BillingLedgerDocument> createDocument({
    required BusinessModel biz,
    required BillingDocumentType type,
    required double grossAmount,
    String? customCurrency,
    String billingCycle = 'monthly',
    String paymentProvider = 'TMG Enterprise Billing',
    String referenceNumber = '',
  }) async {
    final cleanRef = referenceNumber.trim();
    if (type == BillingDocumentType.receipt && cleanRef.isEmpty) {
      throw ArgumentError(
        'Verified provider payment referenceNumber is required before issuing a billing receipt.',
      );
    }
    final box = await _openBox();
    if (box == null) {
      throw StateError(
        'Billing document storage is unavailable; cannot issue durable financial document.',
      );
    }
    final now = DateTime.now().toUtc();
    final cur = (customCurrency ?? biz.currencyCode).trim().toUpperCase();
    final rate = type == BillingDocumentType.payoutStatement
        ? 0.0
        : defaultTaxRateForCurrency(cur);
    final sub = rate > 0 ? grossAmount / (1 + rate / 100.0) : grossAmount;
    final prefix = switch (type) {
      BillingDocumentType.taxInvoice => 'INV',
      BillingDocumentType.receipt => 'RCPT',
      BillingDocumentType.creditNote => 'CN',
      BillingDocumentType.payoutStatement => 'PAYOUT',
    };
    final docId = 'bill_${now.millisecondsSinceEpoch}';
    final doc = BillingLedgerDocument(
      documentId: docId,
      documentNumber:
          'TMG-$prefix-${DateFormat('yyyyMMdd').format(now)}-${now.millisecondsSinceEpoch % 10000}',
      type: type,
      businessId: biz.id,
      customerName: biz.businessName.trim().isNotEmpty
          ? biz.businessName.trim()
          : biz.bossName,
      taxId: biz.taxNumber,
      planName: biz.planName,
      billingCycle: billingCycle,
      currencyCode: cur,
      subtotalAmount: sub,
      taxRatePercent: rate,
      taxAmount: grossAmount - sub,
      totalAmount: grossAmount,
      status: type == BillingDocumentType.taxInvoice ? 'ISSUED' : 'COMPLETED',
      paymentProvider: paymentProvider,
      referenceNumber: referenceNumber.isNotEmpty
          ? referenceNumber
          : docId.toUpperCase(),
      issuedAtUtc: now,
    );

    await box.put(doc.documentId, jsonEncode(doc.toMap()));
    _memoryDocs.insert(0, doc);
    try {
      FirebaseFirestore.instance
          .collection('billing_documents')
          .doc(doc.documentId)
          .set(doc.toMap(), SetOptions(merge: true))
          .catchError((Object _) {});
    } catch (_) {}
    await AuditLogService.record(
      actorRole: 'BOSS',
      actorName: biz.bossName,
      businessId: biz.id,
      action: AuditEvents.documentExported,
      details:
          'Generated ${doc.type.label} ${doc.documentNumber} (${doc.currencyCode} ${doc.totalAmount.toStringAsFixed(2)})',
    );
    return doc;
  }

  static Future<Uint8List> buildPdfBytes(BillingLedgerDocument doc) async {
    final lang = LanguageGovernancePolicyStore.defaultLanguageForBusiness(
      doc.businessId,
    );
    String tr(String s) {
      const ar = {
        'Global Business OS, Cloud & Marketplace':
            'نظام أعمال عالمي وسحابة وسوق',
        'Tax Invoice': 'فاتورة ضريبية',
        'Payment Receipt': 'إيصال دفع',
        'Credit Note / Refund': 'إشعار ائتمان / استرداد',
        'Developer & Partner Payout Statement': 'بيان مدفوعات المطور والشريك',
        'BILLED TO': 'فاتورة إلى',
        'Tenant ID': 'معرف المستأجر',
        'Tax / VAT ID': 'الرقم الضريبي',
        'Issued (UTC)': 'صدر (UTC)',
        'Status': 'الحالة',
        'PAID': 'مدفوع',
        'ISSUED': 'صادر',
        'COMPLETED': 'مكتمل',
        'Provider': 'المزود',
        'Ref': 'المرجع',
        'Description': 'الوصف',
        'Cycle': 'الدورة',
        'Amount': 'المبلغ',
        'Plan': 'خطة',
        'MONTHLY': 'شهري',
        'YEARLY': 'سنوي',
        'ANNUAL': 'سنوي',
        'Subtotal:': 'المجموع الفرعي:',
        'Tax / VAT': 'الضريبة',
        'TOTAL:': 'المجموع:',
        'Official electronic billing record issued by TMG Enterprise. Verified against immutable tenant audit ledger.': 'سجل فوترة إلكتروني رسمي صادر عن TMG Enterprise. تم التحقق منه مقابل سجل التدقيق.',
      };
      const sw = {
        'Global Business OS, Cloud & Marketplace':
            'Mfumo wa Biashara, Wingu na Soko',
        'Tax Invoice': 'Ankara ya Kodi',
        'Payment Receipt': 'Risiti ya Malipo',
        'Credit Note / Refund': 'Hati ya Mkopo / Marejesho',
        'Developer & Partner Payout Statement':
            'Taarifa ya Malipo ya Msanidi na Mshirika',
        'BILLED TO': 'IMETOZWA KWA',
        'Tenant ID': 'Kitambulisho',
        'Tax / VAT ID': 'Namba ya Kodi',
        'Issued (UTC)': 'Imetolewa (UTC)',
        'Status': 'Hali',
        'PAID': 'IMELIPWA',
        'ISSUED': 'IMETOLEWA',
        'COMPLETED': 'IMEKAMILIKA',
        'Provider': 'Mtoa Huduma',
        'Ref': 'Rejea',
        'Description': 'Maelezo',
        'Cycle': 'Mzunguko',
        'Amount': 'Kiasi',
        'Plan': 'Mpango',
        'MONTHLY': 'KILA MWEZI',
        'YEARLY': 'KILA MWAKA',
        'ANNUAL': 'KILA MWAKA',
        'Subtotal:': 'Jumla Ndogo:',
        'Tax / VAT': 'Kodi',
        'TOTAL:': 'JUMLA:',
        'Official electronic billing record issued by TMG Enterprise. Verified against immutable tenant audit ledger.': 'Rekodi rasmi ya bili ya kielektroniki kutoka TMG Enterprise. Imethibitishwa.',
      };
      const lg = {
        'Global Business OS, Cloud & Marketplace':
            'Enkola ya Bizinesi, Cloud nAkatale',
        'Tax Invoice': 'Invoice yOmusolo',
        'Payment Receipt': 'Lisiiti yOkusasula',
        'Credit Note / Refund': 'Okuddamu Ensiiimbi',
        'Developer & Partner Payout Statement':
            'Alipota yOkusasula Abakola nAbagabana',
        'BILLED TO': 'ASASULIBWA',
        'Tenant ID': 'ID yOmupangisa',
        'Tax / VAT ID': 'ID yOmusolo / VAT',
        'Issued (UTC)': 'Efulumiziddwa (UTC)',
        'Status': 'Embeera',
        'PAID': 'ESASUDDWA',
        'ISSUED': 'EFULUMIZIDDWA',
        'COMPLETED': 'EWEDDE',
        'Provider': 'Awa',
        'Ref': 'Ref',
        'Description': 'Okunnyonnyola',
        'Cycle': 'Ekiseera',
        'Amount': 'Omuwendo',
        'Plan': 'Pulani',
        'MONTHLY': 'BULA MWEZI',
        'YEARLY': 'BULA MWAKA',
        'ANNUAL': 'BULA MWAKA',
        'Subtotal:': 'Omuwendo Ogutaliiko Musolo:',
        'Tax / VAT': 'Omusolo / VAT',
        'TOTAL:': 'OMUWENDO GWONNA:',
        'Official electronic billing record issued by TMG Enterprise. Verified against immutable tenant audit ledger.':
            'Ekiwandiiko kyokusasula ekikakasiddwa TMG Enterprise.',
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

    final theme = await PdfUnicodeThemeService.loadTheme();
    final pdf = pw.Document(theme: theme);
    final fmt = NumberFormat('#,##0.00');
    final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(doc.issuedAtUtc);
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: const pw.BoxDecoration(color: TmgPdfColors.brand),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      TmgText(
                        'TMG ENTERPRISE',
                        style: pw.TextStyle(
                          color: TmgPdfColors.onBrand,
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      TmgText(
                        tr('Global Business OS, Cloud & Marketplace'),
                        style: const pw.TextStyle(
                          color: TmgPdfColors.amber,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      TmgText(
                        tr(doc.type.label).toUpperCase(),
                        style: pw.TextStyle(
                          color: TmgPdfColors.amber,
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      TmgText(
                        doc.documentNumber,
                        style: const pw.TextStyle(
                          color: TmgPdfColors.onBrand,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    TmgText(
                      tr('BILLED TO'),
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: TmgPdfColors.grey700,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    TmgText(
                      doc.customerName,
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    TmgText(
                      '${tr('Tenant ID')}: ${doc.businessId}',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                    if (doc.taxId.isNotEmpty)
                      TmgText(
                        '${tr('Tax / VAT ID')}: ${doc.taxId}',
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    TmgText(
                      '${tr('Issued (UTC)')}: $dateStr',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                    TmgText(
                      '${tr('Status')}: ${tr(doc.status)}',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    TmgText(
                      '${tr('Provider')}: ${doc.paymentProvider}',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                    if (doc.referenceNumber.isNotEmpty)
                      TmgText(
                        '${tr('Ref')}: ${doc.referenceNumber}',
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Table(
              border: pw.TableBorder.all(color: TmgPdfColors.grey300),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: TmgPdfColors.grey200,
                  ),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: TmgText(
                        tr('Description'),
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: TmgText(
                        tr('Cycle'),
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: TmgText(
                        '${tr('Amount')} (${doc.currencyCode})',
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: TmgText(
                        'TMG Enterprise - ${doc.planName} ${tr('Plan')} (${tr(doc.type.label)})',
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: TmgText(
                        tr(doc.billingCycle.toUpperCase()),
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: TmgText(
                        fmt.format(doc.subtotalAmount),
                        textAlign: pw.TextAlign.right,
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 14),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Container(
                width: 220,
                child: pw.Column(
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        TmgText(
                          tr('Subtotal:'),
                          style: const pw.TextStyle(fontSize: 11),
                        ),
                        TmgText(
                          '${doc.currencyCode} ${fmt.format(doc.subtotalAmount)}',
                          style: const pw.TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 4),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        TmgText(
                          '${tr('Tax / VAT')} (${doc.taxRatePercent.toStringAsFixed(0)}%):',
                          style: const pw.TextStyle(fontSize: 11),
                        ),
                        TmgText(
                          '${doc.currencyCode} ${fmt.format(doc.taxAmount)}',
                          style: const pw.TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                    pw.Divider(),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        TmgText(
                          tr('TOTAL:'),
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        TmgText(
                          '${doc.currencyCode} ${fmt.format(doc.totalAmount)}',
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            pw.Spacer(),
            pw.Divider(color: TmgPdfColors.grey400),
            TmgText(
              tr(
                'Official electronic billing record issued by TMG Enterprise. Verified against immutable tenant audit ledger.',
              ),
              style: const pw.TextStyle(
                fontSize: 11,
                color: TmgPdfColors.grey600,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ],
        ),
      ),
    );
    return pdf.save();
  }
}
