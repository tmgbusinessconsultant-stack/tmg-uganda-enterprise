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
    bool hasAudio = true,
    bool hasVideo = true,
    List<bool> mergeHasAudio = const [],
    List<double> mergeDurations = const [],
  }) {
    final base = ['-y', '-i', inputPath];
    switch (tool) {
      case 'Compress':
        return hasVideo
            ? [
                ...base,
                '-vcodec',
                'libx264',
                '-crf',
                '28',
                '-c:a',
                'aac',
                '-b:a',
                '128k',
                outputPath,
              ]
            : [
                ...base,
                '-vn',
                '-c:a',
                'libmp3lame',
                '-b:a',
                '128k',
                outputPath,
              ];
      case 'Convert':
        final out = outputPath.toLowerCase();
        if (out.endsWith('.mp3')) {
          return [...base, '-vn', '-c:a', 'libmp3lame', outputPath];
        }
        if (out.endsWith('.gif')) {
          return [
            ...base,
            '-vf',
            'fps=10,scale=480:-1:flags=lanczos',
            outputPath,
          ];
        }
        if (out.endsWith('.jpg') || out.endsWith('.png')) {
          return [...base, '-frames:v', '1', outputPath];
        }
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
          '[0:a][1:a]amix=inputs=2:duration=first:dropout_transition=0[aout]',
          if (hasVideo) ...['-map', '0:v'],
          '-map',
          '[aout]',
          '-c:v',
          'copy',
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
          if (hasVideo) ...[
            '-filter:v',
            'setpts=${(1 / safeSpeed).toStringAsFixed(4)}*PTS',
          ],
          if (hasAudio) ...['-filter:a', 'atempo=$safeSpeed'],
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
        return [
          ...base,
          if (hasVideo) ...['-vf', 'reverse'],
          if (hasAudio) ...['-af', 'areverse'],
          outputPath,
        ];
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
        final graph = StringBuffer();
        for (var i = 0; i < clips.length; i++) {
          graph.write(
            '[$i:v]scale=$width:$height:force_original_aspect_ratio=decrease,'
            'pad=$width:$height:(ow-iw)/2:(oh-ih)/2,fps=30,setsar=1[v$i];',
          );
          final clipHasAudio = i < mergeHasAudio.length
              ? mergeHasAudio[i]
              : true;
          if (clipHasAudio) {
            graph.write('[$i:a]aresample=48000,asetpts=PTS-STARTPTS[a$i];');
          } else {
            final d = i < mergeDurations.length && mergeDurations[i] > 0
                ? mergeDurations[i]
                : 1.0;
            graph.write(
              'anullsrc=channel_layout=stereo:sample_rate=48000,'
              'atrim=0:${d.toStringAsFixed(3)},asetpts=PTS-STARTPTS[a$i];',
            );
          }
        }
        final streams = [for (var i = 0; i < clips.length; i++) '[v$i][a$i]']
            .join();
        graph.write('${streams}concat=n=${clips.length}:v=1:a=1[outv][outa]');
        return [
          '-y',
          for (final clip in clips) ...['-i', clip],
          '-filter_complex',
          graph.toString(),
          '-map',
          '[outv]',
          '-map',
          '[outa]',
          '-c:v',
          'libx264',
          '-pix_fmt',
          'yuv420p',
          '-c:a',
          'aac',
          outputPath,
        ];
      case 'Blur region':
        return [
          ...base,
          '-filter_complex',
          '[0:v]split[main][tmp];[tmp]crop=200:200:0:0,boxblur=20[blur];[main][blur]overlay=0:0[outv]',
          '-map',
          '[outv]',
          '-map',
          '0:a?',
          '-c:a',
          'copy',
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
        if (secondInputPath == null || secondInputPath.isEmpty) {
          throw ArgumentError('Subtitles needs an .srt file. Choose it first.');
        }
        return [
          '-y',
          '-i',
          inputPath,
          '-i',
          secondInputPath,
          '-map',
          '0',
          '-map',
          '1',
          '-c',
          'copy',
          '-c:s',
          'mov_text',
          outputPath,
        ];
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
    final probe = await Process.run(executable, ['-i', inputPath]);
    final probeText = probe.stdout.toString() + probe.stderr.toString();
    final mergeClips = tool == 'Merge'
        ? (inputPaths.isNotEmpty ? inputPaths : [inputPath])
        : const <String>[];
    final mergeHasAudio = <bool>[];
    final mergeDurations = <double>[];
    for (final clip in mergeClips) {
      final cp = await Process.run(executable, ['-i', clip]);
      final ct = cp.stdout.toString() + cp.stderr.toString();
      mergeHasAudio.add(ct.contains('Audio:'));
      final m = RegExp(r'Duration: (\d+):(\d+):([\d.]+)').firstMatch(ct);
      mergeDurations.add(
        m == null
            ? 1.0
            : int.parse(m.group(1)!) * 3600 +
                  int.parse(m.group(2)!) * 60 +
                  double.parse(m.group(3)!),
      );
    }
    return Process.run(
      executable,
      buildArgs(
        hasAudio: probeText.contains('Audio:'),
        hasVideo: probeText.contains('Video:'),
        mergeHasAudio: mergeHasAudio,
        mergeDurations: mergeDurations,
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
