import 'dart:io';

class MarketingFfmpegService {
  static String resolveExecutable({
    Map<String, String>? environment,
    String? executableDir,
    bool Function(String path)? exists,
  }) {
    final env = environment ?? Platform.environment;
    final fileExists = exists ?? (path) => File(path).existsSync();
    final fromEnv = env['TMG_FFMPEG']?.trim() ?? '';
    if (fromEnv.isNotEmpty && fileExists(fromEnv)) return fromEnv;

    final dir = executableDir ?? File(Platform.resolvedExecutable).parent.path;
    final sep = Platform.pathSeparator;
    final candidates = [
      '$dir${sep}ffmpeg.exe',
      '$dir${sep}tools${sep}ffmpeg.exe',
      '$dir${sep}ffmpeg',
      '$dir${sep}tools${sep}ffmpeg',
    ];
    for (final candidate in candidates) {
      if (fileExists(candidate)) return candidate;
    }
    return 'ffmpeg';
  }

  static String get executable => resolveExecutable();
  static Future<bool> isAvailable() async {
    try {
      final result = await Process.run(executable, ['-version']);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> version() async {
    try {
      final result = await Process.run(executable, ['-version']);
      if (result.exitCode != 0) return null;
      return result.stdout.toString().split('\n').first.trim();
    } catch (_) {
      return null;
    }
  }

  static List<String> buildArgs({
    required String tool,
    required String inputPath,
    required String outputPath,
    String? secondInputPath,
    List<String> inputPaths = const [],
    int startSeconds = 0,
    int durationSeconds = 0,
    double speed = 1.0,
    int width = 1080,
    int height = 1920,
    String overlayText = 'TMG',
  }) {
    final base = ['-y', '-i', inputPath];
    switch (tool) {
      case 'Compress':
        return [...base, '-vcodec', 'libx264', '-crf', '28', outputPath];
      case 'Convert':
        return [...base, outputPath];
      case 'Remove noise':
        return [...base, '-af', 'afftdn', outputPath];
      case 'Volume & loudness':
        return [...base, '-af', 'loudnorm', outputPath];
      case 'Remove silence':
        return [
          ...base,
          '-af',
          'silenceremove=start_periods=1:start_threshold=-50dB',
          outputPath,
        ];
      case 'Vocal remover':
        return [...base, '-af', 'pan=stereo|c0=c0-c1|c1=c1-c0', outputPath];
      case 'Overlay':
        return [
          ...base,
          '-vf',
          "drawtext=text='${overlayText.replaceAll("'", '').replaceAll(':', ' ')}':x=20:y=20:fontsize=48:fontcolor=white:box=1:boxcolor=black@0.5",
          '-c:a',
          'copy',
          outputPath,
        ];
      case 'Background music':
        if (secondInputPath == null || secondInputPath.isEmpty) {
          throw ArgumentError('Background music needs a music file.');
        }
        return [
          '-y',
          '-i',
          inputPath,
          '-i',
          secondInputPath,
          '-filter_complex',
          'amix=inputs=2:duration=first',
          '-shortest',
          outputPath,
        ];
      case 'Trim':
        return [
          '-y',
          '-ss',
          '$startSeconds',
          '-i',
          inputPath,
          if (durationSeconds > 0) ...['-t', '$durationSeconds'],
          '-c',
          'copy',
          outputPath,
        ];
      case 'Speed':
        final safeSpeed = speed.clamp(0.25, 4.0);
        return [
          ...base,
          '-filter:v',
          'setpts=${(1 / safeSpeed).toStringAsFixed(4)}*PTS',
          '-filter:a',
          'atempo=$safeSpeed',
          outputPath,
        ];
      case 'Crop & rotate':
        return [...base, '-vf', 'transpose=1', outputPath];
      case 'Resize for social':
        return [
          ...base,
          '-vf',
          'scale=$width:$height:force_original_aspect_ratio=increase,crop=$width:$height',
          outputPath,
        ];
      case 'Loop & reverse':
        return [...base, '-vf', 'reverse', '-af', 'areverse', outputPath];
      case 'Merge':
        final clips = inputPaths.isNotEmpty
            ? inputPaths
            : [
                inputPath,
                if (secondInputPath != null && secondInputPath.isNotEmpty)
                  secondInputPath,
              ];
        if (clips.length < 2) {
          throw ArgumentError('Merge needs at least 2 clips.');
        }
        final streams = [for (var i = 0; i < clips.length; i++) '[$i:v][$i:a]']
            .join();
        return [
          '-y',
          for (final clip in clips) ...['-i', clip],
          '-filter_complex',
          '${streams}concat=n=${clips.length}:v=1:a=1[outv][outa]',
          '-map',
          '[outv]',
          '-map',
          '[outa]',
          outputPath,
        ];
      case 'Blur region':
        return [
          ...base,
          '-filter_complex',
          '[0:v]crop=200:200:0:0,boxblur=20[blur];[0:v][blur]overlay=0:0',
          outputPath,
        ];
      case 'Extract frames':
        return [...base, '-vf', 'fps=1', outputPath];
      case 'Make video from audio':
        return [
          '-y',
          '-f',
          'lavfi',
          '-i',
          'color=c=black:s=${width}x$height',
          '-i',
          inputPath,
          '-shortest',
          outputPath,
        ];
      case 'Subtitles':
        return [...base, '-c:s', 'mov_text', outputPath];
      default:
        throw ArgumentError('No FFmpeg command for tool: $tool');
    }
  }

  static Future<ProcessResult> run({
    required String tool,
    required String inputPath,
    required String outputPath,
    String? secondInputPath,
    List<String> inputPaths = const [],
    int startSeconds = 0,
    int durationSeconds = 0,
    double speed = 1.0,
    int width = 1080,
    int height = 1920,
    String overlayText = 'TMG',
  }) async {
    if (!await isAvailable()) {
      throw StateError(
        'FFmpeg is not installed or not in PATH. Install FFmpeg to process video and audio.',
      );
    }
    return Process.run(
      executable,
      buildArgs(
        tool: tool,
        inputPath: inputPath,
        outputPath: outputPath,
        secondInputPath: secondInputPath,
        inputPaths: inputPaths,
        startSeconds: startSeconds,
        durationSeconds: durationSeconds,
        speed: speed,
        width: width,
        height: height,
        overlayText: overlayText,
      ),
    );
  }
}
