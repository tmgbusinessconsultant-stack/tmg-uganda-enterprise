import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:image/image.dart' as img;
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_media_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_media_validation_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_media_asset.dart';
import 'package:tmg_app/features/ai_marketing_studio/presentation/widgets/marketing_media_library.dart';

Uint8List _samplePngBytes({int width = 320, int height = 240}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgba8(10, 25, 47, 255));
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _sampleMp4HeaderBytes() {
  return Uint8List.fromList([
    0x00,
    0x00,
    0x00,
    0x18,
    0x66,
    0x74,
    0x79,
    0x70,
    0x69,
    0x73,
    0x6F,
    0x6D,
    0x00,
    0x00,
    0x02,
    0x00,
    0x69,
    0x73,
    0x6F,
    0x6D,
    0x69,
    0x73,
    0x6F,
    0x32,
  ]);
}

Uint8List _sampleWavHeaderBytes() {
  return Uint8List.fromList([
    0x52,
    0x49,
    0x46,
    0x46,
    0x24,
    0x00,
    0x00,
    0x00,
    0x57,
    0x41,
    0x56,
    0x45,
    0x66,
    0x6D,
    0x74,
    0x20,
  ]);
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_e1_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  test('Phase E1-1: Validates supported Photo, Video, and Audio formats and rejects disguised/unsupported files', () {
    final png = _samplePngBytes();
    final pngInfo = MarketingMediaValidationService.inspectAndValidate(
      originalFileName: 'shawarma_platter.png',
      bytes: png,
    );
    expect(pngInfo.mediaType, MarketingMediaType.image);
    expect(pngInfo.widthPx, 320);
    expect(pngInfo.heightPx, 240);
    expect(pngInfo.thumbnailPngBytes, isNotNull);

    final mp4Info = MarketingMediaValidationService.inspectAndValidate(
      originalFileName: 'kitchen_promo.mp4',
      bytes: _sampleMp4HeaderBytes(),
    );
    expect(mp4Info.mediaType, MarketingMediaType.video);

    final wavInfo = MarketingMediaValidationService.inspectAndValidate(
      originalFileName: 'arabic_voiceover.wav',
      bytes: _sampleWavHeaderBytes(),
    );
    expect(wavInfo.mediaType, MarketingMediaType.audio);

    expect(
      () => MarketingMediaValidationService.inspectAndValidate(
        originalFileName: 'fake.png',
        bytes: Uint8List.fromList([
          0x4D,
          0x5A,
          0x90,
          0x00,
          0x03,
          0x00,
          0x00,
          0x00,
        ]),
      ),
      throwsFormatException,
    );

    expect(
      () => MarketingMediaValidationService.inspectAndValidate(
        originalFileName: 'script.exe',
        bytes: Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]),
      ),
      throwsFormatException,
    );
  });

  test('Phase E1-2: Persists imported media to tenant disk, survives full app restart, and isolates tenants', () async {
    final repo = MarketingMediaRepository(storageRootOverride: tempDir);

    final importedPhoto = await repo.importBytes(
      businessId: 'biz_doha_rest_01',
      originalFileName: 'mixed_grill.png',
      bytes: _samplePngBytes(width: 640, height: 480),
    );
    final importedVideo = await repo.importBytes(
      businessId: 'biz_doha_rest_01',
      originalFileName: 'chef_fire.mp4',
      bytes: _sampleMp4HeaderBytes(),
      durationMs: 8000,
    );

    expect(File(importedPhoto.localFilePath).existsSync(), isTrue);
    expect(File(importedVideo.localFilePath).existsSync(), isTrue);

    await Hive.close();
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');

    final reopened = await repo.listAssets(businessId: 'biz_doha_rest_01');
    expect(reopened.length, 2);
    expect(
      reopened.any((a) => a.originalFileName == 'mixed_grill.png'),
      isTrue,
    );
    expect(reopened.any((a) => a.originalFileName == 'chef_fire.mp4'), isTrue);

    final otherTenantAssets = await repo.listAssets(
      businessId: 'biz_foreign_99',
    );
    expect(otherTenantAssets, isEmpty);
  });

  testWidgets(
    'Phase E1-3: MarketingMediaLibrary widget renders imported assets and triggers selection callback',
    (tester) async {
      final repo = MarketingMediaRepository(storageRootOverride: tempDir);
      MarketingMediaAsset? asset;
      MarketingMediaAsset? tapped;

      await tester.runAsync(() async {
        asset = await repo.importBytes(
          businessId: 'biz_widget_e1',
          originalFileName: 'burger_combo.png',
          bytes: _samplePngBytes(),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MarketingMediaLibrary(
                  businessId: 'biz_widget_e1',
                  repository: repo,
                  onAssetSelected: (a) => tapped = a,
                ),
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pump();

      expect(find.text('burger_combo.png'), findsOneWidget);
      await tester.tap(find.byKey(Key('media_asset_card_${asset!.assetId}')));
      await tester.pump();
      expect(tapped?.assetId, asset!.assetId);
    },
  );
}
