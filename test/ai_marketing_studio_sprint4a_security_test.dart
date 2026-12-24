import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/services/campaign_validation_service.dart';
import 'package:tmg_app/models/catalog_item_model.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    await Hive.close();
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_s4a_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Sprint 4A: Security & Data Integrity Hardening (Issues A-E)', () {
    final brand = MarketingBrandProfile(
      businessId: 'biz_sec_01',
      businessName: 'Doha Luxury Oud',
      contactPhone: '+97470454450',
      updatedAtUtc: DateTime.utc(2026, 12, 23),
    );

    final validScene = const CampaignScene(
      startSeconds: 0,
      endSeconds: 15,
      visualDirection: 'Luxury bottle showcase',
      voiceover: 'Discover Doha Luxury Oud for 250 QAR.',
      onScreenText: '250 QAR',
    );

    test('Issue A: Unauthenticated or unauthorized reviewer cannot approve campaigns', () async {
      final unauthRepo = MarketingRepository(
        enableCloudSync: false,
        actorResolver: (_) async => null,
      );
      final unauthorizedRepo = MarketingRepository(
        enableCloudSync: false,
        actorResolver: (bizId) async => VerifiedMarketingActor(
          uid: 'uid_cashier_1',
          businessId: bizId,
          role: EnterpriseRole.workerCashier,
        ),
      );

      final now = DateTime.utc(2026, 12, 23);
      final cmp = MarketingCampaign(
        campaignId: 'cmp_sec_1',
        businessId: 'biz_sec_01',
        status: MarketingCampaignStatus.generated,
        title: 'Oud Promo',
        platform: 'instagram_reels',
        language: 'en',
        durationSeconds: 15,
        headline: 'Doha Luxury Oud Royal Blend',
        caption: 'Get yours for 250 QAR from Doha Luxury Oud.',
        callToAction: 'WhatsApp +97470454450',
        scenes: [validScene],
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      await expectLater(
        unauthRepo.approveCampaign(campaign: cmp, brand: brand),
        throwsStateError,
      );
      await expectLater(
        unauthorizedRepo.approveCampaign(campaign: cmp, brand: brand),
        throwsA(isA<RbacAccessDeniedException>()),
      );
    });

    test('Issue D: Editing approved campaign invalidates prior approval and resets status to needsReview', () async {
      final authRepo = MarketingRepository(
        enableCloudSync: false,
        actorResolver: (bizId) async => VerifiedMarketingActor(
          uid: 'uid_boss_01',
          businessId: bizId,
          role: EnterpriseRole.bossOwner,
        ),
      );
      final now = DateTime.utc(2026, 12, 23);
      final cmp = MarketingCampaign(
        campaignId: 'cmp_sec_edit',
        businessId: 'biz_sec_01',
        status: MarketingCampaignStatus.generated,
        title: 'Oud Promo',
        platform: 'instagram_reels',
        language: 'en',
        durationSeconds: 15,
        headline: 'Doha Luxury Oud Royal Blend',
        caption: 'Get yours for 250 QAR from Doha Luxury Oud.',
        callToAction: 'WhatsApp +97470454450',
        scenes: [validScene],
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      final approved = await authRepo.approveCampaign(
        campaign: cmp,
        brand: brand,
      );
      expect(approved.status, MarketingCampaignStatus.approved);
      expect(approved.approvedByUid, 'uid_boss_01');
      expect(approved.approvedAtUtc, isNotNull);

      final edited = approved.withContentEdit(
        headline: 'Edited Headline After Approval',
      );
      expect(edited.status, MarketingCampaignStatus.needsReview);
      expect(edited.approvedByUid, isNull);
      expect(edited.approvedAtUtc, isNull);
    });

    test('Issue E: Quality Engine blocks conflicting secondary prices even when verified price is present', () {
      final snap = MarketingProductSnapshot.fromCatalogItem(
        CatalogItemModel(
          id: 'itm_oud_1',
          businessId: 'biz_sec_01',
          branchId: 'br_1',
          name: 'Royal Oud 100ml',
          sellingPriceUGX: 250,
          currencyCode: 'QAR',
        ),
        businessId: 'biz_sec_01',
      );

      final now = DateTime.utc(2026, 12, 23);
      final sneakyAd = MarketingCampaign(
        campaignId: 'cmp_sneaky_price',
        businessId: 'biz_sec_01',
        status: MarketingCampaignStatus.generated,
        title: 'Sneaky Discount Ad',
        platform: 'tiktok',
        language: 'en',
        durationSeconds: 15,
        headline: 'Doha Luxury Oud Flash Deal',
        caption: 'Regular price 250 QAR - Today only 25 QAR!',
        callToAction: 'WhatsApp +97470454450',
        productSnapshot: snap,
        scenes: [validScene],
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      final report = CampaignValidationService.evaluate(
        campaign: sneakyAd,
        brand: brand,
      );
      expect(report.passedDeterministicChecks, isFalse);
      expect(
        report.blockingErrors.any((e) => e.contains('Conflicting price claim')),
        isTrue,
      );
    });
  });
}
