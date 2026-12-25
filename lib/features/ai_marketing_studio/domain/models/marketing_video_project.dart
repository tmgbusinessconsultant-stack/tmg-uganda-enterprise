import 'marketing_creative_asset.dart';
import 'marketing_models.dart';

enum MarketingVideoRenderStatus { queued, rendering, ready, failed }

class MarketingVideoTimelineClip {
  final int clipIndex;
  final int startSeconds;
  final int endSeconds;
  final String visualDirection;
  final String subtitleText;
  final String voiceoverScript;
  final String keyframePrompt;

  const MarketingVideoTimelineClip({
    required this.clipIndex,
    required this.startSeconds,
    required this.endSeconds,
    required this.visualDirection,
    required this.subtitleText,
    required this.voiceoverScript,
    required this.keyframePrompt,
  });

  int get durationSeconds => (endSeconds - startSeconds).clamp(0, 3600);

  Map<String, dynamic> toMap() => {
    'clipIndex': clipIndex,
    'startSeconds': startSeconds,
    'endSeconds': endSeconds,
    'visualDirection': visualDirection,
    'subtitleText': subtitleText,
    'voiceoverScript': voiceoverScript,
    'keyframePrompt': keyframePrompt,
  };
}

class MarketingVideoProject {
  final String projectId;
  final String businessId;
  final String campaignId;
  final int campaignRevision;
  final MarketingCreativeAspectRatio aspectRatio;
  final int totalDurationSeconds;
  final List<MarketingVideoTimelineClip> clips;
  final MarketingVideoRenderStatus renderStatus;
  final String? outputGifUrl;
  final String? outputMp4Url;
  final String? renderError;
  final DateTime createdAtUtc;

  const MarketingVideoProject({
    required this.projectId,
    required this.businessId,
    required this.campaignId,
    required this.campaignRevision,
    required this.aspectRatio,
    required this.totalDurationSeconds,
    required this.clips,
    this.renderStatus = MarketingVideoRenderStatus.queued,
    this.outputGifUrl,
    this.outputMp4Url,
    this.renderError,
    required this.createdAtUtc,
  });

  bool get hasRenderedGif =>
      renderStatus == MarketingVideoRenderStatus.ready &&
      outputGifUrl != null &&
      outputGifUrl!.trim().isNotEmpty;

  bool get isPlayableReady =>
      renderStatus == MarketingVideoRenderStatus.ready &&
      ((outputGifUrl != null && outputGifUrl!.trim().isNotEmpty) ||
          (outputMp4Url != null && outputMp4Url!.trim().isNotEmpty));

  factory MarketingVideoProject.fromCampaign({
    required MarketingCampaign campaign,
    MarketingCreativeAspectRatio aspectRatio =
        MarketingCreativeAspectRatio.vertical9x16,
  }) {
    if (campaign.scenes.isEmpty) {
      throw StateError(
        'Cannot build video timeline project from a campaign with zero scenes.',
      );
    }
    final clips = <MarketingVideoTimelineClip>[];
    for (int i = 0; i < campaign.scenes.length; i++) {
      final s = campaign.scenes[i];
      clips.add(
        MarketingVideoTimelineClip(
          clipIndex: i,
          startSeconds: s.startSeconds,
          endSeconds: s.endSeconds,
          visualDirection: s.visualDirection,
          subtitleText: s.onScreenText,
          voiceoverScript: s.voiceover,
          keyframePrompt: s.imagePrompt,
        ),
      );
    }
    final now = DateTime.now().toUtc();
    return MarketingVideoProject(
      projectId: 'vid_${campaign.campaignId}_rev${campaign.revision}',
      businessId: campaign.businessId.trim(),
      campaignId: campaign.campaignId.trim(),
      campaignRevision: campaign.revision,
      aspectRatio: aspectRatio,
      totalDurationSeconds: campaign.durationSeconds,
      clips: clips,
      renderStatus: MarketingVideoRenderStatus.queued,
      createdAtUtc: now,
    );
  }
}
