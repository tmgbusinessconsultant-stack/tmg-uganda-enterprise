import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';

void main() {
  late Directory tempDir;
  late MarketingRepository repo;

  setUpAll(() async {
    await Hive.close();
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_repo_');
    Hive.init(tempDir.path);
  });

  setUp(() {
    repo = MarketingRepository(
      enableCloudSync: false,
      actorResolver: (bizId) async => VerifiedMarketingActor(
        uid: 'uid_owner_01',
        businessId: bizId,
        role: EnterpriseRole.bossOwner,
      ),
    );
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Sprint 2: MarketingRepository Persistence, Tenant Isolation & Approval Gate', () {
    test(
      'Brand profile persists per tenant without leaking across businesses',
      () async {
        final brandA = MarketingBrandProfile(
          businessId: 'biz_alpha',
          businessName: 'Alpha Bakery Doha',
          tagline: 'Fresh Every Morning',
          preferredLanguage: 'ar',
          contactPhone: '+97450001111',
          updatedAtUtc: DateTime.utc(2026, 12, 23),
        );
        await repo.saveBrandProfile(brandA);

        final loadedA = await repo.getBrandProfile(
          businessId: 'biz_alpha',
          defaultBusinessName: 'Fallback',
        );
        final loadedB = await repo.getBrandProfile(
          businessId: 'biz_beta',
          defaultBusinessName: 'Beta Electronics',
        );

        expect(loadedA.businessName, 'Alpha Bakery Doha');
        expect(loadedA.preferredLanguage, 'ar');
        expect(loadedB.businessName, 'Beta Electronics');
        expect(loadedB.contactPhone, isEmpty);
      },
    );

    test('Campaign list is strictly isolated per businessId and supports revision duplication', () async {
      final now = DateTime.utc(2026, 12, 23);
      final cmpA = MarketingCampaign(
        campaignId: 'cmp_a1',
        businessId: 'biz_alpha',
        status: MarketingCampaignStatus.generated,
        title: 'Ramadan Croissant Box',
        platform: 'instagram_reels',
        language: 'en',
        headline: 'Fresh Croissants by Alpha Bakery Doha',
        caption: 'Order now on WhatsApp!',
        callToAction: 'Message +97450001111',
        scenes: const [
          CampaignScene(
            startSeconds: 0,
            endSeconds: 10,
            visualDirection: 'Warm bakery tray',
            voiceover: 'Fresh croissants baked daily.',
            onScreenText: 'Alpha Bakery Doha',
          ),
        ],
        createdAtUtc: now,
        updatedAtUtc: now,
      );
      final cmpB = MarketingCampaign(
        campaignId: 'cmp_b1',
        businessId: 'biz_beta',
        status: MarketingCampaignStatus.draft,
        title: 'Beta Phone Deal',
        platform: 'tiktok',
        language: 'en',
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      await repo.saveCampaign(cmpA);
      await repo.saveCampaign(cmpB);

      final listA = await repo.listCampaigns(businessId: 'biz_alpha');
      expect(listA.map((c) => c.campaignId), ['cmp_a1']);

      final rev2 = await repo.duplicateAsRevision(
        source: cmpA,
        newCampaignId: 'cmp_a2',
      );
      expect(rev2.revision, 2);
      expect(rev2.status, MarketingCampaignStatus.draft);
      expect(rev2.approvedByUid, isNull);

      final updatedListA = await repo.listCampaigns(businessId: 'biz_alpha');
      expect(updatedListA.length, 2);
    });

    test('Approval gate blocks invalid campaigns and records reviewer UID for valid campaigns', () async {
      final brand = await repo.getBrandProfile(
        businessId: 'biz_alpha',
        defaultBusinessName: 'Alpha Bakery Doha',
      );
      final now = DateTime.utc(2026, 12, 23);

      final invalidCmp = MarketingCampaign(
        campaignId: 'cmp_invalid',
        businessId: 'biz_alpha',
        status: MarketingCampaignStatus.generated,
        title: 'Broken Ad',
        platform: 'tiktok',
        language: 'en',
        headline: '',
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      await expectLater(
        repo.approveCampaign(campaign: invalidCmp, brand: brand),
        throwsStateError,
      );

      final validCmp = MarketingCampaign(
        campaignId: 'cmp_valid',
        businessId: 'biz_alpha',
        status: MarketingCampaignStatus.generated,
        title: 'Valid Ad',
        platform: 'instagram_reels',
        language: 'en',
        headline: 'Morning Pastries at Alpha Bakery Doha',
        caption: 'Taste fresh pastries crafted at Alpha Bakery Doha.',
        callToAction: 'Call +97450001111',
        scenes: const [
          CampaignScene(
            startSeconds: 0,
            endSeconds: 15,
            visualDirection: 'Pouring coffee beside fresh pastries',
            voiceover: 'Start your morning at Alpha Bakery Doha.',
            onScreenText: 'Alpha Bakery Doha',
          ),
        ],
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      final approved = await repo.approveCampaign(
        campaign: validCmp,
        brand: brand,
      );
      expect(approved.status, MarketingCampaignStatus.approved);
      expect(approved.approvedByUid, 'uid_owner_01');
      expect(approved.qualityReport?.passedDeterministicChecks, isTrue);
    });
  });
}
