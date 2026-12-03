import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_theme.dart';

class ProductPhotoHelper {
  static final ImagePicker _picker = ImagePicker();

  static const int maxFirestoreDataUriChars = 650000;

  static Future<String?> pickCompressedPhoto({ImageSource source = ImageSource.gallery}) async {
    try {
      final picked = await _picker.pickImage(source: source, maxWidth: 480, maxHeight: 480, imageQuality: 70);
      if (picked == null) return null;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) return null;
      final encoded = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      if (encoded.length > maxFirestoreDataUriChars) return null;
      return encoded;
    } catch (_) { return null; }
  }

  static String sanitizeImageSource(String? raw) {
    final clean = (raw ?? '').trim();
    if (clean.isEmpty) return '';
    if (clean.startsWith('data:image/') && clean.contains(';base64,') && clean.length <= maxFirestoreDataUriChars) return clean;
    final uri = Uri.tryParse(clean);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.contains('.')) return clean;
    return '';
  }

  static Uint8List? _decodeDataUri(String dataUri) {
    try {
      final comma = dataUri.indexOf(',');
      if (comma < 0) return null;
      return base64Decode(dataUri.substring(comma + 1));
    } catch (_) { return null; }
  }

  static Widget buildThumbnail(String? rawUrl, {double size = 64}) {
    final clean = sanitizeImageSource(rawUrl);
    if (clean.startsWith('data:image/')) {
      final bytes = _decodeDataUri(clean);
      if (bytes != null && bytes.isNotEmpty) {
        return ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(bytes, width: size, height: size, fit: BoxFit.cover, errorBuilder: (ctx, err, stack) => placeholder(size)));
      }
    }
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(clean, width: size, height: size, fit: BoxFit.cover, errorBuilder: (ctx, err, stack) => placeholder(size)));
    }
    return placeholder(size);
  }

  static Widget placeholder(double size) {
    return Container(width: size, height: size, decoration: BoxDecoration(color: TmgColors.primaryNavy.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.storefront, color: TmgColors.primaryNavy));
  }
}