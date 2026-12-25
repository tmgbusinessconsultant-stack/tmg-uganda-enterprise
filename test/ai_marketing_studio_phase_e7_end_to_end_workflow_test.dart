import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_media_repository.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_template_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_video_timeline_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_end_to_end_pipeline.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_unicode_graphic_renderer.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_creative_asset.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_render_job.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_video_timeline.dart';
import 'package:tmg_app/features/ai_marketing_studio/presentation/widgets/marketing_video_studio_workspace.dart';

Uint8List _sampleFoodPhotoBytes() {
  final image = img.Image(width: 400, height: 400);
  img.fill(image, color: img.ColorRgba8(180, 95, 30, 255));
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _sampleVoiceoverWavBytes() {
  return Uint8List.fromList([
    0x52,
    0x49,
    0x46,
    0x46,
    0x24,
    0x00,
    0x00,
    0x00,
    0x57,
    0x41,
    0x56,
    0x45,
    0x66,
    0x6D,
    0x74,
    0x20,
  ]);
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_e7_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  final brand = MarketingBrandProfile(
    businessId: 'biz_e7_doha',
    businessName: 'Al Corniche Grill Doha',
    tagline: 'Fresh Charcoal Shawarma & Mixed Grill',
    primaryHex: '#0A192F',
    accentHex: '#D4AF37',
    contactPhone: '+97470454450',
    updatedAtUtc: DateTime.utc(2026, 12, 25),
  );

  testWidgets(
    'Phase E7-1: Complete customer journey (Template -> Media Import -> Campaign -> Timeline -> Unicode Graphic -> SRT -> Verified MP4 -> Reopen -> RBAC Approval)',
    (tester) async {
      final mediaRepo = MarketingMediaRepository(storageRootOverride: tempDir);
      const tlRepo = MarketingVideoTimelineRepository();
      final campRepo = MarketingRepository(
        enableCloudSync: false,
        actorResolver: (bizId) async => VerifiedMarketingActor(
          uid: 'uid_boss_doha',
          businessId: bizId,
          role: EnterpriseRole.bossOwner,
          isActiveMember: true,
        ),
      );
      final template = MarketingTemplateRepository.templates.first;

      final mockRenderServer = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'ok': true,
            'job': {
              'jobId': 'mp4_e7_01',
              'businessId': body['businessId'],
              'campaignId': body['campaignId'],
              'status': 'READY',
              'outputMp4Url': '/api/marketing/render-mp4/mp4_e7_01/download?businessId=biz_e7_doha',
              'probe': {
                'verified': true,
                'container': 'mp4',
                'videoCodec': 'h264',
                'audioCodec': 'aac',
                'widthPx': 540,
                'heightPx': 960,
                'durationSeconds': 19.0,
                'fileSizeBytes': 245120,
                'sha256Hash': 'b' * 64,
              },
            },
          }),
          200,
        );
      });

      final pkg = await tester.runAsync(
        () => MarketingEndToEndPipeline.produceCompleteVideoAd(
          brand: brand,
          template: template,
          campaignId: 'cmp_e7_full_01',
          language: 'en',
          idempotencyKey: 'idem_e7_full_01',
          renderBackendBaseUrl: 'https://onrender.com',
          firebaseIdToken: 'jwt_e7_owner',
          importedFiles: [
            (
              fileName: 'shawarma_plate.png',
              bytes: _sampleFoodPhotoBytes(),
              durationMs: 4000,
            ),
            (
              fileName: 'arabic_voiceover.wav',
              bytes: _sampleVoiceoverWavBytes(),
              durationMs: 15000,
            ),
          ],
          preset: MarketingMp4Preset.mobilePreview,
          mediaRepository: mediaRepo,
          timelineRepository: tlRepo,
          campaignRepository: campRepo,
          httpClient: mockRenderServer,
        ),
      );

      expect(pkg, isNotNull);
      expect(pkg!.isCompleteAndVerified, isTrue);
      expect(pkg.mp4RenderResult.hasVerifiedMp4, isTrue);
      expect(pkg.synchronizedSrt, contains('00:00:00,000 -->'));
      expect(pkg.timeline.audioClips.length, 1);

      // Boss RBAC Approval seals SHA-256 hash
      final approved = await tester.runAsync(
        () => campRepo.approveCampaign(campaign: pkg.campaign, brand: brand),
      );
      expect(approved!.hasValidApproval, isTrue);

      // Simulate full app restart & verify imported media + timeline + approved campaign reopen cleanly
      await tester.runAsync(() async {
        await Hive.close();
        Hive.init(tempDir.path);
        await Hive.openBox<String>('tmg_marketing_studio_v1');
      });

      final reopenedMedia = await tester.runAsync(
        () => mediaRepo.listAssets(businessId: 'biz_e7_doha'),
      );
      final reopenedTimeline = await tester.runAsync(
        () => tlRepo.loadTimeline(
          businessId: 'biz_e7_doha',
          campaignId: 'cmp_e7_full_01',
        ),
      );
      final reopenedCampaigns = await tester.runAsync(
        () => campRepo.listCampaigns(businessId: 'biz_e7_doha'),
      );

      expect(reopenedMedia!.length, 2);
      expect(reopenedTimeline, isNotNull);
      expect(reopenedCampaigns!.first.hasValidApproval, isTrue);
    },
  );

  testWidgets(
    'Phase E7-2: Proves genuine interior Arabic text glyph pixel differences (excluding borders/stripes)',
    (tester) async {
      const arTextA =
          '\u0639\u0631\u0636 \u0627\u0644\u062F\u0648\u062D\u0629 \u0627\u0644\u0630\u0647\u0628\u064A 50%';
      const arTextB =
          '\u062E\u0635\u0645 \u062E\u0627\u0635 \u0644\u0644\u0639\u0627\u0626\u0644\u0627\u062A \u0627\u0644\u064A\u0648\u0645';

      final now = DateTime.utc(2026, 12, 25);
      final baseCampaign = MarketingCampaign(
        campaignId: 'cmp_glyph_diff',
        businessId: 'biz_e7_doha',
        title: 'Arabic Glyph Verification',
        objective: 'Arabic Glyph Verification',
        platform: 'instagram_reels',
        language: 'ar',
        headline: arTextA,
        caption: 'QAR 45',
        whatsappMessage: 'Order now',
        callToAction: 'Order Now',
        scenes: const [],
        status: MarketingCampaignStatus.draft,
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      final imgA = await tester.runAsync(
        () => MarketingUnicodeGraphicRenderer.renderUnicodeGraphic(
          campaign: baseCampaign,
          brand: brand,
          aspectRatio: MarketingCreativeAspectRatio.square1x1,
          previewScale: true,
        ),
      );
      final imgB = await tester.runAsync(
        () => MarketingUnicodeGraphicRenderer.renderUnicodeGraphic(
          campaign: baseCampaign.copyWith(headline: arTextB),
          brand: brand,
          aspectRatio: MarketingCreativeAspectRatio.square1x1,
          previewScale: true,
        ),
      );

      final decA = img.decodePng(imgA!.bytes)!;
      final decB = img.decodePng(imgB!.bytes)!;

      int interiorDiffPixels = 0;
      for (int y = 110; y < 380; y++) {
        for (int x = 90; x < 440; x++) {
          final pA = decA.getPixel(x, y);
          final pB = decB.getPixel(x, y);
          if (pA.r != pB.r || pA.g != pB.g || pA.b != pB.b) {
            interiorDiffPixels++;
          }
        }
      }
      expect(interiorDiffPixels, greaterThan(400));
    },
  );

  testWidgets(
    'Phase E7-3: MarketingVideoStudioWorkspace connects Media Library tap directly to Timeline Editor',
    (tester) async {
      final mediaRepo = MarketingMediaRepository(storageRootOverride: tempDir);
      final asset = await tester.runAsync(
        () => mediaRepo.importBytes(
          businessId: 'biz_e7_ws',
          originalFileName: 'coffee_cup.png',
          bytes: _sampleFoodPhotoBytes(),
        ),
      );

      final controller = MarketingVideoTimelineController(
        initialTimeline: MarketingVideoTimeline(
          timelineId: 'tl_ws_01',
          businessId: 'biz_e7_ws',
          campaignId: 'cmp_ws_01',
          videoClips: const [
            MarketingTimelineClip(
              clipId: 'c1',
              title: 'Intro',
              durationMs: 3000,
            ),
          ],
          updatedAtUtc: DateTime.utc(2026, 12, 25),
        ),
      );

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MarketingVideoStudioWorkspace(
                  businessId: 'biz_e7_ws',
                  brand: brand,
                  timelineController: controller,
                  mediaRepository: mediaRepo,
                ),
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pump();

      expect(controller.current.videoClips.length, 1);
      await tester.tap(find.byKey(Key('media_asset_card_${asset!.assetId}')));
      await tester.pump();
      expect(controller.current.videoClips.length, 2);
    },
  );
}
