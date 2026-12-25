import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/models/marketing_media_asset.dart';
import '../services/marketing_media_validation_service.dart';

class MarketingMediaRepository {
  static const String _boxName = 'tmg_marketing_studio_v1';
  final Directory? storageRootOverride;

  const MarketingMediaRepository({this.storageRootOverride});

  Future<Box<String>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<String>(_boxName);
    }
    return Hive.openBox<String>(_boxName);
  }

  Future<Directory> _tenantMediaDir(String businessId) async {
    final cleanBiz = businessId.trim().replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );
    final base =
        storageRootOverride ?? await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${base.path}${Platform.pathSeparator}tmg_marketing_media${Platform.pathSeparator}$cleanBiz',
    );
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  String _metaKey(String businessId, String assetId) =>
      'media_asset_${businessId.trim()}_${assetId.trim()}';

  /// Validates, writes media binary to tenant-scoped disk directory (never base64 in Hive),
  /// and persists verified metadata.
  Future<MarketingMediaAsset> importBytes({
    required String businessId,
    required String originalFileName,
    required Uint8List bytes,
    int? durationMs,
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) {
      throw StateError(
        'Valid businessId is required to import customer media.',
      );
    }

    final inspection = MarketingMediaValidationService.inspectAndValidate(
      originalFileName: originalFileName,
      bytes: bytes,
    );

    final now = DateTime.now().toUtc();
    final assetId =
        'med_${inspection.mediaType.name}_${now.microsecondsSinceEpoch}';
    final dir = await _tenantMediaDir(cleanBiz);
    final filePath =
        '${dir.path}${Platform.pathSeparator}$assetId.${inspection.normalizedExtension}';
    final outFile = File(filePath);
    await outFile.writeAsBytes(bytes, flush: true);

    if (inspection.thumbnailPngBytes != null) {
      final thumbFile = File(
        '${dir.path}${Platform.pathSeparator}${assetId}_thumb.png',
      );
      await thumbFile.writeAsBytes(inspection.thumbnailPngBytes!, flush: true);
    }

    final asset = MarketingMediaAsset(
      assetId: assetId,
      businessId: cleanBiz,
      originalFileName: originalFileName.trim(),
      extension: inspection.normalizedExtension,
      mimeType: inspection.mimeType,
      mediaType: inspection.mediaType,
      fileSizeBytes: inspection.fileSizeBytes,
      sha256Checksum: inspection.sha256Checksum,
      localFilePath: filePath,
      widthPx: inspection.widthPx,
      heightPx: inspection.heightPx,
      durationMs: durationMs,
      thumbnailPngBytes: inspection.thumbnailPngBytes,
      importedAtUtc: now,
    );

    final box = await _openBox();
    await box.put(
      _metaKey(cleanBiz, assetId),
      jsonEncode(asset.toMetadataMap()),
    );
    return asset;
  }

  /// Lists tenant-scoped imported assets, verifying local file presence & SHA-256 integrity.
  Future<List<MarketingMediaAsset>> listAssets({
    required String businessId,
    MarketingMediaType? filterType,
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return const [];
    final prefix = 'media_asset_${cleanBiz}_';
    final box = await _openBox();
    final dir = await _tenantMediaDir(cleanBiz);
    final results = <MarketingMediaAsset>[];

    for (final key in box.keys.whereType<String>()) {
      if (!key.startsWith(prefix)) continue;
      final raw = box.get(key);
      if (raw == null || raw.trim().isEmpty) continue;

      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (map['businessId']?.toString().trim() != cleanBiz) continue;

      final candidate = MarketingMediaAsset.fromMetadataMap(map);
      if (filterType != null && candidate.mediaType != filterType) continue;

      final file = File(candidate.localFilePath);
      if (!file.existsSync()) continue;

      final diskBytes = await file.readAsBytes();
      final diskHash = sha256.convert(diskBytes).toString();
      if (diskHash != candidate.sha256Checksum) continue;

      Uint8List? thumbBytes;
      if (candidate.mediaType == MarketingMediaType.image) {
        final thumbFile = File(
          '${dir.path}${Platform.pathSeparator}${candidate.assetId}_thumb.png',
        );
        if (thumbFile.existsSync()) {
          thumbBytes = await thumbFile.readAsBytes();
        }
      }

      results.add(
        MarketingMediaAsset.fromMetadataMap(map, thumbnailPngBytes: thumbBytes),
      );
    }

    results.sort((a, b) => b.importedAtUtc.compareTo(a.importedAtUtc));
    return results;
  }

  Future<void> deleteAsset({
    required String businessId,
    required String assetId,
  }) async {
    final cleanBiz = businessId.trim();
    final cleanId = assetId.trim();
    if (cleanBiz.isEmpty || cleanId.isEmpty) return;

    final box = await _openBox();
    final key = _metaKey(cleanBiz, cleanId);
    final raw = box.get(key);
    if (raw != null && raw.trim().isNotEmpty) {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final path = map['localFilePath']?.toString() ?? '';
      if (path.isNotEmpty) {
        final f = File(path);
        if (f.existsSync()) await f.delete();
      }
      final dir = await _tenantMediaDir(cleanBiz);
      final thumb = File(
        '${dir.path}${Platform.pathSeparator}${cleanId}_thumb.png',
      );
      if (thumb.existsSync()) await thumb.delete();
    }
    await box.delete(key);
  }
}
