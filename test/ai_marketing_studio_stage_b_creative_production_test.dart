import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:image/image.dart' as img;
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_creative_asset_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_image_generation_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_video_render_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_creative_asset.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_video_project.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_stage_b_');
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
    businessId: 'biz_stage_b',
    businessName: 'سوق الدوحة الطازج - Doha Fresh',
    tagline: 'جودة يومية طازجة',
    primaryHex: '#0A192F',
    accentHex: '#D4AF37',
    contactPhone: '+97470454450',
    updatedAtUtc: DateTime.utc(2026, 12, 25),
  );

  test('Stage B-1: Renders valid Arabic/RTL & multilingual promotional graphics preserving original script metadata', () async {
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_ar_rtl_01',
      businessId: 'biz_stage_b',
      platform: 'instagram_reels',
      language: 'ar',
      objective: 'Product Promotion',
      durationSeconds: 30,
    );
    final campaign = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );

    final asset = MarketingImageGenerationService.renderCampaignGraphic(
      campaign: campaign,
      brand: brand,
      aspectRatio: MarketingCreativeAspectRatio.square1x1,
      format: MarketingCreativeFormat.png,
      customHeadlineOverride: 'عروض نهاية الأسبوع الطازجة',
      previewScale: true,
    );

    expect(asset.headline, 'عروض نهاية الأسبوع الطازجة');
    expect(asset.bytes.length, greaterThan(500));
    final decoded = img.decodePng(asset.bytes);
    expect(decoded, isNotNull);
    expect(decoded!.width, 540);
    expect(decoded.height, 540);
  });

  test('Stage B-2: Persists and reopens tenant-isolated creative assets with SHA-256 verification', () async {
    final assetRepo = MarketingCreativeAssetRepository();
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_persist_01',
      businessId: 'biz_stage_b',
      platform: 'instagram_reels',
      language: 'en',
      objective: 'Product Promotion',
      durationSeconds: 30,
    );
    final campaign = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );
    final asset = MarketingImageGenerationService.renderCampaignGraphic(
      campaign: campaign,
      brand: brand,
      previewScale: true,
    );

    await assetRepo.saveAsset(asset);

    final loaded = await assetRepo.listAssets(
      businessId: 'biz_stage_b',
      campaignId: 'cmp_persist_01',
    );
    expect(loaded.length, 1);
    expect(loaded.first.assetId, asset.assetId);
    expect(loaded.first.sha256Hash, asset.sha256Hash);
    expect(loaded.first.bytes, asset.bytes);

    // Foreign tenant cannot read assets
    final foreignList = await assetRepo.listAssets(businessId: 'biz_other');
    expect(foreignList, isEmpty);
  });

  test('Stage B-3: Renders playable multi-frame motion promo package from campaign storyboard', () async {
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_motion_01',
      businessId: 'biz_stage_b',
      platform: 'tiktok',
      language: 'en',
      objective: 'Weekend Flash Offer',
      durationSeconds: 15,
    );
    final campaign = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );

    final rendered = MarketingVideoRenderService.renderMotionPromo(
      campaign: campaign,
      brand: brand,
      aspectRatio: MarketingCreativeAspectRatio.vertical9x16,
      previewScale: true,
    );

    expect(rendered.project.renderStatus, MarketingVideoRenderStatus.ready);
    expect(rendered.project.isPlayableReady, isTrue);
    expect(rendered.frameCount, campaign.scenes.length);
    expect(rendered.animatedBytes.length, greaterThan(1000));

    final decodedAnim = img.decodeGif(rendered.animatedBytes);
    expect(decodedAnim, isNotNull);
    expect(decodedAnim!.numFrames, campaign.scenes.length);
  });
}
