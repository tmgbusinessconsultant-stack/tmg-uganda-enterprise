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

  static MarketingImageToolResult enhance(
    Uint8List bytes, {
    String filter = 'auto',
    double brightness = 0,
    double contrast = 0,
    double saturation = 0,
    double warmth = 0,
    bool vignette = false,
    String text = '',
    Uint8List? logoBytes,
    int border = 0,
  }) {
    var image = _decode(bytes);
    image = img.bakeOrientation(image);
    switch (filter) {
      case 'auto':
        image = img.adjustColor(
          image,
          contrast: 1.08,
          saturation: 1.15,
          brightness: 1.03,
        );
        break;
      case 'vivid':
        image = img.adjustColor(image, contrast: 1.15, saturation: 1.45);
        break;
      case 'warm':
        image = img.adjustColor(image, saturation: 1.1);
        image = img.colorOffset(image, red: 18, blue: -18);
        break;
      case 'cool':
        image = img.colorOffset(image, red: -14, blue: 20);
        break;
      case 'bw':
        image = img.grayscale(image);
        break;
      case 'sepia':
        image = img.sepia(image);
        break;
      case 'vintage':
        image = img.sepia(image);
        image = img.adjustColor(image, contrast: 0.9, saturation: 0.8);
        break;
      case 'drama':
        image = img.adjustColor(
          image,
          contrast: 1.3,
          saturation: 0.85,
          brightness: 0.95,
        );
        break;
    }
    if (brightness != 0 || contrast != 0 || saturation != 0) {
      image = img.adjustColor(
        image,
        brightness: 1 + brightness,
        contrast: 1 + contrast,
        saturation: 1 + saturation,
      );
    }
    if (warmth != 0) {
      final w = (warmth * 60).round();
      image = img.colorOffset(image, red: w, blue: -w);
    }
    image = img.convolution(image, filter: [0, -1, 0, -1, 5, -1, 0, -1, 0]);
    if (vignette) image = img.vignette(image);
    if (logoBytes != null) {
      final logo = _decode(logoBytes);
      final w = (image.width * 0.22).round();
      final scaled = img.copyResize(logo, width: w);
      img.compositeImage(
        image,
        scaled,
        dstX: image.width - w - 24,
        dstY: image.height - scaled.height - 24,
      );
    }
    if (text.trim().isNotEmpty) {
      final t = text.trim();
      img.fillRect(
        image,
        x1: 0,
        y1: image.height - 90,
        x2: image.width,
        y2: image.height,
        color: img.ColorRgba8(0, 0, 0, 160),
      );
      img.drawString(
        image,
        t,
        font: img.arial48,
        x: 24,
        y: image.height - 72,
        color: img.ColorRgb8(255, 255, 255),
      );
    }
    if (border > 0) {
      final framed = img.Image(
        width: image.width + border * 2,
        height: image.height + border * 2,
      );
      img.fill(framed, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(framed, image, dstX: border, dstY: border);
      image = framed;
    }
    return _jpg(image, 92);
  }

  static MarketingImageToolResult blurBoxes(
    Uint8List bytes,
    List<List<double>> boxes, {
    int radius = 18,
  }) {
    var image = img.bakeOrientation(_decode(bytes));
    for (final b in boxes) {
      final x = (b[0] * image.width).round().clamp(0, image.width - 1);
      final y = (b[1] * image.height).round().clamp(0, image.height - 1);
      final w = (b[2] * image.width).round().clamp(1, image.width - x);
      final h = (b[3] * image.height).round().clamp(1, image.height - y);
      final region = img.gaussianBlur(
        img.copyCrop(image, x: x, y: y, width: w, height: h),
        radius: radius,
      );
      img.compositeImage(image, region, dstX: x, dstY: y);
    }
    return _jpg(image, 92);
  }

  static MarketingImageToolResult collage(
    List<Uint8List> photos, {
    int size = 1080,
  }) {
    if (photos.length < 2) {
      throw ArgumentError('Collage needs at least 2 photos. Use Batch select.');
    }
    final canvas = img.Image(width: size, height: size);
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
    final n = photos.length.clamp(2, 4);
    final cols = n == 2 ? 1 : 2;
    final rows = n == 2 ? 2 : 2;
    final cw = size ~/ cols, ch = size ~/ rows;
    for (var i = 0; i < n; i++) {
      var photo = img.bakeOrientation(_decode(photos[i]));
      final scale = (cw / photo.width) > (ch / photo.height)
          ? cw / photo.width
          : ch / photo.height;
      photo = img.copyResize(
        photo,
        width: (photo.width * scale).ceil(),
        height: (photo.height * scale).ceil(),
      );
      photo = img.copyCrop(
        photo,
        x: (photo.width - cw) ~/ 2,
        y: (photo.height - ch) ~/ 2,
        width: cw,
        height: ch,
      );
      img.compositeImage(
        canvas,
        photo,
        dstX: (i % cols) * cw,
        dstY: (i ~/ cols) * ch,
      );
    }
    return _jpg(canvas, 92);
  }
}
