import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ffmpeg_service.dart';

void main() {
  test('STUDIO-006 builds FFmpeg args for video and audio tools', () {
    final compress = MarketingFfmpegService.buildArgs(
      tool: 'Compress',
      inputPath: 'in.mp4',
      outputPath: 'out.mp4',
    );
    expect(compress, containsAll(['-i', 'in.mp4', 'libx264', 'out.mp4']));

    final trim = MarketingFfmpegService.buildArgs(
      tool: 'Trim',
      inputPath: 'in.mp4',
      outputPath: 'out.mp4',
      startSeconds: 5,
      durationSeconds: 10,
    );
    expect(trim, containsAll(['-ss', '5', '-t', '10']));

    final speed = MarketingFfmpegService.buildArgs(
      tool: 'Speed',
      inputPath: 'in.mp4',
      outputPath: 'out.mp4',
      speed: 2,
    );
    expect(speed.join(' '), contains('atempo=2.0'));

    final resize = MarketingFfmpegService.buildArgs(
      tool: 'Resize for social',
      inputPath: 'in.mp4',
      outputPath: 'out.mp4',
    );
    expect(resize.join(' '), contains('crop=1080:1920'));

    for (final tool in [
      'Convert',
      'Remove noise',
      'Volume & loudness',
      'Remove silence',
      'Crop & rotate',
      'Loop & reverse',
      'Blur region',
      'Extract frames',
      'Make video from audio',
    ]) {
      final args = MarketingFfmpegService.buildArgs(
        tool: tool,
        inputPath: 'in.mp4',
        outputPath: 'out.mp4',
      );
      expect(args.last, 'out.mp4', reason: tool);
    }
  });

  test('STUDIO-006 merge and music need second input, unknown tool throws', () {
    expect(
      () => MarketingFfmpegService.buildArgs(
        tool: 'Merge',
        inputPath: 'a.mp4',
        outputPath: 'out.mp4',
      ),
      throwsArgumentError,
    );
    final merge = MarketingFfmpegService.buildArgs(
      tool: 'Merge',
      inputPath: 'a.mp4',
      secondInputPath: 'b.mp4',
      outputPath: 'out.mp4',
    );
    expect(merge, contains('b.mp4'));

    final vocal = MarketingFfmpegService.buildArgs(
      tool: 'Vocal remover',
      inputPath: 'in.mp3',
      outputPath: 'out.mp3',
    );
    expect(vocal.join(' '), contains('pan=stereo'));

    final overlay = MarketingFfmpegService.buildArgs(
      tool: 'Overlay',
      inputPath: 'in.mp4',
      outputPath: 'out.mp4',
    );
    expect(overlay.join(' '), contains('drawtext'));

    expect(
      () => MarketingFfmpegService.buildArgs(
        tool: 'Subtitles',
        inputPath: 'in.mp4',
        outputPath: 'out.mp4',
      ),
      throwsArgumentError,
    );
    final subs = MarketingFfmpegService.buildArgs(
      tool: 'Subtitles',
      inputPath: 'in.mp4',
      secondInputPath: 'subs.srt',
      outputPath: 'out.mp4',
    );
    expect(subs, containsAll(['subs.srt', 'mov_text']));
  });

  test('STUDIO-011 resolves bundled FFmpeg before PATH', () {
    expect(
      MarketingFfmpegService.resolveExecutable(
        environment: const {'TMG_FFMPEG': r'C:\tools\ffmpeg.exe'},
        executableDir: r'C:\TMG',
        exists: (path) => path == r'C:\tools\ffmpeg.exe',
      ),
      r'C:\tools\ffmpeg.exe',
    );
    final bundled = [
      'tools',
      Platform.isWindows ? 'ffmpeg.exe' : 'ffmpeg',
    ].join(Platform.pathSeparator);
    expect(
      MarketingFfmpegService.resolveExecutable(
        environment: const {},
        executableDir: r'C:\TMG',
        exists: (path) => path.endsWith(bundled),
      ),
      endsWith(bundled),
    );
    expect(
      MarketingFfmpegService.resolveExecutable(
        environment: const {},
        executableDir: r'C:\TMG',
        exists: (_) => false,
      ),
      'ffmpeg',
    );
  });
}
