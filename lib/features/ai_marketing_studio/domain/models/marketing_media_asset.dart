import 'dart:typed_data';

enum MarketingMediaType {
  image('Photo'),
  video('Video'),
  audio('Audio');

  final String label;
  const MarketingMediaType(this.label);
}

class MarketingMediaAsset {
  final String assetId;
  final String businessId;
  final String originalFileName;
  final String extension;
  final String mimeType;
  final MarketingMediaType mediaType;
  final int fileSizeBytes;
  final String sha256Checksum;
  final String localFilePath;
  final int? widthPx;
  final int? heightPx;
  final int? durationMs;
  final Uint8List? thumbnailPngBytes;
  final DateTime importedAtUtc;

  const MarketingMediaAsset({
    required this.assetId,
    required this.businessId,
    required this.originalFileName,
    required this.extension,
    required this.mimeType,
    required this.mediaType,
    required this.fileSizeBytes,
    required this.sha256Checksum,
    required this.localFilePath,
    this.widthPx,
    this.heightPx,
    this.durationMs,
    this.thumbnailPngBytes,
    required this.importedAtUtc,
  });

  String get formattedSize {
    if (fileSizeBytes < 1024) return '$fileSizeBytes B';
    if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String get resolutionLabel =>
      (widthPx != null && heightPx != null) ? '${widthPx}x$heightPx' : '';

  Map<String, dynamic> toMetadataMap() => {
    'assetId': assetId,
    'businessId': businessId,
    'originalFileName': originalFileName,
    'extension': extension,
    'mimeType': mimeType,
    'mediaType': mediaType.name,
    'fileSizeBytes': fileSizeBytes,
    'sha256Checksum': sha256Checksum,
    'localFilePath': localFilePath,
    if (widthPx != null) 'widthPx': widthPx,
    if (heightPx != null) 'heightPx': heightPx,
    if (durationMs != null) 'durationMs': durationMs,
    'importedAtUtc': importedAtUtc.toIso8601String(),
  };

  factory MarketingMediaAsset.fromMetadataMap(
    Map<String, dynamic> m, {
    Uint8List? thumbnailPngBytes,
  }) {
    final type = MarketingMediaType.values.firstWhere(
      (e) => e.name == m['mediaType']?.toString(),
      orElse: () => MarketingMediaType.image,
    );
    return MarketingMediaAsset(
      assetId: m['assetId']?.toString() ?? '',
      businessId: m['businessId']?.toString() ?? '',
      originalFileName: m['originalFileName']?.toString() ?? 'media',
      extension: m['extension']?.toString() ?? '',
      mimeType: m['mimeType']?.toString() ?? 'application/octet-stream',
      mediaType: type,
      fileSizeBytes: (m['fileSizeBytes'] as num?)?.toInt() ?? 0,
      sha256Checksum: m['sha256Checksum']?.toString() ?? '',
      localFilePath: m['localFilePath']?.toString() ?? '',
      widthPx: (m['widthPx'] as num?)?.toInt(),
      heightPx: (m['heightPx'] as num?)?.toInt(),
      durationMs: (m['durationMs'] as num?)?.toInt(),
      thumbnailPngBytes: thumbnailPngBytes,
      importedAtUtc:
          DateTime.tryParse(m['importedAtUtc']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
