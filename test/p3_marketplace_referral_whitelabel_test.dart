import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/services/document_repository.dart';
import 'package:tmg_app/features/ai_center/services/quill_pdf_export_service.dart';
import 'package:tmg_app/features/platform_v2/domain/p3_ecosystem_models.dart';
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
    final store = TmgStore()..currentUserRole = 'BOSS';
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
    expect(p3.searchListings(query: 'GCC Cross-Border').any((l) => l.listingId == published.listingId), isTrue);

    final cloned = p3.cloneMarketplaceTemplateToWorkspace(
      user: bossUser,
      listing: published,
      activeCurrencyCode: 'QAR',
    );
    expect(cloned.error, isNull);
    expect(cloned.document!.contentPlainText, contains('Active Currency: QAR'));

    // 2. Referral & Affiliate Program: Track signup + 20% commission in canonical USD
    final refAcc = p3.referralAccountFor(uid: 'usr_partner_01', payoutCurrencyCode: 'QAR');
    expect(refAcc.referralCode, startsWith('TMG-'));
    await p3.recordReferralConversion(referralCode: refAcc.referralCode, paidPlanUsd: 99.0);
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
    expect(QuillPdfExportService.resolveEffectiveWatermark(), 'AL-NOOR CONFIDENTIAL');
  });
}