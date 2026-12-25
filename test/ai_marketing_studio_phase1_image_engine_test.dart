import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:image/image.dart' as img;
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_image_generation_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/contracts/marketing_workspace.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_creative_asset.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/presentation/widgets/marketing_studio_tab.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_p1_img_');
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
    businessId: 'biz_img_01',
    businessName: 'Doha Fresh Mart',
    tagline: 'Daily Freshness',
    primaryHex: '#0A192F',
    accentHex: '#D4AF37',
    contactPhone: '+97470454450',
    updatedAtUtc: DateTime.utc(2026, 12, 25),
  );

  test('P1-01: Renders valid decodable PNG and JPEG promotional graphics in all 3 aspect ratios', () async {
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_gfx_01',
      businessId: 'biz_img_01',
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

    for (final ratio in MarketingCreativeAspectRatio.values) {
      final pngAsset = MarketingImageGenerationService.renderCampaignGraphic(
        campaign: campaign,
        brand: brand,
        aspectRatio: ratio,
        format: MarketingCreativeFormat.png,
      );
      expect(pngAsset.bytes.length, greaterThan(500));
      expect(pngAsset.sha256Hash.length, 64);
      final decodedPng = img.decodePng(pngAsset.bytes);
      expect(decodedPng, isNotNull);
      expect(decodedPng!.width, ratio.widthPx);
      expect(decodedPng.height, ratio.heightPx);
    }

    final jpgAsset = MarketingImageGenerationService.renderCampaignGraphic(
      campaign: campaign,
      brand: brand,
      aspectRatio: MarketingCreativeAspectRatio.square1x1,
      format: MarketingCreativeFormat.jpeg,
    );
    final decodedJpg = img.decodeJpg(jpgAsset.bytes);
    expect(decodedJpg, isNotNull);
    expect(decodedJpg!.width, 1080);
    expect(decodedJpg.height, 1080);
  });

  test(
    'P1-01: Rejects cross-tenant brand/campaign mismatch on graphic generation',
    () async {
      const req = MarketingCampaignRequest(
        campaignId: 'cmp_gfx_02',
        businessId: 'biz_img_01',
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
      final foreignBrand = MarketingBrandProfile(
        businessId: 'biz_other_99',
        businessName: 'Other Tenant',
        updatedAtUtc: DateTime.utc(2026, 12, 25),
      );

      expect(
        () => MarketingImageGenerationService.renderCampaignGraphic(
          campaign: campaign,
          brand: foreignBrand,
        ),
        throwsStateError,
      );
    },
  );

  testWidgets(
    'P1-03: MarketingStudioTab generates and displays real promotional graphic preview',
    (tester) async {
      final workspace = BuyerMarketingWorkspaceAdapter(
        businessId: 'biz_img_01',
        businessName: 'Doha Fresh Mart',
        contactPhone: '+97470454450',
        currencyCode: 'QAR',
        userId: 'uid_owner_01',
        userRoleCode: 'BOSS',
        canGenerateCampaign: true,
        canApproveCampaign: true,
      );
      final repo = MarketingRepository(enableCloudSync: false);
      const req = MarketingCampaignRequest(
        campaignId: 'cmp_ui_gfx_01',
        businessId: 'biz_img_01',
        platform: 'instagram_reels',
        language: 'en',
        objective: 'Product Promotion',
        durationSeconds: 30,
      );

      await tester.runAsync(() async {
        final campaign = await MarketingAiService.generateCampaign(
          request: req,
          brand: brand,
          forceOffline: true,
        );
        await repo.saveBrandProfile(brand);
        await repo.saveCampaign(campaign);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MarketingStudioTab(
                workspace: workspace,
                market: MarketConfig.globalConfig,
                repositoryOverride: repo,
                forceOfflineMode: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      final genBtn = find.byKey(const Key('marketing_generate_graphic_button'));
      expect(genBtn, findsOneWidget);
      await tester.ensureVisible(genBtn);
      await tester.pump();

      await tester.tap(genBtn);
      await tester.pump();

      expect(
        find.byKey(const Key('marketing_generated_graphic_preview')),
        findsOneWidget,
      );
      expect(find.textContaining('540x540 PNG'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
