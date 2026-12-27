import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_image_tool_service.dart';

void main() {
  Uint8List samplePng({int width = 400, int height = 200}) {
    final image = img.Image(width: width, height: height);
    img.fill(image, color: img.ColorRgb8(20, 80, 160));
    img.fillRect(
      image,
      x1: 50,
      y1: 50,
      x2: 150,
      y2: 120,
      color: img.ColorRgb8(255, 255, 255),
    );
    return Uint8List.fromList(img.encodePng(image));
  }

  test('STUDIO-003 compress and convert image', () {
    final source = samplePng(width: 2000, height: 1000);

    final compressed = MarketingImageToolService.compress(source);
    expect(compressed.extension, 'jpg');
    expect(compressed.width, 1600);
    expect(compressed.height, 800);
    expect(compressed.bytes, isNotEmpty);

    final converted = MarketingImageToolService.convert(
      source,
      targetExtension: 'jpg',
    );
    expect(converted.extension, 'jpg');
    expect(img.decodeImage(converted.bytes), isNotNull);

    expect(
      () => MarketingImageToolService.convert(source, targetExtension: 'mp4'),
      throwsArgumentError,
    );
  });

  test('STUDIO-003 resize for social, rotate, blur region', () {
    final source = samplePng();

    final social = MarketingImageToolService.resizeForSocial(
      source,
      targetWidth: 1080,
      targetHeight: 1920,
    );
    expect(social.width, 1080);
    expect(social.height, 1920);

    final rotated = MarketingImageToolService.cropAndRotate(source);
    expect(rotated.width, 200);
    expect(rotated.height, 400);

    final blurred = MarketingImageToolService.blurRegion(
      source,
      x: 40,
      y: 40,
      width: 120,
      height: 90,
    );
    expect(blurred.width, 400);
    expect(blurred.height, 200);
    expect(img.decodeImage(blurred.bytes), isNotNull);
  });

  test('STUDIO-003 rejects corrupt image', () {
    expect(
      () => MarketingImageToolService.compress(Uint8List.fromList([1, 2, 3])),
      throwsArgumentError,
    );
  });
}
