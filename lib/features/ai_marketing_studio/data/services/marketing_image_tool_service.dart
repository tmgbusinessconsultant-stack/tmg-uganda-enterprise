import 'dart:typed_data';

import 'package:image/image.dart' as img;

class MarketingImageToolResult {
  final Uint8List bytes;
  final String extension;
  final int width;
  final int height;

  const MarketingImageToolResult({
    required this.bytes,
    required this.extension,
    required this.width,
    required this.height,
  });
}

class MarketingImageToolService {
  static img.Image _decode(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw ArgumentError('Unsupported or corrupt image file.');
    }
    return decoded;
  }

  static MarketingImageToolResult _jpg(img.Image image, int quality) {
    return MarketingImageToolResult(
      bytes: Uint8List.fromList(img.encodeJpg(image, quality: quality)),
      extension: 'jpg',
      width: image.width,
      height: image.height,
    );
  }

  static MarketingImageToolResult compress(
    Uint8List bytes, {
    int quality = 70,
    int maxWidth = 1600,
  }) {
    var image = _decode(bytes);
    if (image.width > maxWidth) {
      image = img.copyResize(image, width: maxWidth);
    }
    return _jpg(image, quality.clamp(10, 95));
  }

  static MarketingImageToolResult convert(
    Uint8List bytes, {
    required String targetExtension,
  }) {
    final image = _decode(bytes);
    final ext = targetExtension.toLowerCase().replaceAll('.', '');
    if (ext == 'png') {
      return MarketingImageToolResult(
        bytes: Uint8List.fromList(img.encodePng(image)),
        extension: 'png',
        width: image.width,
        height: image.height,
      );
    }
    if (ext == 'jpg' || ext == 'jpeg') {
      return _jpg(image, 90);
    }
    throw ArgumentError('Image convert supports JPG and PNG only.');
  }

  static MarketingImageToolResult resizeForSocial(
    Uint8List bytes, {
    required int targetWidth,
    required int targetHeight,
  }) {
    final image = _decode(bytes);
    final scaleW = targetWidth / image.width;
    final scaleH = targetHeight / image.height;
    final scale = scaleW > scaleH ? scaleW : scaleH;
    final resized = img.copyResize(
      image,
      width: (image.width * scale).ceil(),
      height: (image.height * scale).ceil(),
    );
    final x = ((resized.width - targetWidth) / 2).floor();
    final y = ((resized.height - targetHeight) / 2).floor();
    final cropped = img.copyCrop(
      resized,
      x: x,
      y: y,
      width: targetWidth,
      height: targetHeight,
    );
    return _jpg(cropped, 90);
  }

  static MarketingImageToolResult cropAndRotate(
    Uint8List bytes, {
    int rotateDegrees = 90,
  }) {
    final image = _decode(bytes);
    final rotated = img.copyRotate(image, angle: rotateDegrees);
    return _jpg(rotated, 90);
  }

  static MarketingImageToolResult blurRegion(
    Uint8List bytes, {
    required int x,
    required int y,
    required int width,
    required int height,
    int radius = 12,
    String preset = 'top-left',
  }) {
    final image = _decode(bytes);
    final px = preset == 'top-right' || preset == 'bottom-right'
        ? image.width - width
        : preset == 'center'
        ? (image.width - width) ~/ 2
        : x;
    final py = preset == 'bottom-left' || preset == 'bottom-right'
        ? image.height - height
        : preset == 'center'
        ? (image.height - height) ~/ 2
        : y;
    final safeX = px.clamp(0, image.width - 1);
    final safeY = py.clamp(0, image.height - 1);
    final safeW = width.clamp(1, image.width - safeX);
    final safeH = height.clamp(1, image.height - safeY);
    final region = img.copyCrop(
      image,
      x: safeX,
      y: safeY,
      width: safeW,
      height: safeH,
    );
    final blurred = img.gaussianBlur(region, radius: radius.clamp(1, 40));
    img.compositeImage(image, blurred, dstX: safeX, dstY: safeY);
    return _jpg(image, 90);
  }
}
