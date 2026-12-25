import 'marketing_creative_asset.dart';
import 'marketing_media_asset.dart';
import 'marketing_models.dart';

enum MarketingSceneTransition {
  cut('Cut'),
  crossfade('Crossfade'),
  slideLeft('Slide'),
  zoomIn('Zoom In');

  final String label;
  const MarketingSceneTransition(this.label);
}

enum MarketingOverlayPosition {
  top('Top'),
  center('Center'),
  bottom('Bottom');

  final String label;
  const MarketingOverlayPosition(this.label);
}

class MarketingTimelineClip {
  final String clipId;
  final String title;
  final String? mediaAssetId;
  final String? mediaLocalPath;
  final MarketingMediaType mediaType;
  final int trimStartMs;
  final int durationMs;
  final String textOverlay;
  final MarketingOverlayPosition textPosition;
  final bool showBrandLogo;
  final MarketingSceneTransition transition;

  const MarketingTimelineClip({
    required this.clipId,
    required this.title,
    this.mediaAssetId,
    this.mediaLocalPath,
    this.mediaType = MarketingMediaType.image,
    this.trimStartMs = 0,
    required this.durationMs,
    this.textOverlay = '',
    this.textPosition = MarketingOverlayPosition.bottom,
    this.showBrandLogo = true,
    this.transition = MarketingSceneTransition.crossfade,
  });

  MarketingTimelineClip copyWith({
    String? clipId,
    String? title,
    String? mediaAssetId,
    String? mediaLocalPath,
    MarketingMediaType? mediaType,
    int? trimStartMs,
    int? durationMs,
    String? textOverlay,
    MarketingOverlayPosition? textPosition,
    bool? showBrandLogo,
    MarketingSceneTransition? transition,
  }) {
    return MarketingTimelineClip(
      clipId: clipId ?? this.clipId,
      title: title ?? this.title,
      mediaAssetId: mediaAssetId ?? this.mediaAssetId,
      mediaLocalPath: mediaLocalPath ?? this.mediaLocalPath,
      mediaType: mediaType ?? this.mediaType,
      trimStartMs: trimStartMs ?? this.trimStartMs,
      durationMs: durationMs ?? this.durationMs,
      textOverlay: textOverlay ?? this.textOverlay,
      textPosition: textPosition ?? this.textPosition,
      showBrandLogo: showBrandLogo ?? this.showBrandLogo,
      transition: transition ?? this.transition,
    );
  }

  Map<String, dynamic> toMap() => {
    'clipId': clipId,
    'title': title,
    if (mediaAssetId != null) 'mediaAssetId': mediaAssetId,
    if (mediaLocalPath != null) 'mediaLocalPath': mediaLocalPath,
    'mediaType': mediaType.name,
    'trimStartMs': trimStartMs,
    'durationMs': durationMs,
    'textOverlay': textOverlay,
    'textPosition': textPosition.name,
    'showBrandLogo': showBrandLogo,
    'transition': transition.name,
  };

  factory MarketingTimelineClip.fromMap(Map<String, dynamic> m) {
    return MarketingTimelineClip(
      clipId: m['clipId']?.toString() ?? '',
      title: m['title']?.toString() ?? 'Scene',
      mediaAssetId: m['mediaAssetId']?.toString(),
      mediaLocalPath: m['mediaLocalPath']?.toString(),
      mediaType: MarketingMediaType.values.firstWhere(
        (e) => e.name == m['mediaType']?.toString(),
        orElse: () => MarketingMediaType.image,
      ),
      trimStartMs: (m['trimStartMs'] as num?)?.toInt() ?? 0,
      durationMs: ((m['durationMs'] as num?)?.toInt() ?? 3000).clamp(
        500,
        60000,
      ),
      textOverlay: m['textOverlay']?.toString() ?? '',
      textPosition: MarketingOverlayPosition.values.firstWhere(
        (e) => e.name == m['textPosition']?.toString(),
        orElse: () => MarketingOverlayPosition.bottom,
      ),
      showBrandLogo: m['showBrandLogo'] != false,
      transition: MarketingSceneTransition.values.firstWhere(
        (e) => e.name == m['transition']?.toString(),
        orElse: () => MarketingSceneTransition.crossfade,
      ),
    );
  }
}

class MarketingTimelineAudioClip {
  final String audioClipId;
  final String mediaAssetId;
  final String mediaLocalPath;
  final String title;
  final bool isVoiceover;
  final int startOffsetMs;
  final int durationMs;
  final double volume;

  const MarketingTimelineAudioClip({
    required this.audioClipId,
    required this.mediaAssetId,
    required this.mediaLocalPath,
    required this.title,
    this.isVoiceover = false,
    this.startOffsetMs = 0,
    required this.durationMs,
    this.volume = 0.85,
  });

  Map<String, dynamic> toMap() => {
    'audioClipId': audioClipId,
    'mediaAssetId': mediaAssetId,
    'mediaLocalPath': mediaLocalPath,
    'title': title,
    'isVoiceover': isVoiceover,
    'startOffsetMs': startOffsetMs,
    'durationMs': durationMs,
    'volume': volume,
  };

