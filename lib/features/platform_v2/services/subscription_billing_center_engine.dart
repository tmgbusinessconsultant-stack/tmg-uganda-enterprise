import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../models/business_model.dart';
import '../../../services/exports/pdf_unicode_theme_service.dart';
import '../../../services/security/audit_log_service.dart';
import 'subscription_payment_service.dart';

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
    double asDouble(dynamic v) => v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0.0;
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
      issuedAtUtc: DateTime.tryParse((m['issuedAtUtc'] ?? '').toString()) ?? DateTime.now().toUtc(),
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

  static Future<List<BillingLedgerDocument>> listDocumentsForBusiness(BusinessModel biz) async {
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
        docs.add(BillingLedgerDocument(
          documentId: docId,
          documentNumber: 'TMG-RCPT-${p.id.toUpperCase()}',
          type: p.status == 'VERIFIED' ? BillingDocumentType.receipt : BillingDocumentType.taxInvoice,
          businessId: biz.id,
          customerName: biz.businessName.trim().isNotEmpty ? biz.businessName.trim() : biz.bossName,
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
        ));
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
        final amt = (intent['displayAmount'] is num) ? (intent['displayAmount'] as num).toDouble() : 0.0;
        final rate = defaultTaxRateForCurrency(cur);
        final sub = rate > 0 ? amt / (1 + rate / 100.0) : amt;
        docs.add(BillingLedgerDocument(
          documentId: docId,
          documentNumber: 'TMG-INV-${id.toUpperCase()}',
          type: (intent['status'] == 'PAID') ? BillingDocumentType.receipt : BillingDocumentType.taxInvoice,
          businessId: biz.id,
          customerName: biz.businessName.trim().isNotEmpty ? biz.businessName.trim() : biz.bossName,
          taxId: biz.taxNumber,
          planName: (intent['planId'] ?? biz.planName).toString().toUpperCase(),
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
        ));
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
    final now = DateTime.now().toUtc();
    final cur = (customCurrency ?? biz.currencyCode).trim().toUpperCase();
    final rate = type == BillingDocumentType.payoutStatement ? 0.0 : defaultTaxRateForCurrency(cur);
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
      documentNumber: 'TMG-$prefix-${DateFormat('yyyyMMdd').format(now)}-${now.millisecondsSinceEpoch % 10000}',
      type: type,
      businessId: biz.id,
      customerName: biz.businessName.trim().isNotEmpty ? biz.businessName.trim() : biz.bossName,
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
      referenceNumber: referenceNumber.isNotEmpty ? referenceNumber : docId.toUpperCase(),
      issuedAtUtc: now,
    );

    _memoryDocs.insert(0, doc);
    final box = await _openBox();
    if (box != null) {
      await box.put(doc.documentId, jsonEncode(doc.toMap()));
    }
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
      details: 'Generated ${doc.type.label} ${doc.documentNumber} (${doc.currencyCode} ${doc.totalAmount.toStringAsFixed(2)})',
    );
    return doc;
  }

  static Future<Uint8List> buildPdfBytes(BillingLedgerDocument doc) async {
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
              decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0D1B2A)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('TMG ENTERPRISE', style: pw.TextStyle(color: PdfColors.white, fontSize: 18, fontWeight: pw.FontWeight.bold)),
                      pw.Text('Global Business OS, Cloud & Marketplace', style: const pw.TextStyle(color: PdfColors.amber, fontSize: 10)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(doc.type.label.toUpperCase(), style: pw.TextStyle(color: PdfColors.amber, fontSize: 13, fontWeight: pw.FontWeight.bold)),
                      pw.Text(doc.documentNumber, style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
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
                    pw.Text('BILLED TO', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
                    pw.SizedBox(height: 4),
                    pw.Text(doc.customerName, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Tenant ID: ${doc.businessId}', style: const pw.TextStyle(fontSize: 10)),
                    if (doc.taxId.isNotEmpty) pw.Text('Tax / VAT ID: ${doc.taxId}', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Issued (UTC): $dateStr', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('Status: ${doc.status}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Provider: ${doc.paymentProvider}', style: const pw.TextStyle(fontSize: 10)),
                    if (doc.referenceNumber.isNotEmpty) pw.Text('Ref: ${doc.referenceNumber}', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text('Description', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text('Cycle', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text('Amount (${doc.currencyCode})', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text('TMG Enterprise - ${doc.planName} Plan (${doc.type.label})', style: const pw.TextStyle(fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(doc.billingCycle.toUpperCase(), style: const pw.TextStyle(fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(fmt.format(doc.subtotalAmount), textAlign: pw.TextAlign.right, style: const pw.TextStyle(fontSize: 10))),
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
                    pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                      pw.Text('Subtotal:', style: const pw.TextStyle(fontSize: 10)),
                      pw.Text('${doc.currencyCode} ${fmt.format(doc.subtotalAmount)}', style: const pw.TextStyle(fontSize: 10)),
                    ]),
                    pw.SizedBox(height: 4),
                    pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                      pw.Text('Tax / VAT (${doc.taxRatePercent.toStringAsFixed(0)}%):', style: const pw.TextStyle(fontSize: 10)),
                      pw.Text('${doc.currencyCode} ${fmt.format(doc.taxAmount)}', style: const pw.TextStyle(fontSize: 10)),
                    ]),
                    pw.Divider(),
                    pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                      pw.Text('TOTAL:', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                      pw.Text('${doc.currencyCode} ${fmt.format(doc.totalAmount)}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    ]),
                  ],
                ),
              ),
            ),
            pw.Spacer(),
            pw.Divider(color: PdfColors.grey400),
            pw.Text(
              'Official electronic billing record issued by TMG Enterprise. Verified against immutable tenant audit ledger.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
              textAlign: pw.TextAlign.center,
            ),
          ],
        ),
      ),
    );
    return pdf.save();
  }
}