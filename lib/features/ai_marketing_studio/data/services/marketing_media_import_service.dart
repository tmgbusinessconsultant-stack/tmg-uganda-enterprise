import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../domain/models/marketing_media_asset.dart';
import '../repositories/marketing_media_repository.dart';

class MarketingMediaImportService {
  final MarketingMediaRepository repository;

  const MarketingMediaImportService({
    this.repository = const MarketingMediaRepository(),
  });

  /// Opens native file picker for offline customer photos, videos, and audio files.
  Future<List<MarketingMediaAsset>> pickAndImportMedia({
    required String businessId,
    MarketingMediaType? restrictToType,
  }) async {
    final List<String> allowedExtensions;
    switch (restrictToType) {
      case MarketingMediaType.image:
        allowedExtensions = const ['jpg', 'jpeg', 'png', 'webp'];
        break;
      case MarketingMediaType.video:
        allowedExtensions = const ['mp4', 'mov'];
        break;
      case MarketingMediaType.audio:
        allowedExtensions = const ['mp3', 'wav', 'aac'];
        break;
      case null:
        allowedExtensions = const [
          'jpg',
          'jpeg',
          'png',
          'webp',
          'mp4',
          'mov',
          'mp3',
          'wav',
          'aac',
        ];
        break;
    }

    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
    );
    if (files.isEmpty) {
      return const [];
    }

    final imported = <MarketingMediaAsset>[];
    for (final picked in files) {
      final path = picked.path;
      if (path == null || path.trim().isEmpty) continue;
      final Uint8List bytes = await XFile(path).readAsBytes();
      final asset = await repository.importBytes(
        businessId: businessId,
        originalFileName: picked.name,
        bytes: bytes,
      );
      imported.add(asset);
    }
    return imported;
  }
}
