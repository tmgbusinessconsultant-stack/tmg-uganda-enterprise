import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_s4c_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
  });

  tearDownAll(() {
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group('Sprint 4C: RBAC Approval Enforcement & Firestore Rules Structure', () {
    final brand = MarketingBrandProfile(
      businessId: 'biz_auth_01',
      businessName: 'Al Khor Roastery',
      contactPhone: '+97455551234',
      updatedAtUtc: DateTime.utc(2026, 12, 24),
    );

    MarketingCampaign validCampaign() {
      final now = DateTime.utc(2026, 12, 24);
      return MarketingCampaign(
        campaignId: 'cmp_auth_1',
        businessId: 'biz_auth_01',
        status: MarketingCampaignStatus.generated,
        title: 'Arabic Coffee Blend',
        platform: 'instagram_reels',
        language: 'en',
        durationSeconds: 15,
        headline: 'Fresh Roast at Al Khor Roastery',
        caption: 'Visit Al Khor Roastery today for freshly roasted beans.',
        callToAction: 'WhatsApp +97455551234',
        scenes: const [
          CampaignScene(
            startSeconds: 0,
            endSeconds: 15,
            visualDirection: 'Pouring fresh roasted beans',
            voiceover: 'Experience Al Khor Roastery today.',
            onScreenText: 'Al Khor Roastery',
          ),
        ],
        createdAtUtc: now,
        updatedAtUtc: now,
      );
    }

    test('Cashier (WORKER), Auditor, and External Partner are denied campaign approval via RBAC', () async {
      for (final deniedRole in <EnterpriseRole>[
        EnterpriseRole.workerCashier,
        EnterpriseRole.auditorReadOnly,
        EnterpriseRole.externalPartner,
      ]) {
        final repo = MarketingRepository(
          enableCloudSync: false,
          actorResolver: (bizId) async => VerifiedMarketingActor(
            uid: 'uid_${deniedRole.code}',
            businessId: bizId,
            role: deniedRole,
          ),
        );

        await expectLater(
          repo.approveCampaign(campaign: validCampaign(), brand: brand),
          throwsA(isA<RbacAccessDeniedException>()),
        );
      }
    });

    test(
      'Cross-tenant actor and inactive member are denied approval',
      () async {
        final foreignRepo = MarketingRepository(
          enableCloudSync: false,
          actorResolver: (_) async => const VerifiedMarketingActor(
            uid: 'uid_foreign_boss',
            businessId: 'biz_other_99',
            role: EnterpriseRole.bossOwner,
          ),
        );
        await expectLater(
          foreignRepo.approveCampaign(campaign: validCampaign(), brand: brand),
          throwsStateError,
        );

        final suspendedRepo = MarketingRepository(
          enableCloudSync: false,
          actorResolver: (bizId) async => VerifiedMarketingActor(
            uid: 'uid_suspended_boss',
            businessId: bizId,
            role: EnterpriseRole.bossOwner,
            isActiveMember: false,
          ),
        );
        await expectLater(
          suspendedRepo.approveCampaign(
            campaign: validCampaign(),
            brand: brand,
          ),
          throwsStateError,
        );
      },
    );

    test('Archived or failed campaigns cannot be approved directly', () async {
      final ownerRepo = MarketingRepository(
        enableCloudSync: false,
        actorResolver: (bizId) async => VerifiedMarketingActor(
          uid: 'uid_owner_ok',
          businessId: bizId,
          role: EnterpriseRole.bossOwner,
        ),
      );

      final archived = validCampaign().copyWith(
        status: MarketingCampaignStatus.archived,
      );
      await expectLater(
        ownerRepo.approveCampaign(campaign: archived, brand: brand),
        throwsStateError,
      );
    });

    test('firestore.rules enforces explicit tenant-isolated marketing_campaigns & marketing_brands rules', () {
      final rulesText = File('firestore.rules').readAsStringSync();
      expect(rulesText, contains('match /marketing_brands/{brandId}'));
      expect(rulesText, contains('match /marketing_campaigns/{campaignId}'));
      expect(
        rulesText,
        contains("hasTenantPermission(businessId, 'documents.approve')"),
      );
      expect(
        rulesText,
        contains('request.resource.data.approvedByUid == request.auth.uid'),
      );
      expect(
        rulesText,
        contains('request.resource.data.businessId == businessId'),
      );
    });
  });
}
