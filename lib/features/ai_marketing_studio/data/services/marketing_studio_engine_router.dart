import 'dart:io';

enum StudioEngine { localFfmpeg, dartImage, cloud }

/// Best-system router: same Studio UI everywhere, engine per device.
/// Windows/desktop: bundled FFmpeg. Phone image tools: Dart on-device.
/// Phone heavy video/audio tools: TMG cloud FFmpeg backend.
class MarketingStudioEngineRouter {
  static const imageTools = {
    'Compress',
    'Convert',
    'Resize for social',
    'Crop & rotate',
    'Blur region',
  };

  static bool get isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  static StudioEngine engineFor(String tool, {required bool isImageSource}) {
    if (isImageSource && imageTools.contains(tool)) {
      return StudioEngine.dartImage;
    }
    if (isDesktop) return StudioEngine.localFfmpeg;
    return StudioEngine.cloud;
  }

  static String get deviceLabel => isDesktop
      ? 'Desktop engine: local FFmpeg, offline'
      : 'Phone engine: image on-device, video via TMG cloud';
}
