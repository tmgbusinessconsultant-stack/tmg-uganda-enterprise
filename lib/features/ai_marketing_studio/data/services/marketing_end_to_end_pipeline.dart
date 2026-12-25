import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_media_asset.dart';
import '../../domain/models/marketing_models.dart';
import '../../domain/models/marketing_render_job.dart';
import '../../domain/models/marketing_template.dart';
import '../../domain/models/marketing_video_timeline.dart';
import '../repositories/marketing_media_repository.dart';
import '../repositories/marketing_repository.dart';
import '../repositories/marketing_video_timeline_repository.dart';
import 'marketing_ai_service.dart';
import 'marketing_cloud_render_service.dart';
import 'marketing_subtitle_service.dart';
import 'marketing_unicode_graphic_renderer.dart';

class EndToEndVideoProductionPackage {
  final MarketingCampaign campaign;
  final MarketingVideoTimeline timeline;
  final MarketingCreativeAsset coverGraphic;
  final String synchronizedSrt;
  final MarketingRenderResult mp4RenderResult;

  const EndToEndVideoProductionPackage({
    required this.campaign,
    required this.timeline,
    required this.coverGraphic,
    required this.synchronizedSrt,
    required this.mp4RenderResult,
  });

  bool get isCompleteAndVerified =>
      mp4RenderResult.hasVerifiedMp4 &&
      coverGraphic.bytes.isNotEmpty &&
      synchronizedSrt.trim().isNotEmpty;
}

class MarketingEndToEndPipeline {
  const MarketingEndToEndPipeline._();

  /// Executes the complete customer production flow:
  /// Template -> Offline Customer Media Import -> AI Campaign -> Timeline Assembly ->
  /// Shaped Unicode Cover Graphic -> Synchronized SRT -> Verified H.264+AAC MP4 Export.
  static Future<EndToEndVideoProductionPackage> produceCompleteVideoAd({
    required MarketingBrandProfile brand,
    required MarketingTemplate template,
    required String campaignId,
    required String language,
    required String idempotencyKey,
    required String renderBackendBaseUrl,
    required String firebaseIdToken,
    List<({String fileName, Uint8List bytes, int? durationMs})> importedFiles =
        const [],
    MarketingMp4Preset preset = MarketingMp4Preset.vertical9x16,
    MarketingMediaRepository? mediaRepository,
    MarketingVideoTimelineRepository? timelineRepository,
    MarketingRepository? campaignRepository,
    http.Client? httpClient,
  }) async {
    final cleanBiz = brand.businessId.trim();
    if (cleanBiz.isEmpty) {
      throw StateError(
        'Valid businessId is required for end-to-end production.',
      );
    }

    final mRepo = mediaRepository ?? const MarketingMediaRepository();
    final tRepo =
        timelineRepository ?? const MarketingVideoTimelineRepository();
    final cRepo =
        campaignRepository ?? MarketingRepository(enableCloudSync: false);

    // 1. Import offline customer photos/videos/audio
    final importedAssets = <MarketingMediaAsset>[];
    for (final file in importedFiles) {
      final asset = await mRepo.importBytes(
        businessId: cleanBiz,
        originalFileName: file.fileName,
        bytes: file.bytes,
        durationMs: file.durationMs,
      );
      importedAssets.add(asset);
    }

    // 2. Generate grounded AI campaign from selected template
    final request = MarketingCampaignRequest(
      campaignId: campaignId.trim(),
      businessId: cleanBiz,
      platform: template.defaultPlatform,
      language: language.trim().isEmpty ? 'en' : language.trim(),
      objective: template.objective,
      customOfferNotes: template.visualDirectionHint,
      durationSeconds: template.defaultDurationSeconds,
    );
    final campaign = await MarketingAiService.generateCampaign(
      request: request,
      brand: brand,
      forceOffline: true,
    );
    await cRepo.saveCampaign(campaign);

    // 3. Build editable multi-track timeline & attach imported customer media
    final controller = MarketingVideoTimelineController(
      initialTimeline: MarketingVideoTimeline.fromCampaign(
        campaign: campaign,
        aspectRatio: preset == MarketingMp4Preset.square1x1
            ? MarketingCreativeAspectRatio.square1x1
            : preset == MarketingMp4Preset.landscape16x9
            ? MarketingCreativeAspectRatio.landscape16x9
            : MarketingCreativeAspectRatio.vertical9x16,
      ),
      autosaveRepository: tRepo,
    );

    for (final asset in importedAssets) {
      if (asset.mediaType == MarketingMediaType.audio) {
        controller.attachAudioAsset(asset, isVoiceover: true);
      } else {
        controller.appendMediaAsset(asset, overlayText: campaign.headline);
      }
    }
    await controller.flushAutosave();

    // 4. Render shaped Unicode / Arabic RTL cover graphic
    final coverGraphic =
        await MarketingUnicodeGraphicRenderer.renderUnicodeGraphic(
          campaign: campaign,
          brand: brand,
          aspectRatio: controller.current.aspectRatio,
          format: MarketingCreativeFormat.png,
          previewScale: preset == MarketingMp4Preset.mobilePreview,
        );

    // 5. Generate synchronized SubRip (.srt) subtitles
    final srt = MarketingSubtitleService.generateSrtFromTimeline(
      controller.current,
    );

    // 6. Render & verify H.264 + AAC .mp4 video
    final mp4Result = await MarketingCloudRenderService.renderVerifiedMp4(
      renderBackendBaseUrl: renderBackendBaseUrl,
      firebaseIdToken: firebaseIdToken,
      campaign: campaign,
      brand: brand,
      timeline: controller.current,
      idempotencyKey: idempotencyKey,
      preset: preset,
      httpClient: httpClient,
    );

    return EndToEndVideoProductionPackage(
      campaign: campaign,
      timeline: controller.current,
      coverGraphic: coverGraphic,
      synchronizedSrt: srt,
      mp4RenderResult: mp4Result,
    );
  }
}
