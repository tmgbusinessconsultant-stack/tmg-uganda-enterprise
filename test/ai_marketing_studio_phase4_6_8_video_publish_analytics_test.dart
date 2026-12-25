import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_publishing_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_campaign_metrics.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_creative_asset.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_video_project.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_p468_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  final brand = MarketingBrandProfile(
    businessId: 'biz_p468',
    businessName: 'Lusail Specialty Clinic',
    tagline: 'Precision Care Daily',
    primaryHex: '#0A192F',
    accentHex: '#D4AF37',
    contactPhone: '+97470454450',
    updatedAtUtc: DateTime.utc(2026, 12, 25),
  );

  Future<VerifiedMarketingActor?> bossResolver(String bizId) async =>
      VerifiedMarketingActor(
        uid: 'uid_boss_p468',
        businessId: bizId,
        role: EnterpriseRole.bossOwner,
      );

  test('Phase 4 (P1-02): Builds multi-clip video timeline project from campaign storyboard', () async {
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_vid_01',
      businessId: 'biz_p468',
      platform: 'instagram_reels',
      language: 'en',
      objective: 'Brand Awareness',
      durationSeconds: 30,
    );
    final campaign = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );

    final project = MarketingVideoProject.fromCampaign(
      campaign: campaign,
      aspectRatio: MarketingCreativeAspectRatio.vertical9x16,
    );
    expect(project.clips.length, campaign.scenes.length);
    expect(project.renderStatus, MarketingVideoRenderStatus.queued);
    expect(project.isPlayableReady, isFalse);
    expect(project.totalDurationSeconds, 30);
  });

  test('Stage A / Phase 6: Enforces actor authorization, approval hash, durable idempotency & provider receipt', () async {
    final repo = MarketingRepository(
      enableCloudSync: false,
      actorResolver: bossResolver,
    );
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_pub_01',
      businessId: 'biz_p468',
      platform: 'instagram_reels',
      language: 'en',
      objective: 'Brand Awareness',
      durationSeconds: 30,
    );
    final draft = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );

    const auth = MarketingPublishAuthorization(
      businessId: 'biz_p468',
      campaignId: 'cmp_pub_01',
      platform: 'instagram_reels',
      idempotencyKey: 'idem_pub_001',
    );

    // Unapproved draft must be rejected
    await expectLater(
      MarketingPublishingService.publishApprovedCampaign(
        campaign: draft,
        brand: brand,
        authorization: auth,
        actorResolver: bossResolver,
        adapter: ({
          required campaign,
          required brand,
          required authorization,
          required verifiedActor,
        }) async => 'ig_post_999',
      ),
      throwsA(isA<StateError>()),
    );

    final approved = await repo.approveCampaign(campaign: draft, brand: brand);
    expect(approved.hasValidApproval, isTrue);

    // Cashier (unauthorized role) must be rejected with RbacAccessDeniedException
    await expectLater(
      MarketingPublishingService.publishApprovedCampaign(
        campaign: approved,
        brand: brand,
        authorization: auth,
        actorResolver: (bizId) async => VerifiedMarketingActor(
          uid: 'uid_cashier_01',
          businessId: bizId,
          role: EnterpriseRole.workerCashier,
        ),
        adapter: ({
          required campaign,
          required brand,
          required authorization,
          required verifiedActor,
        }) async => 'ig_post_999',
      ),
      throwsA(isA<RbacAccessDeniedException>()),
    );

    // First authorized publish succeeds and persists durable idempotency receipt
    var adapterCalls = 0;
    final receipt = await MarketingPublishingService.publishApprovedCampaign(
      campaign: approved,
      brand: brand,
      authorization: auth,
      actorResolver: bossResolver,
      adapter:
          ({
            required campaign,
            required brand,
            required authorization,
            required verifiedActor,
          }) async {
            adapterCalls++;
            return 'ig_media_1798821001';
          },
    );
    expect(receipt.providerPublicationId, 'ig_media_1798821001');
    expect(receipt.publishedByUid, 'uid_boss_p468');
    expect(adapterCalls, 1);

    // Replay with identical idempotency key returns cached receipt without calling adapter again
    final replayReceipt =
        await MarketingPublishingService.publishApprovedCampaign(
          campaign: approved,
          brand: brand,
          authorization: auth,
          actorResolver: bossResolver,
          adapter:
              ({
                required campaign,
                required brand,
                required authorization,
                required verifiedActor,
              }) async {
                adapterCalls++;
                return 'should_not_run';
              },
        );
    expect(replayReceipt.providerPublicationId, 'ig_media_1798821001');
    expect(adapterCalls, 1);

    // Reusing same idempotency key for a different revision must fail closed
    final rev2 = approved.copyWith(revision: 2);
    await expectLater(
      MarketingPublishingService.publishApprovedCampaign(
        campaign: rev2,
        brand: brand,
        authorization: auth,
        actorResolver: bossResolver,
        adapter: ({
          required campaign,
          required brand,
          required authorization,
          required verifiedActor,
        }) async => 'should_not_run',
      ),
      throwsA(isA<StateError>()),
    );

    // firestore.rules enforces append-only marketing_publications
    final rules = File('firestore.rules').readAsStringSync();
    expect(
      rules,
      contains(
        'match /businesses/{businessId}/marketing_publications/{publicationId}',
      ),
    );
  });

  test('Phase 8: Verified campaign analytics shows No verified data available when unverified & computes CPL/ROAS when verified', () {
    final emptyMetrics = MarketingCampaignMetrics.unverified(
      businessId: 'biz_p468',
      campaignId: 'cmp_pub_01',
    );
    expect(emptyMetrics.hasVerifiedData, isFalse);
    expect(emptyMetrics.availabilityBanner, 'No verified data available');
    expect(emptyMetrics.costPerLead, isNull);
    expect(emptyMetrics.roas, isNull);

    final verifiedMetrics = MarketingCampaignMetrics(
      businessId: 'biz_p468',
      campaignId: 'cmp_pub_01',
      providerReceiptId: 'ig_media_1798821001',
      verifiedDataSource: 'Meta Graph Insights API',
      serverVerified: true,
      impressions: 12400,
      reach: 9800,
      clicks: 620,
      engagement: 890,
      leads: 40,
      conversions: 18,
      adSpend: 200,
      attributedRevenue: 1800,
      currency: 'QAR',
      syncedAtUtc: DateTime.utc(2026, 12, 25),
    );
    expect(verifiedMetrics.hasVerifiedData, isTrue);
    expect(verifiedMetrics.costPerLead, 5.0);
    expect(verifiedMetrics.roas, 9.0);
  });
}
