import 'dart:convert';

enum StudioToolId {
  compress('Compress'),
  convert('Convert'),
  removeNoise('Remove noise'),
  volumeLoudness('Volume & loudness'),
  removeSilence('Remove silence'),
  vocalRemover('Vocal remover'),
  backgroundMusic('Background music'),
  trim('Trim'),
  speed('Speed'),
  cropRotate('Crop & rotate'),
  resize('Resize for social'),
  loopReverse('Loop & reverse'),
  merge('Merge'),
  overlay('Overlay'),
  blurRegion('Blur region'),
  extractFrames('Extract frames'),
  videoFromAudio('Make video from audio'),
  subtitles('Subtitles');

  const StudioToolId(this.label);
  final String label;
  static StudioToolId fromLabel(String label) => values.firstWhere(
    (t) => t.label == label,
    orElse: () => throw ArgumentError('Unknown studio tool: $label'),
  );
}

enum StudioEngine { device, desktopFfmpeg, cloud }

enum StudioJobStatus {
  queued,
  validating,
  uploading,
  processing,
  downloading,
  completed,
  failed,
  cancelled,
}

enum StudioAssetRole { primary, mergeClip, logo, music, subtitle }

class StudioInputAsset {
  final StudioAssetRole role;
  final String localPath;
  const StudioInputAsset(this.role, this.localPath);
}

class StudioJobRequest {
  final String jobId, businessId;
  final StudioToolId tool;
  final List<StudioInputAsset> inputs;
  final Map<String, Object?> options;
  final DateTime createdAt;
  StudioJobRequest({
    required this.businessId,
    required this.tool,
    required this.inputs,
    this.options = const {},
  }) : jobId = 'job_${DateTime.now().microsecondsSinceEpoch}',
       createdAt = DateTime.now();
  String get primaryPath =>
      inputs.firstWhere((a) => a.role == StudioAssetRole.primary).localPath;
  List<String> get extraPaths => inputs
      .where((a) => a.role != StudioAssetRole.primary)
      .map((a) => a.localPath)
      .toList();
  void validate() {
    if (businessId.isEmpty) {
      throw StateError('Business required.');
    }
    if (tool == StudioToolId.merge && inputs.length < 2) {
      throw StateError('Merge needs at least 2 clips.');
    }
    if ((tool == StudioToolId.backgroundMusic ||
            tool == StudioToolId.subtitles) &&
        extraPaths.isEmpty) {
      throw StateError('${tool.label} needs a second file.');
    }
  }
}

class StudioJobResult {
  final String jobId, outputPath;
  final StudioEngine engine;
  final StudioJobStatus status;
  final DateTime completedAt;
  StudioJobResult({
    required this.jobId,
    required this.outputPath,
    required this.engine,
  }) : status = StudioJobStatus.completed,
       completedAt = DateTime.now();
}

class StudioHistoryEntry {
  final String tool, outputPath;
  final DateTime at;
  const StudioHistoryEntry({
    required this.tool,
    required this.outputPath,
    required this.at,
  });
  String get display => "$tool: saved to $outputPath";
  String encode() => jsonEncode({
    "tool": tool,
    "path": outputPath,
    "at": at.toIso8601String(),
  });
  static StudioHistoryEntry decode(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return StudioHistoryEntry(
        tool: m["tool"].toString(),
        outputPath: m["path"].toString(),
        at: DateTime.tryParse(m["at"].toString()) ?? DateTime.now(),
      );
    } catch (_) {
      final i = raw.lastIndexOf("saved to ");
      return StudioHistoryEntry(
        tool: raw.split(":").first.trim(),
        outputPath: i < 0 ? raw : raw.substring(i + 9).trim(),
        at: DateTime.now(),
      );
    }
  }
}
