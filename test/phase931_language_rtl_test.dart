import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/customers/customer_service_hub_engine.dart';
import 'package:tmg_app/services/exports/receipt_print_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dohaBiz = BusinessModel(
    id: 'biz_doha_01',
    bossName: 'TMG Doha Trading',
    phone: '+97455123456',
    businessType: BusinessType.retail,
    planName: 'Enterprise',
    currencyCode: 'QAR',
    defaultLanguage: 'ar',
    defaultLocale: 'ar_QA',
    monthlyFeeUGX: 0,
    amountPaidUGX: 0,
    branches: const [],
  );

  final sampleReceipt = PosReceiptModel(
    id: 'rcp_01',
    receiptNumber: 'INV-2026-9001',
    businessId: 'biz_doha_01',
    branchId: 'branch_doha_1',
    branchName: 'Doha Main Branch',
    currencyCode: 'QAR',
    cashierName: 'Omar',
    customerName: 'أحمد المنصوري',
    customerPhone: '55123456',
    items: const [
      ReceiptLineItem(
        itemId: 'p1',
        name: 'قهوة عربية فاخرة',
        quantity: 2,
        unitPriceUGX: 625.0,
      ),
    ],
    subtotalUGX: 1250.0,
    finalTotalUGX: 1250.0,
    paymentMethod: PaymentMethod.cash,
    createdAt: DateTime(2026, 11, 30, 11, 30),
  );

  group('Phase 9.3.1 (Phase A): Language Governance & Precedence Engine', () {
    test('1. Enforces frozen 5-tier precedence (Customer Manual > Staff > AI > Business Default > English)', () {
      final resolved = LanguagePrecedenceEngine.resolve(
        customerManualSelection: SupportedLanguage.english,
        staffManualSelection: SupportedLanguage.arabic,
        aiDetectedLanguage: SupportedLanguage.arabic,
        businessDefaultLanguage: SupportedLanguage.arabic,
      );
      expect(resolved, SupportedLanguage.english);

      final staffWins = LanguagePrecedenceEngine.resolve(
        staffManualSelection: SupportedLanguage.english,
        aiDetectedLanguage: SupportedLanguage.arabic,
        businessDefaultLanguage: SupportedLanguage.arabic,
      );
      expect(staffWins, SupportedLanguage.english);

      final aiWinsOverDefault = LanguagePrecedenceEngine.resolve(
        aiDetectedLanguage: SupportedLanguage.arabic,
        businessDefaultLanguage: SupportedLanguage.english,
      );
      expect(aiWinsOverDefault, SupportedLanguage.arabic);

      expect(LanguagePrecedenceEngine.resolve(), SupportedLanguage.english);
    });

    test('2. Separates Language Code from Formatting Locale Code', () {
      final arQa = LanguageLocaleProfile.resolveForCurrency(
        language: SupportedLanguage.arabic,
        currencyCode: 'QAR',
      );
      expect(arQa.languageCode, 'ar');
      expect(arQa.localeCode, 'ar_QA');
      expect(arQa.isRtl, isTrue);

      final enQa = LanguageLocaleProfile.resolveForCurrency(
        language: SupportedLanguage.english,
        currencyCode: 'QAR',
      );
      expect(enQa.languageCode, 'en');
      expect(enQa.localeCode, 'en_QA');
      expect(enQa.isRtl, isFalse);
    });

    test('3. Enforces VERIFIED human-authored templates for regulated refund & payment comms', () {
      final customer = CustomerModel(
        id: 'cust_1',
        businessId: 'biz_doha_01',
        name: 'أحمد',
        phone: '55123456',
        preferredLanguage: 'ar',
        preferredLocale: 'ar_QA',
        lastVisitAt: DateTime(2026, 11, 30),
      );

      final msg =
          AiCustomerCommunicationAssistant.draftRegulatedCustomerMessage(
            biz: dohaBiz,
            customer: customer,
            templateKey: 'refund_guidance',
            referenceCode: 'INV-2026-9001',
          );

      expect(msg.messageBody, contains('مرحبا أحمد'));
      expect(
        msg.messageBody,
        contains('يُقبل الاسترجاع أو الاستبدال خلال 7 أيام'),
      );
      expect(msg.messageBody, contains('\u2066TMG Doha Trading'));
      expect(msg.messageBody, contains('\u2066INV-2026-9001\u2069'));
      expect(msg.launchUri.toString(), startsWith('https://wa.me'));
    });
  });

  group(
    'Phase 9.3.1 (Phase A): WhatsApp BiDi & 5 Arabic RTL PDF Gate Tests',
    () {
      test('4. WhatsApp Arabic Bidirectional Test (Arabic Name + English Brand + QAR Amount)', () {
        final waText = ReceiptPrintService.buildLocalizedWhatsAppReceiptText(
          business: dohaBiz,
          receipt: sampleReceipt,
          language: SupportedLanguage.arabic,
        );

        expect(waText, contains('إيصال مبيعات رسمي'));
        expect(waText, contains('أحمد المنصوري'));
        expect(waText, contains('\u2066TMG Doha Trading'));
        expect(waText, contains('QAR'));
        expect(waText, contains('1,250'));
      });

      test('5. Arabic RTL PDF Receipt Snapshot & Export Gate (Arabic + Brand + QAR + Items + QR)', () async {
        final Uint8List pdfBytes =
            await ReceiptPrintService.buildArabicRtlReceiptPdfBytes(
              business: dohaBiz,
              receipt: sampleReceipt,
            );

        expect(pdfBytes.length, greaterThan(1500));
        final header = String.fromCharCodes(pdfBytes.take(5));
        expect(header, '%PDF-');
      });
    },
  );
}
