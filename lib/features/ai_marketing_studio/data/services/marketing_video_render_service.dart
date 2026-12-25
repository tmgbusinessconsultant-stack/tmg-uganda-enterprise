import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_models.dart';
import '../../domain/models/marketing_video_project.dart';
import 'marketing_image_generation_service.dart';

class RenderedMotionPromoPackage {
  final MarketingVideoProject project;
  final Uint8List animatedBytes;
  final String mimeType;
  final String fileName;
  final int frameCount;
  final String sha256Hash;

  const RenderedMotionPromoPackage({
    required this.project,
    required this.animatedBytes,
    required this.mimeType,
    required this.fileName,
    required this.frameCount,
    required this.sha256Hash,
  });
}

class MarketingVideoRenderService {
  const MarketingVideoRenderService._();

  /// Renders a playable multi-scene animated motion promo from a campaign storyboard & Brand Kit.
  static RenderedMotionPromoPackage renderMotionPromo({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
    MarketingCreativeAspectRatio aspectRatio =
        MarketingCreativeAspectRatio.vertical9x16,
    bool previewScale = true,
  }) {
    if (campaign.businessId.trim().isEmpty ||
        campaign.businessId.trim() != brand.businessId.trim()) {
      throw StateError(
        'Tenant mismatch between campaign and Brand Kit during motion promo rendering.',
      );
    }

    final baseProject = MarketingVideoProject.fromCampaign(
      campaign: campaign,
      aspectRatio: aspectRatio,
    );

    img.Image? masterAnimation;
    for (int i = 0; i < baseProject.clips.length; i++) {
      final clip = baseProject.clips[i];
      final sceneHeadline = clip.subtitleText.trim().isNotEmpty
          ? clip.subtitleText.trim()
          : campaign.headline;
      final sceneGraphic =
          MarketingImageGenerationService.renderCampaignGraphic(
            campaign: campaign.copyWith(caption: clip.visualDirection),
            brand: brand,
            aspectRatio: aspectRatio,
            format: MarketingCreativeFormat.png,
            customHeadlineOverride: 'SCENE ${i + 1}: $sceneHeadline',
            previewScale: previewScale,
          );

      final decodedFrame = img.decodePng(sceneGraphic.bytes);
      if (decodedFrame == null) {
        throw StateError('Failed to decode rendered scene frame ${i + 1}.');
      }
      decodedFrame.frameDuration = (clip.durationSeconds * 100).clamp(80, 1000);

      if (masterAnimation == null) {
        masterAnimation = decodedFrame;
      } else {
        masterAnimation.addFrame(decodedFrame);
      }
    }

    if (masterAnimation == null) {
      throw StateError('No frames generated for motion promo.');
    }

    final encodedGif = Uint8List.fromList(img.encodeGif(masterAnimation));
    final digest = sha256.convert(encodedGif).toString();
    final fileName =
        '${campaign.campaignId}_rev${campaign.revision}_${aspectRatio.name}.gif';

    final readyProject = MarketingVideoProject(
      projectId: baseProject.projectId,
      businessId: baseProject.businessId,
      campaignId: baseProject.campaignId,
      campaignRevision: baseProject.campaignRevision,
      aspectRatio: baseProject.aspectRatio,
      totalDurationSeconds: baseProject.totalDurationSeconds,
      clips: baseProject.clips,
      renderStatus: MarketingVideoRenderStatus.ready,
      outputMp4Url: 'local://rendered_motion/$fileName',
      createdAtUtc: baseProject.createdAtUtc,
    );

    return RenderedMotionPromoPackage(
      project: readyProject,
      animatedBytes: encodedGif,
      mimeType: 'image/gif',
      fileName: fileName,
      frameCount: baseProject.clips.length,
      sha256Hash: digest,
    );
  }
}
