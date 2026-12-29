import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_theme.dart';

class _ProductVisualSpec {
  final IconData icon;
  final Color primary;
  final Color secondary;
  final String tag;

  const _ProductVisualSpec({
    required this.icon,
    required this.primary,
    required this.secondary,
    required this.tag,
  });
}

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

  static _ProductVisualSpec _resolveVisualSpec(
    String? itemName,
    String? category,
  ) {
    final text = '${itemName ?? ''} ${category ?? ''}'.toLowerCase();

    // 1. Coffee, Tea & Hot Beverages
    if (text.contains('coffee') ||
        text.contains('arabica') ||
        text.contains('espresso') ||
        text.contains('tea')) {
      return const _ProductVisualSpec(
        icon: Icons.coffee_rounded,
        primary: Color(0xFF78350F),
        secondary: TmgColors.warning,
        tag: 'CAFE',
      );
    }

    // 2. Water, Juice & Bottled Beverages
    if (text.contains('water') ||
        text.contains('beverage') ||
        text.contains('juice') ||
        text.contains('soda') ||
        text.contains('drink')) {
      return const _ProductVisualSpec(
        icon: Icons.local_drink_rounded,
        primary: Color(0xFF0369A1),
        secondary: Color(0xFF0EA5E9),
        tag: 'DRINK',
      );
    }

    // 3. Dairy, Milk & Bakery
    if (text.contains('milk') ||
        text.contains('dairy') ||
        text.contains('cheese') ||
        text.contains('yogurt')) {
      return const _ProductVisualSpec(
        icon: Icons.egg_alt_rounded,
        primary: Color(0xFF1D4ED8),
        secondary: Color(0xFF60A5FA),
        tag: 'DAIRY',
      );
    }
    if (text.contains('bread') ||
        text.contains('loaf') ||
        text.contains('sourdough') ||
        text.contains('bakery') ||
        text.contains('cake')) {
      return const _ProductVisualSpec(
        icon: Icons.bakery_dining_rounded,
        primary: Color(0xFFB45309),
        secondary: Color(0xFFF59E0B),
        tag: 'BAKE',
      );
    }

    // 4. Rice, Sugar, Grains & Groceries
    if (text.contains('rice') ||
        text.contains('sugar') ||
        text.contains('flour') ||
        text.contains('grain') ||
        text.contains('grocer') ||
        text.contains('oil')) {
      return const _ProductVisualSpec(
        icon: Icons.shopping_basket_rounded,
        primary: Color(0xFF15803D),
        secondary: Color(0xFF22C55E),
        tag: 'FRESH',
      );
    }

    // 5. Receipt Rolls, Paper, Soap & Household
    if (text.contains('receipt') ||
        text.contains('roll') ||
        text.contains('thermal') ||
        text.contains('paper') ||
        text.contains('stationery')) {
      return const _ProductVisualSpec(
        icon: Icons.receipt_long_rounded,
        primary: Color(0xFF334155),
        secondary: TmgColors.statusGrey,
        tag: 'POS',
      );
    }
    if (text.contains('soap') ||
        text.contains('household') ||
        text.contains('detergent') ||
        text.contains('clean')) {
      return const _ProductVisualSpec(
        icon: Icons.cleaning_services_rounded,
        primary: Color(0xFF0F766E),
        secondary: Color(0xFF14B8A6),
        tag: 'HOME',
      );
    }

    // 6. Pharmacy, Medical & Clinic
    if (text.contains('pharma') ||
        text.contains('med') ||
        text.contains('tablet') ||
        text.contains('syrup') ||
        text.contains('clinic') ||
        text.contains('capsule')) {
      return const _ProductVisualSpec(
        icon: Icons.medical_services_rounded,
        primary: Color(0xFFBE123C),
        secondary: Color(0xFFF43F5E),
        tag: 'MED',
      );
    }

    // 7. Restaurant & Hospitality
    if (text.contains('burger') ||
        text.contains('pizza') ||
        text.contains('meal') ||
        text.contains('restaurant') ||
        text.contains('food') ||
        text.contains('chicken')) {
      return const _ProductVisualSpec(
        icon: Icons.restaurant_rounded,
        primary: Color(0xFFC2410C),
        secondary: Color(0xFFFB923C),
        tag: 'MENU',
      );
    }

    // 8. Hardware, Construction & Auto
    if (text.contains('cement') ||
        text.contains('hardware') ||
        text.contains('tool') ||
        text.contains('paint') ||
        text.contains('pipe') ||
        text.contains('auto')) {
      return const _ProductVisualSpec(
        icon: Icons.handyman_rounded,
        primary: Color(0xFF9A3412),
        secondary: Color(0xFFEA580C),
        tag: 'BUILD',
      );
    }

    // 9. Electronics, Mobile & Telecom
    if (text.contains('phone') ||
        text.contains('laptop') ||
        text.contains('charger') ||
        text.contains('cable') ||
        text.contains('electronic') ||
        text.contains('sim')) {
      return const _ProductVisualSpec(
        icon: Icons.devices_rounded,
        primary: Color(0xFF4338CA),
        secondary: Color(0xFF6366F1),
        tag: 'TECH',
      );
    }

    // 10. Salon, Cosmetics & Fashion
    if (text.contains('salon') ||
        text.contains('hair') ||
        text.contains('beauty') ||
        text.contains('cosmetic') ||
        text.contains('fashion') ||
        text.contains('shirt')) {
      return const _ProductVisualSpec(
        icon: Icons.spa_rounded,
        primary: Color(0xFF86198F),
        secondary: Color(0xFFD946EF),
        tag: 'STYLE',
      );
    }

    // 11. Water Utility, SACCO, School & Property Rentals
    if (text.contains('meter') || text.contains('utility')) {
      return const _ProductVisualSpec(
        icon: Icons.water_drop_rounded,
        primary: Color(0xFF0284C7),
        secondary: Color(0xFF38BDF8),
        tag: 'UTIL',
      );
    }
    if (text.contains('sacco') ||
        text.contains('loan') ||
        text.contains('school') ||
        text.contains('tuition') ||
        text.contains('rent')) {
      return const _ProductVisualSpec(
        icon: Icons.account_balance_rounded,
        primary: TmgColors.brand,
        secondary: Color(0xFF1E40AF),
        tag: 'ACCT',
      );
    }

    // Default Executive Product Tile
    return const _ProductVisualSpec(
      icon: Icons.inventory_2_rounded,
      primary: TmgColors.primaryNavy,
      secondary: Color(0xFF1E3A8A),
      tag: 'ITEM',
    );
  }

  static Widget buildThumbnail(
    String? rawUrl, {
    double size = 64,
    String? itemName,
    String? category,
  }) {
    final clean = sanitizeImageSource(rawUrl);
    if (clean.startsWith('data:image/')) {
      final bytes = _decodeDataUri(clean);
      if (bytes != null && bytes.isNotEmpty) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: (size * 2).round(),
            errorBuilder: (ctx, err, stack) =>
                placeholder(size, itemName: itemName, category: category),
          ),
        );
      }
    }
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          clean,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          cacheWidth: (size * 2).round(),
          errorBuilder: (ctx, err, stack) =>
              placeholder(size, itemName: itemName, category: category),
        ),
      );
    }
    return placeholder(size, itemName: itemName, category: category);
  }

  static Widget placeholder(double size, {String? itemName, String? category}) {
    final spec = _resolveVisualSpec(itemName, category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.primary, spec.secondary],
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: spec.primary.withValues(alpha: 0.22),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: -6,
            top: -6,
            child: Container(
              width: size * 0.45,
              height: size * 0.45,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: TmgColors.onBrand.withValues(alpha: 0.14),
              ),
            ),
          ),
          Icon(spec.icon, color: TmgColors.onBrand, size: size * 0.48),
        ],
      ),
    );
  }

  static Widget buildBanner(
    String? rawUrl, {
    double height = 92,
    String? itemName,
    String? category,
  }) {
    final clean = sanitizeImageSource(rawUrl);
    Widget img(Widget w) =>
        SizedBox(height: height, width: double.infinity, child: w);
    if (clean.startsWith('data:image/')) {
      final bytes = _decodeDataUri(clean);
      if (bytes != null && bytes.isNotEmpty) {
        return img(
          Image.memory(
            bytes,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: 480,
            errorBuilder: (a, b, s) =>
                _bannerPlaceholder(height, itemName, category),
          ),
        );
      }
    }
    if (clean.startsWith('http')) {
      return img(
        Image.network(
          clean,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          cacheWidth: 480,
          errorBuilder: (a, b, s) =>
              _bannerPlaceholder(height, itemName, category),
        ),
      );
    }
    return _bannerPlaceholder(height, itemName, category);
  }

  static Widget _bannerPlaceholder(
    double height,
    String? itemName,
    String? category,
  ) {
    final spec = _resolveVisualSpec(itemName, category);
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.primary, spec.secondary],
        ),
      ),
      child: Icon(spec.icon, color: TmgColors.onBrand, size: 44),
    );
  }
}
