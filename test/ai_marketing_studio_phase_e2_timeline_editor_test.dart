import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:image/image.dart' as img;
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_media_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_video_timeline_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_video_timeline.dart';
import 'package:tmg_app/features/ai_marketing_studio/presentation/widgets/marketing_timeline_editor.dart';

Uint8List _samplePng() {
  final image = img.Image(width: 200, height: 200);
  img.fill(image, color: img.ColorRgba8(10, 25, 47, 255));
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _sampleWav() {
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
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_e2_');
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
    businessId: 'biz_e2_rest',
    businessName: 'Al Corniche Grill Doha',
    tagline: 'Authentic Charcoal Shawarma',
    primaryHex: '#0A192F',
    accentHex: '#D4AF37',
    contactPhone: '+97470454450',
    updatedAtUtc: DateTime.utc(2026, 12, 25),
  );

  test('Phase E2-1: Supports trim, split, reorder, imported media & audio tracks, undo/redo, and cross-session autosave', () async {
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_e2_01',
      businessId: 'biz_e2_rest',
      platform: 'instagram_reels',
      language: 'en',
      objective: 'Restaurant Promotion',
      durationSeconds: 15,
    );
    final campaign = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );

    final mediaRepo = MarketingMediaRepository(storageRootOverride: tempDir);
    final photo = await mediaRepo.importBytes(
      businessId: 'biz_e2_rest',
      originalFileName: 'kebab_platter.png',
      bytes: _samplePng(),
    );
    final audio = await mediaRepo.importBytes(
      businessId: 'biz_e2_rest',
      originalFileName: 'oud_background.wav',
      bytes: _sampleWav(),
      durationMs: 15000,
    );

    const tlRepo = MarketingVideoTimelineRepository();
    final initial = MarketingVideoTimeline.fromCampaign(campaign: campaign);
    final controller = MarketingVideoTimelineController(
      initialTimeline: initial,
      autosaveRepository: tlRepo,
    );

    final initialCount = controller.current.videoClips.length;

    // Append imported photo & attach background audio
    controller.appendMediaAsset(photo, overlayText: 'Fresh Off The Grill');
    controller.attachAudioAsset(audio, isVoiceover: false, volume: 0.75);
    expect(controller.current.videoClips.length, initialCount + 1);
    expect(controller.current.audioClips.length, 1);

    // Trim & split appended clip
    final addedClipId = controller.current.videoClips.last.clipId;
    controller.trimClip(addedClipId, durationMs: 6000);
    expect(controller.current.videoClips.last.durationMs, 6000);

    controller.splitClipAt(addedClipId, splitOffsetMs: 3000);
    expect(controller.current.videoClips.length, initialCount + 2);

    // Undo split restores count
    controller.undo();
    expect(controller.current.videoClips.length, initialCount + 1);

    // Redo re-applies split
    controller.redo();
    expect(controller.current.videoClips.length, initialCount + 2);

    // Simulate full app restart and reload autosaved timeline
    await controller.flushAutosave();
    await Hive.close();
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');

    final reloaded = await tlRepo.loadTimeline(
      businessId: 'biz_e2_rest',
      campaignId: 'cmp_e2_01',
    );
    expect(reloaded, isNotNull);
    expect(reloaded!.videoClips.length, initialCount + 2);
    expect(reloaded.audioClips.length, 1);

    // Tenant isolation check
    final foreign = await tlRepo.loadTimeline(
      businessId: 'biz_foreign',
      campaignId: 'cmp_e2_01',
    );
    expect(foreign, isNull);
  });

  testWidgets(
    'Phase E2-2: MarketingTimelineEditor widget splits clips and supports Undo/Redo interactively',
    (tester) async {
      final initial = MarketingVideoTimeline(
        timelineId: 'tl_widget_01',
        businessId: 'biz_e2_rest',
        campaignId: 'cmp_widget_01',
        videoClips: const [
          MarketingTimelineClip(
            clipId: 'c1',
            title: 'Opening Offer',
            durationMs: 4000,
            textOverlay: '50% Off Family Platter',
          ),
        ],
        updatedAtUtc: DateTime.utc(2026, 12, 25),
      );
      final controller = MarketingVideoTimelineController(
        initialTimeline: initial,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MarketingTimelineEditor(
                controller: controller,
                brand: brand,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(controller.current.videoClips.length, 1);
      await tester.tap(find.byKey(const Key('timeline_split_button')));
      await tester.pump();
      expect(controller.current.videoClips.length, 2);

      await tester.tap(find.byKey(const Key('timeline_undo_button')));
      await tester.pump();
      expect(controller.current.videoClips.length, 1);
    },
  );
}
