import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    await Hive.close();
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_phase0_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  final brand = MarketingBrandProfile(
    businessId: 'biz_p0',
    businessName: 'Doha Fresh Mart',
    contactPhone: '+97470454450',
    updatedAtUtc: DateTime.utc(2026, 12, 25),
  );

  test('P0-02: Offline fallback campaigns are explicitly marked as fallback drafts', () async {
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_fb_01',
      businessId: 'biz_p0',
      platform: 'instagram_reels',
      language: 'en',
      objective: 'Product Promotion',
      durationSeconds: 30,
    );

    final draft = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );

    expect(draft.isFallbackDraft, isTrue);
    expect(draft.generationSource, 'deterministic_fallback');
    expect(draft.hasValidApproval, isFalse);
  });

  test('P0-03: Human approval binds SHA-256 content hash and invalidates on any edit', () async {
    final repo = MarketingRepository(
      enableCloudSync: false,
      actorResolver: (bizId) async => VerifiedMarketingActor(
        uid: 'uid_owner_01',
        businessId: bizId,
        role: EnterpriseRole.bossOwner,
      ),
    );
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_hash_01',
      businessId: 'biz_p0',
      platform: 'instagram_reels',
      language: 'en',
      objective: 'Product Promotion',
      durationSeconds: 30,
    );

    final draft = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );
    await repo.saveCampaign(draft);

    final approved = await repo.approveCampaign(campaign: draft, brand: brand);
    expect(approved.status, MarketingCampaignStatus.approved);
    expect(approved.approvedByUid, 'uid_owner_01');
    expect(approved.approvedContentHash, isNotNull);
    expect(approved.hasValidApproval, isTrue);

    // Tampering with headline while keeping status=approved must throw
    final tampered = approved.copyWith(headline: 'Tampered Unapproved Price!');
    expect(tampered.hasValidApproval, isFalse);
    await expectLater(repo.saveCampaign(tampered), throwsA(isA<StateError>()));

    // Proper edit via withContentEdit invalidates approval cleanly
    final edited = approved.withContentEdit(
      headline: 'Updated Approved Headline',
    );
    expect(edited.status, MarketingCampaignStatus.needsReview);
    expect(edited.approvedByUid, isNull);
    expect(edited.approvedContentHash, isNull);
    expect(edited.hasValidApproval, isFalse);
  });

  test('P0-01: firestore.rules enforces tenant membership & approval hash for marketing collections', () {
    final rules = File('firestore.rules').readAsStringSync();
    expect(
      rules,
      contains('match /businesses/{businessId}/marketing_brands/{brandId}'),
    );
    expect(
      rules,
      contains(
        'match /businesses/{businessId}/marketing_campaigns/{campaignId}',
      ),
    );
    expect(
      rules,
      contains('request.resource.data.approvedContentHash is string'),
    );
  });
}
