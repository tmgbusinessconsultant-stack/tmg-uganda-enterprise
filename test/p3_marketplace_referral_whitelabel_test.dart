import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/services/document_repository.dart';
import 'package:tmg_app/features/ai_center/services/quill_pdf_export_service.dart';
import 'package:tmg_app/features/platform_v2/domain/p3_ecosystem_models.dart';
import 'package:tmg_app/features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:tmg_app/features/platform_v2/services/tmg_p3_ecosystem_service.dart';
import 'package:tmg_app/features/platform_v2/services/tmg_platform_v2_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('tmg_p3_ecosystem_');
    Hive.init(dir.path);
    await TmgPlatformV2Service.instance.ensureHydrated();
    await DocumentRepository.instance.ensureHydrated();
    await TmgP3EcosystemService.instance.ensureHydrated();
  });

  test('P3 Global Ecosystem: Currency-Neutral Template Marketplace, Referral/Affiliate Commissions & Enterprise White-Label', () async {
    final p3 = TmgP3EcosystemService.instance;
    final v2 = TmgPlatformV2Service.instance;
    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    final biz = store.activeBusiness;
    final bossUser = TmgUserContext.fromStore(store);

    // 1. Public Template Store: Publish & Clone with active currency (QAR)
    final published = await p3.publishMarketplaceTemplate(
      author: bossUser,
      title: 'GCC Cross-Border Consulting Retainer',
      category: 'Legal',
      description: 'Bilingual-ready retainer agreement with milestone billing.',
      plainText: 'CONSULTING RETAINER AGREEMENT\n1. Scope\n2. Monthly Retainer & Milestone Fees',
      priceUsd: 0.0,
    );
    expect(
      p3
          .searchListings(query: 'GCC Cross-Border')
          .any((l) => l.listingId == published.listingId),
      isTrue,
    );

    final cloned = p3.cloneMarketplaceTemplateToWorkspace(
      user: bossUser,
      listing: published,
      activeCurrencyCode: 'QAR',
    );
    expect(cloned.error, isNull);
    expect(cloned.document!.contentPlainText, contains('Active Currency: QAR'));

    // 2. Referral & Affiliate Program: Track signup + 20% commission in canonical USD
    final refAcc = p3.referralAccountFor(
      uid: 'usr_partner_01',
      payoutCurrencyCode: 'QAR',
    );
    expect(refAcc.referralCode, startsWith('TMG-'));
    await p3.recordReferralConversion(
      referralCode: refAcc.referralCode,
      paidPlanUsd: 99.0,
    );
    expect(refAcc.referredSignups, 1);
    expect(refAcc.paidConversions, 1);
    expect(refAcc.earningsUsd, closeTo(19.8, 0.01));

    // 3. Enterprise White-Label Branding updates PDF watermark dynamically
    v2.bindLegacyBusinessUser(
      businessId: biz.id,
      fullName: biz.bossName,
      phone: biz.phone,
      planName: 'Enterprise',
      currencyCode: 'QAR',
      countryCode: 'QA',
    );
    final wlErr = await p3.saveWhiteLabelConfig(
      workspaceId: biz.id,
      config: EnterpriseWhiteLabelConfig(
        workspaceId: biz.id,
        brandName: 'Al-Noor Advisory Group',
        customDomain: 'docs.alnooradvisory.qa',
        customPdfWatermark: 'AL-NOOR CONFIDENTIAL',
        hideTmgBranding: true,
      ),
    );
    expect(wlErr, isNull);
    expect(
      QuillPdfExportService.resolveEffectiveWatermark(),
      'AL-NOOR CONFIDENTIAL',
    );
  });

  test('Buyer My Sent RFQs: Live Status Mapping (PENDING, ACCEPTED, CONVERTED) & Direct Seller Contact Parsing', () {
    final pendingRfq = MarketplaceRfqRecord.fromFirestore('RFQ-1001', {
      'rfqId': 'RFQ-1001',
      'sellerBusinessId': 'biz_seller_01',
      'sellerName': 'Kampala Wholesale Hub',
      'sellerWhatsappPhone': '+256700123456',
      'currency': 'UGX',
      'totalAmount': 450000,
      'status': 'NEW',
      'items': [
        {
          'productId': 'p1',
          'productName': 'Cooking Oil 20L',
          'quantity': 3,
          'unitPrice': 150000,
          'lineTotal': 450000,
        },
      ],
      'createdAtUtc': '2026-11-28T06:00:00Z',
    });
    expect(pendingRfq.buyerDisplayStatus, 'PENDING');
    expect(pendingRfq.sellerWhatsappPhone, '+256700123456');
    expect(pendingRfq.itemCount, 1);

    final acceptedRfq = MarketplaceRfqRecord.fromFirestore('RFQ-1002', {
      'rfqId': 'RFQ-1002',
      'sellerBusinessId': 'biz_seller_01',
      'sellerName': 'Kampala Wholesale Hub',
      'currency': 'UGX',
      'totalAmount': 450000,
      'status': 'CONFIRMED',
    });
    expect(acceptedRfq.buyerDisplayStatus, 'ACCEPTED');

    final convertedRfq = MarketplaceRfqRecord.fromFirestore('RFQ-1003', {
      'rfqId': 'RFQ-1003',
      'sellerBusinessId': 'biz_seller_01',
      'sellerName': 'Kampala Wholesale Hub',
      'currency': 'UGX',
      'totalAmount': 450000,
      'status': 'CONVERTED',
      'convertedReceiptId': 'REC-9981',
    });
    expect(convertedRfq.buyerDisplayStatus, 'CONVERTED');
    expect(convertedRfq.convertedReceiptId, 'REC-9981');

    // Verify In-App Real-Time RFQ Chat message deserialization
    final chatMsg = MarketplaceRfqMessage.fromFirestore('MSG-5001', {
      'senderBusinessId': 'biz_seller_01',
      'senderName': 'Kampala Wholesale Hub',
      'senderRole': 'SELLER',
      'text':
          'Confirmed stock. Delivery to Doha or Kampala ready within 48 hours.',
      'sentAtUtc': '2026-11-28T07:15:00Z',
    });
    expect(chatMsg.senderRole, 'SELLER');
    expect(chatMsg.text, contains('Confirmed stock'));
  });
}