  factory MarketingTimelineAudioClip.fromMap(Map<String, dynamic> m) {
    return MarketingTimelineAudioClip(
      audioClipId: m['audioClipId']?.toString() ?? '',
      mediaAssetId: m['mediaAssetId']?.toString() ?? '',
      mediaLocalPath: m['mediaLocalPath']?.toString() ?? '',
      title: m['title']?.toString() ?? 'Audio Track',
      isVoiceover: m['isVoiceover'] == true,
      startOffsetMs: (m['startOffsetMs'] as num?)?.toInt() ?? 0,
      durationMs: ((m['durationMs'] as num?)?.toInt() ?? 5000).clamp(
        500,
        120000,
      ),
      volume: ((m['volume'] as num?)?.toDouble() ?? 0.85).clamp(0.0, 1.0),
    );
  }
}

class MarketingVideoTimeline {
  final String timelineId;
  final String businessId;
  final String campaignId;
  final MarketingCreativeAspectRatio aspectRatio;
  final List<MarketingTimelineClip> videoClips;
  final List<MarketingTimelineAudioClip> audioClips;
  final DateTime updatedAtUtc;

  const MarketingVideoTimeline({
    required this.timelineId,
    required this.businessId,
    required this.campaignId,
    this.aspectRatio = MarketingCreativeAspectRatio.vertical9x16,
    required this.videoClips,
    this.audioClips = const [],
    required this.updatedAtUtc,
  });

  int get totalDurationMs =>
      videoClips.fold<int>(0, (sum, c) => sum + c.durationMs);

  double get totalDurationSeconds => totalDurationMs / 1000.0;

  factory MarketingVideoTimeline.fromCampaign({
    required MarketingCampaign campaign,
    MarketingCreativeAspectRatio aspectRatio =
        MarketingCreativeAspectRatio.vertical9x16,
  }) {
    final clips = <MarketingTimelineClip>[];
    for (int i = 0; i < campaign.scenes.length; i++) {
      final scene = campaign.scenes[i];
      clips.add(
        MarketingTimelineClip(
          clipId: 'clip_${campaign.campaignId}_${i + 1}',
          title: 'Scene ${i + 1}',
          durationMs: ((scene.endSeconds - scene.startSeconds) * 1000).clamp(
            1000,
            30000,
          ),
          textOverlay: scene.onScreenText.trim().isNotEmpty
              ? scene.onScreenText.trim()
              : campaign.headline,
          showBrandLogo: i == 0 || i == campaign.scenes.length - 1,
          transition: i == 0
              ? MarketingSceneTransition.cut
              : MarketingSceneTransition.crossfade,
        ),
      );
    }
    return MarketingVideoTimeline(
      timelineId: 'tl_${campaign.campaignId}',
      businessId: campaign.businessId.trim(),
      campaignId: campaign.campaignId.trim(),
      aspectRatio: aspectRatio,
      videoClips: clips,
      updatedAtUtc: DateTime.now().toUtc(),
    );
  }

  MarketingVideoTimeline copyWith({
    MarketingCreativeAspectRatio? aspectRatio,
    List<MarketingTimelineClip>? videoClips,
    List<MarketingTimelineAudioClip>? audioClips,
    DateTime? updatedAtUtc,
  }) {
    return MarketingVideoTimeline(
      timelineId: timelineId,
      businessId: businessId,
      campaignId: campaignId,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      videoClips: videoClips ?? this.videoClips,
      audioClips: audioClips ?? this.audioClips,
      updatedAtUtc: updatedAtUtc ?? DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toMap() => {
    'timelineId': timelineId,
    'businessId': businessId,
    'campaignId': campaignId,
    'aspectRatio': aspectRatio.name,
    'videoClips': videoClips.map((c) => c.toMap()).toList(),
    'audioClips': audioClips.map((a) => a.toMap()).toList(),
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
  };

  factory MarketingVideoTimeline.fromMap(Map<String, dynamic> m) {
    final rawVideo = (m['videoClips'] as List?) ?? const [];
    final rawAudio = (m['audioClips'] as List?) ?? const [];
    return MarketingVideoTimeline(
      timelineId: m['timelineId']?.toString() ?? '',
      businessId: m['businessId']?.toString() ?? '',
      campaignId: m['campaignId']?.toString() ?? '',
      aspectRatio: MarketingCreativeAspectRatio.values.firstWhere(
        (e) => e.name == m['aspectRatio']?.toString(),
        orElse: () => MarketingCreativeAspectRatio.vertical9x16,
      ),
      videoClips: rawVideo
          .whereType<Map>()
          .map(
            (e) => MarketingTimelineClip.fromMap(Map<String, dynamic>.from(e)),
          )
          .toList(),
      audioClips: rawAudio
          .whereType<Map>()
          .map(
            (e) => MarketingTimelineAudioClip.fromMap(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
      updatedAtUtc:
          DateTime.tryParse(m['updatedAtUtc']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
