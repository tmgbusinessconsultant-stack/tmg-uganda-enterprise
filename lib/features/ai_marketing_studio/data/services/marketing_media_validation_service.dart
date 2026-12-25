import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

import '../../domain/models/marketing_media_asset.dart';

class ValidatedMediaInspection {
  final MarketingMediaType mediaType;
  final String normalizedExtension;
  final String mimeType;
  final int fileSizeBytes;
  final String sha256Checksum;
  final int? widthPx;
  final int? heightPx;
  final Uint8List? thumbnailPngBytes;

  const ValidatedMediaInspection({
    required this.mediaType,
    required this.normalizedExtension,
    required this.mimeType,
    required this.fileSizeBytes,
    required this.sha256Checksum,
    this.widthPx,
    this.heightPx,
    this.thumbnailPngBytes,
  });
}

class MarketingMediaValidationService {
  const MarketingMediaValidationService._();

  static const int maxImageBytes = 25 * 1024 * 1024; // 25 MB
  static const int maxVideoBytes = 250 * 1024 * 1024; // 250 MB
  static const int maxAudioBytes = 50 * 1024 * 1024; // 50 MB

  static const Set<String> supportedImageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
  };
  static const Set<String> supportedVideoExtensions = {'mp4', 'mov'};
  static const Set<String> supportedAudioExtensions = {'mp3', 'wav', 'aac'};

  static String _extractExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return '';
    return fileName.substring(dot + 1).trim().toLowerCase();
  }

  static bool _matchesMagicBytes(String ext, Uint8List bytes) {
    if (bytes.length < 8) return false;
    switch (ext) {
      case 'png':
        return bytes[0] == 0x89 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x4E &&
            bytes[3] == 0x47;
      case 'jpg':
      case 'jpeg':
        return bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
      case 'webp':
        return bytes.length >= 12 &&
            bytes[0] == 0x52 &&
            bytes[1] == 0x49 &&
            bytes[2] == 0x46 &&
            bytes[3] == 0x46 &&
            bytes[8] == 0x57 &&
            bytes[9] == 0x45 &&
            bytes[10] == 0x42 &&
            bytes[11] == 0x50;
      case 'mp4':
      case 'mov':
        return bytes.length >= 12 &&
            bytes[4] == 0x66 &&
            bytes[5] == 0x74 &&
            bytes[6] == 0x79 &&
            bytes[7] == 0x70;
      case 'wav':
        return bytes.length >= 12 &&
            bytes[0] == 0x52 &&
            bytes[1] == 0x49 &&
            bytes[2] == 0x46 &&
            bytes[3] == 0x46 &&
            bytes[8] == 0x57 &&
            bytes[9] == 0x41 &&
            bytes[10] == 0x56 &&
            bytes[11] == 0x45;
      case 'mp3':
        final hasId3 = bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33;
        final hasFrameSync = bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0;
        return hasId3 || hasFrameSync;
      case 'aac':
        return bytes[0] == 0xFF && (bytes[1] & 0xF0) == 0xF0;
      default:
        return false;
    }
  }

  static String _mimeForExtension(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'mp3':
        return 'audio/mpeg';
      case 'wav':
        return 'audio/wav';
      case 'aac':
        return 'audio/aac';
      default:
        return 'application/octet-stream';
    }
  }

  /// Validates imported media bytes against extension, magic header, size limits, and image decoding.
  static ValidatedMediaInspection inspectAndValidate({
    required String originalFileName,
    required Uint8List bytes,
  }) {
    final cleanName = originalFileName.trim();
    if (cleanName.isEmpty) {
      throw const FormatException('Media file name cannot be empty.');
    }
    if (bytes.isEmpty) {
      throw const FormatException('Cannot import an empty media file.');
    }

    final ext = _extractExtension(cleanName);
    final MarketingMediaType mediaType;
    final int maxAllowedBytes;

    if (supportedImageExtensions.contains(ext)) {
      mediaType = MarketingMediaType.image;
      maxAllowedBytes = maxImageBytes;
    } else if (supportedVideoExtensions.contains(ext)) {
      mediaType = MarketingMediaType.video;
      maxAllowedBytes = maxVideoBytes;
    } else if (supportedAudioExtensions.contains(ext)) {
      mediaType = MarketingMediaType.audio;
      maxAllowedBytes = maxAudioBytes;
    } else {
      throw FormatException(
        'Unsupported media format ".$ext". Supported: JPG, PNG, WebP, MP4, MOV, MP3, WAV, AAC.',
      );
    }

    if (bytes.length > maxAllowedBytes) {
      throw FormatException(
        'File "$cleanName" exceeds maximum allowed size (${maxAllowedBytes ~/ (1024 * 1024)} MB).',
      );
    }

    if (!_matchesMagicBytes(ext, bytes)) {
      throw FormatException(
        'File "$cleanName" failed binary header validation for .$ext.',
      );
    }

    int? widthPx;
    int? heightPx;
    Uint8List? thumbBytes;

    if (mediaType == MarketingMediaType.image) {
      final decoded = img.decodeImage(bytes);
      if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
        throw FormatException(
          'Corrupted or unreadable image file "$cleanName".',
        );
      }
      widthPx = decoded.width;
      heightPx = decoded.height;
      final thumb = decoded.width > 240
          ? img.copyResize(decoded, width: 240)
          : decoded;
      thumbBytes = Uint8List.fromList(img.encodePng(thumb));
    }

    final digest = sha256.convert(bytes).toString();
    return ValidatedMediaInspection(
      mediaType: mediaType,
      normalizedExtension: ext,
      mimeType: _mimeForExtension(ext),
      fileSizeBytes: bytes.length,
      sha256Checksum: digest,
      widthPx: widthPx,
      heightPx: heightPx,
      thumbnailPngBytes: thumbBytes,
    );
  }
}
