import 'dart:io';

class MarketingFfmpegService {
  static Process? _active;
  static bool get isRunning => _active != null;
  static bool cancelActive() {
    final proc = _active;
    if (proc == null) return false;
    return proc.kill(ProcessSignal.sigterm);
  }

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

  static Future<String> analyze(String inputPath, String tool) async {
    final filter = tool == 'silence'
        ? 'silencedetect=noise=-35dB:d=0.5'
        : 'loudnorm=print_format=json';
    final r = await Process.run(executable, [
      '-i',
      inputPath,
      '-af',
      filter,
      '-f',
      'null',
      '-',
    ]);
    final err = r.stderr.toString();
    if (tool == 'silence') {
      final cuts = RegExp(r'silence_(start|end): ([\d.]+)')
          .allMatches(err)
          .map((m) => '${m.group(1)} ${m.group(2)}s')
          .toList();
      return cuts.isEmpty
          ? 'No silence found at -35dB.'
          : 'Silence cuts: ${cuts.join(', ')}';
    }
    final lufs = RegExp(r'"input_i"\s*:\s*"([^"]+)"').firstMatch(err);
    final peak = RegExp(r'"input_tp"\s*:\s*"([^"]+)"').firstMatch(err);
    return 'Loudness: ${lufs?.group(1) ?? '?'} LUFS, peak ${peak?.group(1) ?? '?'} dBTP. Streaming target -14 LUFS.';
  }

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
    List<List<double>> blurBoxes = const [],
    double blurStrength = 20,
    bool blurPixelate = false,
    double cropRatio = 0,
    int rotateDegrees = 0,
    bool flipHorizontal = false,
    double extractEverySeconds = 1,
    double extractAtSeconds = -1,
    int compressCrf = 28,
    int compressHeight = 0,
    bool compressH265 = false,
    double targetSizeMb = 0,
    double inputDurationSeconds = 0,
    String level = 'balanced',
    bool preserveBass = false,
    String volumeMode = 'normalize',
    double volumeDb = 0,
    double musicVolume = 0.3,
    String loopMode = 'reverse',
    int loopCount = 2,
    bool musicFade = true,
    String? logoPath,
    String logoPosition = 'bottom-right',
    double logoScale = 0.2,
    int sourceWidth = 0,
    int sourceHeight = 0,
  }) {
    final base = ['-y', '-i', inputPath];
    switch (tool) {
      case 'Compress':
        if (!hasVideo) {
          return [
            ...base,
            '-vn',
            '-c:a',
            'libmp3lame',
            '-b:a',
            '128k',
            outputPath,
          ];
        }
        final scale =
            compressHeight > 0 &&
                (sourceHeight == 0 || compressHeight < sourceHeight)
            ? 'scale=-2:$compressHeight,'
            : '';
        if (targetSizeMb > 0 && inputDurationSeconds > 0) {
          final kbps = ((targetSizeMb * 8192) / inputDurationSeconds - 128)
              .clamp(100, 20000)
              .round();
          return [
            ...base,
            if (scale.isNotEmpty) ...['-vf', scale.replaceAll(',', '')],
            '-vcodec',
            compressH265 ? 'libx265' : 'libx264',
            '-b:v',
            '${kbps}k',
            '-maxrate',
            '${kbps}k',
            '-bufsize',
            '${kbps * 2}k',
            '-c:a',
            'aac',
            '-b:a',
            '128k',
            outputPath,
          ];
        }
        return [
          ...base,
          if (scale.isNotEmpty) ...['-vf', scale.replaceAll(',', '')],
          '-vcodec',
          compressH265 ? 'libx265' : 'libx264',
          '-crf',
          '$compressCrf',
          '-c:a',
          'aac',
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
        final nr = level == 'strong'
            ? 25
            : level == 'light'
            ? 8
            : 15;
        final nf = level == 'voice' ? -35 : -25;
        return [
          ...base,
          '-af',
          'afftdn=nr=$nr:nf=$nf,highpass=f=80',
          outputPath,
        ];
      case 'Volume & loudness':
        if (volumeMode == 'mute') {
          return [...base, '-af', 'volume=0', outputPath];
        }
        if (volumeMode == 'adjust') {
          return [...base, '-af', 'volume=${volumeDb}dB', outputPath];
        }
        final lufs = level == 'broadcast'
            ? -23
            : level == 'standard'
            ? -16
            : -14;
        return [...base, '-af', 'loudnorm=I=$lufs:TP=-1.5:LRA=11', outputPath];
      case 'Remove silence':
        final th = level == 'aggressive'
            ? -35
            : level == 'gentle'
            ? -55
            : -45;
        final dur = level == 'aggressive'
            ? 0.3
            : level == 'gentle'
            ? 1.0
            : 0.6;
        return [
          ...base,
          '-af',
          'silenceremove=start_periods=-1:start_duration=$dur:start_threshold=${th}dB:stop_periods=-1:stop_duration=$dur:stop_threshold=${th}dB',
          outputPath,
        ];
      case 'Vocal remover':
        final filter = preserveBass
            ? 'pan=stereo|c0=c0-c1|c1=c1-c0,lowpass=f=8000'
            : 'pan=stereo|c0=c0-c1|c1=c1-c0';
        return [...base, '-af', filter, outputPath];
      case 'Overlay':
        final text = overlayText.replaceAll("'", '').replaceAll(':', ' ');
        if (logoPath != null && logoPath.isNotEmpty) {
          final pos = switch (logoPosition) {
            'top-left' => '20:20',
            'top-right' => 'main_w-overlay_w-20:20',
            'bottom-left' => '20:main_h-overlay_h-20',
            'center' => '(main_w-overlay_w)/2:(main_h-overlay_h)/2',
            _ => 'main_w-overlay_w-20:main_h-overlay_h-20',
          };
          final w = sourceWidth > 0 ? (sourceWidth * logoScale).round() : 200;
          return [
            '-y',
            '-i',
            inputPath,
            '-i',
            logoPath,
            '-filter_complex',
            '[1:v]scale=$w:-1[logo];[0:v][logo]overlay=$pos,drawtext=text=\'$text\':x=20:y=20:fontsize=48:fontcolor=white:box=1:boxcolor=black@0.5[outv]',
            '-map',
            '[outv]',
            '-map',
            '0:a?',
            '-c:a',
            'copy',
            outputPath,
          ];
        }
        return [
          ...base,
          '-vf',
          "drawtext=text='$text':x=20:y=20:fontsize=48:fontcolor=white:box=1:boxcolor=black@0.5",
          '-c:a',
          'copy',
          outputPath,
        ];
      case 'Background music':
        if (secondInputPath == null || secondInputPath.isEmpty) {
          throw ArgumentError('Background music needs a music file.');
        }
        final fade = musicFade && inputDurationSeconds > 4
            ? ',afade=t=in:st=0:d=2,afade=t=out:st=${(inputDurationSeconds - 2).toStringAsFixed(1)}:d=2'
            : '';
        return [
          '-y',
          '-i',
          inputPath,
          '-i',
          secondInputPath,
          '-filter_complex',
          '[1:a]volume=$musicVolume$fade[music];[0:a][music]amix=inputs=2:duration=first:dropout_transition=0[aout]',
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
        final filters = <String>[
          if (cropRatio > 0)
            "crop='min(iw,ih*$cropRatio)':'min(ih,iw/$cropRatio)'",
          if (rotateDegrees == 90) 'transpose=1',
          if (rotateDegrees == -90) 'transpose=2',
          if (rotateDegrees == 180) 'hflip,vflip',
          if (flipHorizontal) 'hflip',
        ];
        return [
          ...base,
          if (filters.isNotEmpty) ...['-vf', filters.join(',')],
          '-c:a',
          'copy',
          outputPath,
        ];
      case 'Resize for social':
        return [
          ...base,
          '-vf',
          'scale=$width:$height:force_original_aspect_ratio=increase,crop=$width:$height',
          outputPath,
        ];
      case 'Loop & reverse':
        if (loopMode == 'loop') {
          return [
            '-y',
            '-stream_loop',
            '${loopCount - 1}',
            '-i',
            inputPath,
            '-c',
            'copy',
            outputPath,
          ];
        }
        if (loopMode == 'pingpong' && hasVideo) {
          return [
            ...base,
            '-filter_complex',
            '[0:v]split[a][b];[b]reverse[r];[a][r]concat=n=2:v=1:a=0[v]'
                '${hasAudio ? ';[0:a]asplit[c][d];[d]areverse[ar];[c][ar]concat=n=2:v=0:a=1[a]' : ''}',
            '-map',
            '[v]',
            if (hasAudio) ...['-map', '[a]'],
            outputPath,
          ];
        }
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
        final boxes = blurBoxes.isEmpty
            ? const [
                [0.0, 0.0, 0.25, 0.25],
              ]
            : blurBoxes;
        final graph = StringBuffer('[0:v]split=${boxes.length + 1}[main]');
        for (var i = 0; i < boxes.length; i++) {
          graph.write('[s$i]');
        }
        graph.write(';');
        for (var i = 0; i < boxes.length; i++) {
          final b = boxes[i];
          final effect = blurPixelate
              ? 'scale=iw/12:ih/12,scale=iw*12:ih*12:flags=neighbor'
              : 'boxblur=${blurStrength.round()}';
          graph.write(
            '[s$i]crop=iw*${b[2]}:ih*${b[3]}:iw*${b[0]}:ih*${b[1]},$effect[b$i];',
          );
        }
        var current = 'main';
        for (var i = 0; i < boxes.length; i++) {
          final out = i == boxes.length - 1 ? 'outv' : 'm$i';
          graph.write(
            '[$current][b$i]overlay=W*${boxes[i][0]}:H*${boxes[i][1]}[$out];',
          );
          current = out;
        }
        return [
          ...base,
          '-filter_complex',
          graph.toString().replaceAll(RegExp(r';$'), ''),
          '-map',
          '[outv]',
          '-map',
          '0:a?',
          '-c:a',
          'copy',
          outputPath,
        ];
      case 'Extract frames':
        if (extractAtSeconds >= 0) {
          return [
            '-y',
            '-ss',
            '$extractAtSeconds',
            '-i',
            inputPath,
            '-frames:v',
            '1',
            outputPath,
          ];
        }
        return [...base, '-vf', 'fps=1/$extractEverySeconds', outputPath];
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

  static int _dim(String text, int group) {
    final m = RegExp(r'Video:.*?(\d{2,5})x(\d{2,5})').firstMatch(text);
    return m == null ? 0 : int.parse(m.group(group)!);
  }

  static double _duration(String text) {
    final m = RegExp(r'Duration: (\d+):(\d+):([\d.]+)').firstMatch(text);
    return m == null
        ? 0
        : int.parse(m.group(1)!) * 3600 +
              int.parse(m.group(2)!) * 60 +
              double.parse(m.group(3)!);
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
    List<List<double>> blurBoxes = const [],
    double blurStrength = 20,
    bool blurPixelate = false,
    double cropRatio = 0,
    int rotateDegrees = 0,
    bool flipHorizontal = false,
    double extractEverySeconds = 1,
    double extractAtSeconds = -1,
    int compressCrf = 28,
    int compressHeight = 0,
    bool compressH265 = false,
    double targetSizeMb = 0,
    double inputDurationSeconds = 0,
    String level = 'balanced',
    bool preserveBass = false,
    String volumeMode = 'normalize',
    double volumeDb = 0,
    double musicVolume = 0.3,
    String loopMode = 'reverse',
    int loopCount = 2,
    bool musicFade = true,
    String? logoPath,
    String logoPosition = 'bottom-right',
    double logoScale = 0.2,
    int sourceWidth = 0,
    int sourceHeight = 0,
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
    final proc = await Process.start(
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
        blurBoxes: blurBoxes,
        blurStrength: blurStrength,
        blurPixelate: blurPixelate,
        cropRatio: cropRatio,
        rotateDegrees: rotateDegrees,
        flipHorizontal: flipHorizontal,
        extractEverySeconds: extractEverySeconds,
        extractAtSeconds: extractAtSeconds,
        compressCrf: compressCrf,
        compressHeight: compressHeight,
        compressH265: compressH265,
        targetSizeMb: targetSizeMb,
        level: level,
        preserveBass: preserveBass,
        volumeMode: volumeMode,
        volumeDb: volumeDb,
        musicVolume: musicVolume,
        loopMode: loopMode,
        loopCount: loopCount,
        musicFade: musicFade,
        logoPath: logoPath,
        logoPosition: logoPosition,
        logoScale: logoScale,
        sourceWidth: _dim(probeText, 1),
        sourceHeight: _dim(probeText, 2),
        inputDurationSeconds: _duration(probeText),
      ),
    );
    _active = proc;
    try {
      final out = proc.stdout.transform(const SystemEncoding().decoder).join();
      final err = proc.stderr.transform(const SystemEncoding().decoder).join();
      final code = await proc.exitCode;
      return ProcessResult(proc.pid, code, await out, await err);
    } finally {
      if (identical(_active, proc)) _active = null;
    }
  }
}
