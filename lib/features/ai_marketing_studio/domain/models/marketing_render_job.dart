enum MarketingRenderLifecycleState {
  queued,
  validating,
  rendering,
  verifying,
  ready,
  failed,
}

enum MarketingMp4Preset {
  vertical9x16('Vertical 9:16 (1080x1920)', 1080, 1920),
  square1x1('Square 1:1 (1080x1080)', 1080, 1080),
  landscape16x9('Landscape 16:9 (1920x1080)', 1920, 1080),
  mobilePreview('Mobile Preview 9:16 (540x960)', 540, 960);

  final String label;
  final int widthPx;
  final int heightPx;
  const MarketingMp4Preset(this.label, this.widthPx, this.heightPx);
}

class VerifiedMp4ProbeMetadata {
  final String container;
  final String videoCodec;
  final String audioCodec;
  final int widthPx;
  final int heightPx;
  final double durationSeconds;
  final int fileSizeBytes;
  final String sha256Hash;

  const VerifiedMp4ProbeMetadata({
    required this.container,
    required this.videoCodec,
    required this.audioCodec,
    required this.widthPx,
    required this.heightPx,
    required this.durationSeconds,
    required this.fileSizeBytes,
    required this.sha256Hash,
  });

  bool get isValidH264Mp4 =>
      container.toLowerCase() == 'mp4' &&
      videoCodec.toLowerCase() == 'h264' &&
      audioCodec.toLowerCase() == 'aac' &&
      widthPx > 0 &&
      heightPx > 0 &&
      durationSeconds > 0 &&
      sha256Hash.trim().length == 64;

  factory VerifiedMp4ProbeMetadata.fromMap(Map<String, dynamic> m) {
    return VerifiedMp4ProbeMetadata(
      container: m['container']?.toString() ?? '',
      videoCodec: m['videoCodec']?.toString() ?? '',
      audioCodec: m['audioCodec']?.toString() ?? '',
      widthPx: (m['widthPx'] as num?)?.toInt() ?? 0,
      heightPx: (m['heightPx'] as num?)?.toInt() ?? 0,
      durationSeconds: (m['durationSeconds'] as num?)?.toDouble() ?? 0,
      fileSizeBytes: (m['fileSizeBytes'] as num?)?.toInt() ?? 0,
      sha256Hash: m['sha256Hash']?.toString() ?? '',
    );
  }
}

class MarketingRenderResult {
  final String jobId;
  final String businessId;
  final String campaignId;
  final MarketingRenderLifecycleState state;
  final String? outputMp4Url;
  final VerifiedMp4ProbeMetadata? probe;
  final String? errorMessage;

  const MarketingRenderResult({
    required this.jobId,
    required this.businessId,
    required this.campaignId,
    required this.state,
    this.outputMp4Url,
    this.probe,
    this.errorMessage,
  });

  bool get hasVerifiedMp4 =>
      state == MarketingRenderLifecycleState.ready &&
      outputMp4Url != null &&
      outputMp4Url!.trim().isNotEmpty &&
      probe != null &&
      probe!.isValidH264Mp4;
}
