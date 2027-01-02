import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/enterprise_effectiveness_scorecard.dart';
import 'package:tmg_app/services/customers/customer_service_hub_engine.dart';
import 'package:tmg_app/services/exports/receipt_print_service.dart';

void main() {
  setUpAll(() {
    Hive.init(Directory.systemTemp.createTempSync('tmg_p931b_').path);
  });
  setUp(() {
    AdoptionTelemetryStore.resetForTesting();
  });
  group(
    'Phase 9.3.1 Phase B (v3.62.0): Swahili (sw) & Luganda (lg) Governance',
    () {
      test('1. SupportedLanguage & LanguageLocaleProfile support sw & lg across UGX, KES, TZS & RWF', () {
        expect(SupportedLanguage.tryParse('sw'), SupportedLanguage.swahili);
        expect(SupportedLanguage.tryParse('sw_KE'), SupportedLanguage.swahili);
        expect(SupportedLanguage.tryParse('lg'), SupportedLanguage.luganda);
        expect(SupportedLanguage.tryParse('lg_UG'), SupportedLanguage.luganda);
        final swKe = LanguageLocaleProfile.resolveForCurrency(
          language: SupportedLanguage.swahili,
          currencyCode: 'KES',
        );
        expect(swKe.localeCode, 'sw_KE');
        expect(swKe.isRtl, isFalse);
        final swRw = LanguageLocaleProfile.resolveForCurrency(
          language: SupportedLanguage.swahili,
          currencyCode: 'RWF',
        );
        expect(swRw.localeCode, 'sw_RW');
        final lgUg = LanguageLocaleProfile.resolveForCurrency(
          language: SupportedLanguage.luganda,
          currencyCode: 'UGX',
        );
        expect(lgUg.localeCode, 'lg_UG');
      });
      test('2. Conservative Luganda detection requires >=2 markers while Swahili triggers on safe markers', () {
        // Single mixed Luganda word in English sentence MUST NOT force Luganda
        expect(
          LanguagePrecedenceEngine.detectFromText('Webale for the invoice'),
          SupportedLanguage.english,
        );
        // >= 2 Luganda markers -> high confidence luganda
        expect(
          LanguagePrecedenceEngine.detectFromText(
            'Gyebale ko mwattu, lisiiti yange eri ludda wa?',
          ),
          SupportedLanguage.luganda,
        );
        // Swahili safe marker -> swahili
        expect(
          LanguagePrecedenceEngine.detectFromText(
            'Habari, tafadhali nitumie risiti yangu',
          ),
          SupportedLanguage.swahili,
        );
      });
      test(
        '3. Explicit Rwanda (RWF -> +250) & East Africa phone normalization',
        () {
          expect(
            GlobalPhoneNormalizationEngine.normalize(
              '0788123456',
              currencyCode: 'RWF',
            ),
            '250788123456',
          );
          expect(
            GlobalPhoneNormalizationEngine.normalize(
              '788123456',
              currencyCode: 'RWF',
            ),
            '250788123456',
          );
          expect(
            GlobalPhoneNormalizationEngine.normalize(
              '0772123456',
              currencyCode: 'UGX',
            ),
            '256772123456',
          );
          expect(
            GlobalPhoneNormalizationEngine.normalize(
              '0712345678',
              currencyCode: 'KES',
            ),
            '254712345678',
          );
          expect(
            GlobalPhoneNormalizationEngine.normalize(
              '0754123456',
              currencyCode: 'TZS',
            ),
            '255754123456',
          );
        },
      );
      test('4. Verified Swahili & Luganda regulated templates & localized East Africa receipts', () {
        final kampalaBiz = BusinessModel(
          id: 'biz_kla_01',
          bossName: 'TMG Kampala Mart',
          phone: '+256772123456',
          businessType: BusinessType.retail,
          planName: 'Enterprise',
          currencyCode: 'UGX',
          defaultLanguage: 'lg',
          defaultLocale: 'lg_UG',
          monthlyFeeUGX: 0,
          amountPaidUGX: 0,
          branches: const [],
        );
        final nairobiBiz = BusinessModel(
          id: 'biz_nbo_01',
          bossName: 'TMG Nairobi Hub',
          phone: '+254712345678',
          businessType: BusinessType.retail,
          planName: 'Enterprise',
          currencyCode: 'KES',
          defaultLanguage: 'sw',
          defaultLocale: 'sw_KE',
          monthlyFeeUGX: 0,
          amountPaidUGX: 0,
          branches: const [],
        );
        final lgCustomer = CustomerModel(
          id: 'cust_ug',
          businessId: 'biz_kla_01',
          name: 'Nakato',
          phone: '0772123456',
          preferredLanguage: 'lg',
          lastVisitAt: DateTime(2026, 11, 30),
        );
        final lgDraft =
            AiCustomerCommunicationAssistant.draftRegulatedCustomerMessage(
              biz: kampalaBiz,
              customer: lgCustomer,
              templateKey: 'refund_guidance',
              referenceCode: 'UG-2026-101',
            );
        expect(lgDraft.messageBody, contains('Gyebale ko Nakato'));
        expect(
          lgDraft.messageBody,
          contains('Okuzzaayo oba okukyusa ebintu kukkirizibwa mu nnaku 7'),
        );
        expect(lgDraft.launchUri.toString(), startsWith('https://wa.me/'));
        final swCustomer = CustomerModel(
          id: 'cust_ke',
          businessId: 'biz_nbo_01',
          name: 'Amina',
          phone: '0712345678',
          preferredLanguage: 'sw',
          lastVisitAt: DateTime(2026, 11, 30),
        );
        final swDraft =
            AiCustomerCommunicationAssistant.draftRegulatedCustomerMessage(
              biz: nairobiBiz,
              customer: swCustomer,
              templateKey: 'payment_reminder',
              referenceCode: 'KE-2026-202',
              amountDue: 15000,
            );
        expect(swDraft.messageBody, contains('Habari Amina'));
        expect(swDraft.messageBody, contains('Ukumbusho wa kirafiki'));
        expect(swDraft.launchUri.toString(), startsWith('https://wa.me/'));
        final receipt = PosReceiptModel(
          id: 'rcp_ea_1',
          receiptNumber: 'EA-2026-500',
          businessId: 'biz_kla_01',
          branchId: 'b1',
          branchName: 'Kampala Central',
          cashierName: 'Sarah',
          customerName: 'Nakato',
          customerPhone: '0772123456',
          items: const [
            ReceiptLineItem(
              itemId: 'i1',
              name: 'Sugar 1kg',
              quantity: 2,
              unitPriceUGX: 5000,
            ),
          ],
          subtotalUGX: 10000,
          finalTotalUGX: 10000,
          createdAt: DateTime(2026, 11, 30, 13, 0),
        );
        final swReceiptText =
            ReceiptPrintService.buildLocalizedWhatsAppReceiptText(
              business: nairobiBiz,
              receipt: receipt,
              language: SupportedLanguage.swahili,
            );
        expect(swReceiptText, contains('RISITI RASMI YA MAUZO'));
        expect(swReceiptText, contains('JUMLA ILIYOLIPWA'));
        final lgReceiptText =
            ReceiptPrintService.buildLocalizedWhatsAppReceiptText(
              business: kampalaBiz,
              receipt: receipt,
              language: SupportedLanguage.luganda,
            );
        expect(lgReceiptText, contains('LISIITI ENTONGOLE'));
        expect(lgReceiptText, contains('OMUWENDO GWONNA OGUSASUDDWA'));
      });
      test('5. AdoptionTelemetryStore & EnterpriseEffectivenessScorecard track EN, AR, SW, LG individually', () async {
        AdoptionTelemetryStore.recordLanguageUsage(
          language: SupportedLanguage.english,
        );
        AdoptionTelemetryStore.recordLanguageUsage(
          language: SupportedLanguage.arabic,
        );
        AdoptionTelemetryStore.recordLanguageUsage(
          language: SupportedLanguage.swahili,
        );
        AdoptionTelemetryStore.recordLanguageUsage(
          language: SupportedLanguage.luganda,
        );
        final snap = await EnterpriseEffectivenessScorecard.evaluate(
          'BIZ-EA-01',
        );
        expect(snap.englishAdoptionPercent, 25.0);
        expect(snap.arabicAdoptionPercent, 25.0);
        expect(snap.swahiliAdoptionPercent, 25.0);
        expect(snap.lugandaAdoptionPercent, 25.0);
      });
    },
  );
}
