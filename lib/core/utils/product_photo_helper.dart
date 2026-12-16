import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_theme.dart';

class ProductPhotoHelper {
  static final ImagePicker _picker = ImagePicker();
  static final LinkedHashMap<int, Uint8List> _decodedCache =
      LinkedHashMap<int, Uint8List>();
  static const int _maxCachedThumbnails = 120;

  static const int maxFirestoreDataUriChars = 650000;

  static Future<String?> pickCompressedPhoto({
    ImageSource source = ImageSource.gallery,
  }) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 480,
        maxHeight: 480,
        imageQuality: 70,
      );
      if (picked == null) return null;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) return null;
      final encoded = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      if (encoded.length <= maxFirestoreDataUriChars) return encoded;

      // Second pass at tighter resolution/quality for high-res phone cameras
      final compact = await _picker.pickImage(
        source: source,
        maxWidth: 320,
        maxHeight: 320,
        imageQuality: 52,
      );
      if (compact == null) return null;
      final compactBytes = await compact.readAsBytes();
      if (compactBytes.isEmpty) return null;
      final compactEncoded =
          'data:image/jpeg;base64,${base64Encode(compactBytes)}';
      if (compactEncoded.length > maxFirestoreDataUriChars) return null;
      return compactEncoded;
    } catch (_) {
      return null;
    }
  }

  static String sanitizeImageSource(String? raw) {
    var clean = (raw ?? '').trim();
    if (clean.isEmpty) return '';
    if (clean.startsWith('data:image/') && clean.contains(';base64,')) {
      clean = clean.replaceAll(RegExp(r'\s+'), '');
      return clean.length <= maxFirestoreDataUriChars ? clean : '';
    }
    if (clean.startsWith('www.')) {
      clean = 'https://$clean';
    }
    final uri = Uri.tryParse(clean);
    if (uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.contains('.')) {
      return clean;
    }
    return '';
  }

  static Uint8List? _decodeDataUri(String dataUri) {
    try {
      final key = dataUri.hashCode ^ dataUri.length;
      final cached = _decodedCache.remove(key);
      if (cached != null) {
        _decodedCache[key] = cached;
        return cached;
      }
      final comma = dataUri.indexOf(',');
      if (comma < 0) return null;
      final bytes = base64Decode(dataUri.substring(comma + 1));
      if (bytes.isEmpty) return null;
      if (_decodedCache.length >= _maxCachedThumbnails) {
        _decodedCache.remove(_decodedCache.keys.first);
      }
      _decodedCache[key] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  static Widget buildThumbnail(String? rawUrl, {double size = 64}) {
    final clean = sanitizeImageSource(rawUrl);
    if (clean.startsWith('data:image/')) {
      final bytes = _decodeDataUri(clean);
      if (bytes != null && bytes.isNotEmpty) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: (size * 2).round(),
            errorBuilder: (ctx, err, stack) => placeholder(size),
          ),
        );
      }
    }
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          clean,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          cacheWidth: (size * 2).round(),
          errorBuilder: (ctx, err, stack) => placeholder(size),
        ),
      );
    }
    return placeholder(size);
  }

  static Widget placeholder(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: TmgColors.primaryNavy.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.storefront, color: TmgColors.primaryNavy),
    );
  }
}