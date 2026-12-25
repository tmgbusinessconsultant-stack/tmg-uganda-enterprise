import '../../domain/models/marketing_video_timeline.dart';

class MarketingSubtitleService {
  const MarketingSubtitleService._();

  static String _formatSrtTimestamp(int totalMs) {
    final safeMs = totalMs.clamp(0, 359999999);
    final hours = safeMs ~/ 3600000;
    final minutes = (safeMs % 3600000) ~/ 60000;
    final seconds = (safeMs % 60000) ~/ 1000;
    final millis = safeMs % 1000;
    final hh = hours.toString().padLeft(2, '0');
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    final mmm = millis.toString().padLeft(3, '0');
    return '$hh:$mm:$ss,$mmm';
  }

  /// Generates a standard SubRip (.srt) subtitle track synchronized to exact timeline clip durations.
  static String generateSrtFromTimeline(MarketingVideoTimeline timeline) {
    final buffer = StringBuffer();
    int cursorMs = 0;
    int cueIndex = 1;

    for (final clip in timeline.videoClips) {
      final startMs = cursorMs;
      final endMs = cursorMs + clip.durationMs;
      cursorMs = endMs;

      final caption = clip.textOverlay.trim().isNotEmpty
          ? clip.textOverlay.trim()
          : clip.title.trim();
      if (caption.isEmpty) continue;

      buffer.writeln(cueIndex);
      buffer.writeln(
        '${_formatSrtTimestamp(startMs)} --> ${_formatSrtTimestamp(endMs)}',
      );
      buffer.writeln(caption);
      buffer.writeln();
      cueIndex++;
    }

    return buffer.toString().trimRight();
  }
}
