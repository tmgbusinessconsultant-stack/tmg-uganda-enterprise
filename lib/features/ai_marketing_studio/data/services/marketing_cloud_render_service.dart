import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_models.dart';
import '../../domain/models/marketing_render_job.dart';
import '../../domain/models/marketing_video_timeline.dart';
import 'marketing_image_generation_service.dart';

class MarketingCloudRenderService {
  const MarketingCloudRenderService._();

  /// Renders a MarketingVideoTimeline into a verified H.264 + AAC .mp4 via the
  /// authenticated TMG Render Backend (/api/marketing/render-mp4).
  /// Only returns MarketingRenderLifecycleState.ready after independent probe verification.
  static Future<MarketingRenderResult> renderVerifiedMp4({
    required String renderBackendBaseUrl,
    required String firebaseIdToken,
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
    required MarketingVideoTimeline timeline,
    required String idempotencyKey,
    MarketingMp4Preset preset = MarketingMp4Preset.vertical9x16,
    http.Client? httpClient,
  }) async {
    final cleanBiz = campaign.businessId.trim();
    final cleanCampaign = campaign.campaignId.trim();
    final cleanToken = firebaseIdToken.trim();
    final cleanBase = renderBackendBaseUrl.trim().replaceAll(
      RegExp(r'/+$'),
      '',
    );

    if (cleanBiz.isEmpty ||
        cleanBiz != brand.businessId.trim() ||
        cleanBiz != timeline.businessId.trim()) {
      throw StateError('Cross-tenant mismatch rejected before MP4 rendering.');
    }
    if (cleanToken.isEmpty) {
      throw StateError(
        'Authenticated Firebase ID token is required for MP4 rendering.',
      );
    }
    if (timeline.videoClips.isEmpty) {
      throw StateError('Cannot render an empty video timeline.');
    }

    final aspectRatio = preset == MarketingMp4Preset.square1x1
        ? MarketingCreativeAspectRatio.square1x1
        : preset == MarketingMp4Preset.landscape16x9
        ? MarketingCreativeAspectRatio.landscape16x9
        : MarketingCreativeAspectRatio.vertical9x16;

    final encodedClips = <Map<String, dynamic>>[];
    for (int i = 0; i < timeline.videoClips.length; i++) {
      final clip = timeline.videoClips[i];
      if (clip.durationMs < 500) {
        throw StateError('Clip ${i + 1} duration must be at least 500ms.');
      }
      final frameAsset = MarketingImageGenerationService.renderCampaignGraphic(
        campaign: campaign.copyWith(
          caption: clip.textOverlay.trim().isNotEmpty
              ? clip.textOverlay.trim()
              : campaign.caption,
        ),
        brand: brand,
        aspectRatio: aspectRatio,
        format: MarketingCreativeFormat.png,
        customHeadlineOverride: clip.title,
        previewScale: preset == MarketingMp4Preset.mobilePreview,
      );
      encodedClips.add({
        'durationSeconds': clip.durationMs / 1000.0,
        'framePngBase64': base64Encode(frameAsset.bytes),
        'captionText': clip.textOverlay,
      });
    }

    final client = httpClient ?? http.Client();
    try {
      final uri = Uri.parse('$cleanBase/api/marketing/render-mp4');
      final response = await client.post(
        uri,
        headers: {
          'Authorization': 'Bearer $cleanToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'businessId': cleanBiz,
          'campaignId': cleanCampaign,
          'idempotencyKey': idempotencyKey.trim(),
          'preset': preset.name,
          'clips': encodedClips,
        }),
      );

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['ok'] != true) {
        return MarketingRenderResult(
          jobId: 'mp4_${idempotencyKey.trim()}',
          businessId: cleanBiz,
          campaignId: cleanCampaign,
          state: MarketingRenderLifecycleState.failed,
          errorMessage:
              decoded['error']?.toString() ?? 'HTTP ${response.statusCode}',
        );
      }

      final job = Map<String, dynamic>.from(decoded['job'] as Map);
      final probeMap = job['probe'] is Map
          ? Map<String, dynamic>.from(job['probe'] as Map)
          : <String, dynamic>{};
      final probe = VerifiedMp4ProbeMetadata.fromMap(probeMap);
      final rawUrl = job['outputMp4Url']?.toString().trim() ?? '';

      if (!probe.isValidH264Mp4 || rawUrl.isEmpty) {
        return MarketingRenderResult(
          jobId: job['jobId']?.toString() ?? 'mp4_${idempotencyKey.trim()}',
          businessId: cleanBiz,
          campaignId: cleanCampaign,
          state: MarketingRenderLifecycleState.failed,
          errorMessage: 'Server MP4 output failed independent codec/container verification.',
        );
      }

      final resolvedUrl = rawUrl.startsWith('http')
          ? rawUrl
          : '$cleanBase$rawUrl';
      return MarketingRenderResult(
        jobId: job['jobId']?.toString() ?? 'mp4_${idempotencyKey.trim()}',
        businessId: cleanBiz,
        campaignId: cleanCampaign,
        state: MarketingRenderLifecycleState.ready,
        outputMp4Url: resolvedUrl,
        probe: probe,
      );
    } finally {
      if (httpClient == null) {
        client.close();
      }
    }
  }
}
