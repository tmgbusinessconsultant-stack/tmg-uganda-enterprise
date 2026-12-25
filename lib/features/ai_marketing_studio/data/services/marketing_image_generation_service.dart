import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_models.dart';

class MarketingImageGenerationService {
  const MarketingImageGenerationService._();

  static bool isRtlLanguage(String language) =>
      language.trim().toLowerCase() == 'ar';

  static bool containsArabicScript(String text) {
    for (final rune in text.runes) {
      if ((rune >= 0x0600 && rune <= 0x06FF) ||
          (rune >= 0x0750 && rune <= 0x077F) ||
          (rune >= 0x08A0 && rune <= 0x08FF)) {
        return true;
      }
    }
    return false;
  }

  /// Preserves printable Latin/Unicode text for metadata while providing bitmap-safe fallback
  /// when non-ASCII glyphs (e.g., Arabic) are rendered onto the built-in bitmap font canvas.
  static String normalizeDisplayCopy(
    String input, {
    required String fallbackLabel,
  }) {
    final clean = input.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.isEmpty) return fallbackLabel;
    return clean;
  }

  static String _bitmapSafeText(String input, {required String rtlFallback}) {
    final clean = input.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.isEmpty) return '';
    final asciiBuf = StringBuffer();
    var nonAsciiCount = 0;
    for (final code in clean.runes) {
      if (code >= 32 && code <= 126) {
        asciiBuf.writeCharCode(code);
      } else {
        nonAsciiCount++;
        asciiBuf.write(' ');
      }
    }
    final asciiClean = asciiBuf
        .toString()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (asciiClean.isEmpty && nonAsciiCount > 0) {
      return rtlFallback;
    }
    return asciiClean.isEmpty ? rtlFallback : asciiClean;
  }

  static img.ColorRgba8 _parseHexColor(
    String hex, {
    required img.ColorRgba8 fallback,
  }) {
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length != 6 && cleaned.length != 8) {
      return fallback;
    }
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed == null) return fallback;
    if (cleaned.length == 6) {
      final r = (parsed >> 16) & 0xFF;
      final g = (parsed >> 8) & 0xFF;
      final b = parsed & 0xFF;
      return img.ColorRgba8(r, g, b, 255);
    }
    final a = (parsed >> 24) & 0xFF;
    final r = (parsed >> 16) & 0xFF;
    final g = (parsed >> 8) & 0xFF;
    final b = parsed & 0xFF;
    return img.ColorRgba8(r, g, b, a);
  }

  static List<String> _wrapText(
    String text,
    int maxCharsPerLine,
    int maxLines,
  ) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) return const [];
    final words = normalized.split(' ');
    final lines = <String>[];
    var current = '';
    for (final w in words) {
      final candidate = current.isEmpty ? w : '$current $w';
      if (candidate.length <= maxCharsPerLine) {
        current = candidate;
      } else {
        if (current.isNotEmpty) {
          lines.add(current);
          if (lines.length >= maxLines) return lines;
        }
        current = w.length > maxCharsPerLine
            ? w.substring(0, maxCharsPerLine)
            : w;
      }
    }
    if (current.isNotEmpty && lines.length < maxLines) {
      lines.add(current);
    }
    return lines;
  }

  /// Renders a branded promotional graphic (PNG or JPEG) supporting RTL/Arabic & multilingual campaigns.
  static MarketingCreativeAsset renderCampaignGraphic({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
    MarketingCreativeAspectRatio aspectRatio =
        MarketingCreativeAspectRatio.square1x1,
    MarketingCreativeFormat format = MarketingCreativeFormat.png,
    String? customHeadlineOverride,
    String? customCtaOverride,
    bool previewScale = false,
  }) {
    if (campaign.businessId.trim().isEmpty ||
        campaign.businessId.trim() != brand.businessId.trim()) {
      throw StateError(
        'Tenant mismatch between campaign and Brand Kit for image generation.',
      );
    }
    if (campaign.productSnapshot != null &&
        campaign.productSnapshot!.businessId.trim() !=
            campaign.businessId.trim()) {
      throw StateError(
        'Cross-tenant product snapshot rejected by image generation engine.',
      );
    }

    final rtl =
        isRtlLanguage(campaign.language) ||
        containsArabicScript(campaign.headline) ||
        containsArabicScript(brand.businessName);

    final width = previewScale
        ? (aspectRatio.widthPx ~/ 2)
        : aspectRatio.widthPx;
    final height = previewScale
        ? (aspectRatio.heightPx ~/ 2)
        : aspectRatio.heightPx;
    final primary = _parseHexColor(
      brand.primaryHex,
      fallback: img.ColorRgba8(10, 25, 47, 255),
    );
    final accent = _parseHexColor(
      brand.accentHex,
      fallback: img.ColorRgba8(212, 175, 55, 255),
    );
    final white = img.ColorRgba8(255, 255, 255, 255);
    final darkInk = img.ColorRgba8(15, 23, 42, 255);
    final panelBg = img.ColorRgba8(248, 250, 252, 255);

    final canvas = img.Image(width: width, height: height);
    img.fill(canvas, color: primary);

    final margin = (width * 0.055).round();
    img.fillRect(
      canvas,
      x1: 0,
      y1: 0,
      x2: width,
      y2: (height * 0.018).round(),
      color: accent,
    );

    // Visual accent stripe positioned for RTL (right) vs LTR (left) layout
    final stripeWidth = (width * 0.016).round().clamp(4, 24);
    final cardTop = (height * 0.16).round();
    final cardBottom = (height * 0.84).round();
    img.fillRect(
      canvas,
      x1: margin,
      y1: cardTop,
      x2: width - margin,
      y2: cardBottom,
      color: panelBg,
    );
    img.fillRect(
      canvas,
      x1: rtl ? (width - margin - stripeWidth) : margin,
      y1: cardTop,
      x2: rtl ? (width - margin) : (margin + stripeWidth),
      y2: cardBottom,
      color: accent,
    );

    final brandDisplay = normalizeDisplayCopy(
      brand.businessName,
      fallbackLabel: 'TMG MERCHANT',
    );
    final brandBitmap = _bitmapSafeText(
      brandDisplay.toUpperCase(),
      rtlFallback: 'TMG MERCHANT (${campaign.language.toUpperCase()})',
    );
    img.drawString(
      canvas,
      brandBitmap,
      font: img.arial48,
      x: margin,
      y: (height * 0.06).round(),
      color: white,
    );

    final statusBadge = campaign.hasValidApproval
        ? (rtl
              ? 'VERIFIED APPROVED CREATIVE [AR/RTL]'
              : 'VERIFIED APPROVED CREATIVE')
        : (rtl ? 'DRAFT PREVIEW [AR/RTL]' : 'DRAFT PREVIEW - REVIEW REQUIRED');
    img.drawString(
      canvas,
      statusBadge,
      font: img.arial24,
      x: margin,
      y: (height * 0.115).round(),
      color: accent,
    );

    String? priceBadgeText;
    var contentY = cardTop + (height * 0.05).round();
    final snap = campaign.productSnapshot;
    if (snap != null) {
      final priceLabel = snap.sellingPrice != null
          ? ' - ${snap.currency} ${snap.sellingPrice!.toStringAsFixed(0)}'
          : '';
      priceBadgeText = normalizeDisplayCopy(
        '${snap.productName}$priceLabel',
        fallbackLabel: 'VERIFIED OFFER',
      );
      final badgeBitmap = _bitmapSafeText(
        priceBadgeText,
        rtlFallback: snap.sellingPrice != null
            ? '${snap.currency} ${snap.sellingPrice!.toStringAsFixed(0)} SPECIAL OFFER'
            : 'SPECIAL OFFER',
      );
      final badgeHeight = (height * 0.065).round();
      img.fillRect(
        canvas,
        x1: margin + 28,
        y1: contentY,
        x2: width - margin - 28,
        y2: contentY + badgeHeight,
        color: accent,
      );
      img.drawString(
        canvas,
        badgeBitmap,
        font: img.arial24,
        x: margin + 48,
        y: contentY + (badgeHeight * 0.28).round(),
        color: darkInk,
      );
      contentY += badgeHeight + (height * 0.04).round();
    }

    final rawHeadline = (customHeadlineOverride ?? campaign.headline).trim();
    final headlineDisplay = normalizeDisplayCopy(
      rawHeadline.isNotEmpty ? rawHeadline : campaign.title,
      fallbackLabel: campaign.title,
    );
    final headlineBitmap = _bitmapSafeText(
      headlineDisplay,
      rtlFallback:
          '${campaign.objective.toUpperCase()} (${campaign.language.toUpperCase()})',
    );
    final maxCharsHeadline =
        aspectRatio == MarketingCreativeAspectRatio.landscape16x9 ? 44 : 28;
    final headlineLines = _wrapText(headlineBitmap, maxCharsHeadline, 3);
    for (final line in headlineLines) {
      img.drawString(
        canvas,
        line,
        font: img.arial48,
        x: margin + 28,
        y: contentY,
        color: darkInk,
      );
      contentY += 62;
    }

    contentY += 16;

    final captionDisplay = normalizeDisplayCopy(
      campaign.caption,
      fallbackLabel: '',
    );
    final captionBitmap = _bitmapSafeText(
      captionDisplay,
      rtlFallback: 'CONTACT US FOR DETAILS',
    );
    final maxCharsCaption =
        aspectRatio == MarketingCreativeAspectRatio.landscape16x9 ? 64 : 40;
    final captionLines = _wrapText(captionBitmap, maxCharsCaption, 4);
    for (final line in captionLines) {
      img.drawString(
        canvas,
        line,
        font: img.arial24,
        x: margin + 28,
        y: contentY,
        color: darkInk,
      );
      contentY += 36;
    }

    final rawCta = (customCtaOverride ?? campaign.callToAction).trim();
    final ctaDisplay = normalizeDisplayCopy(
      rawCta.isNotEmpty ? rawCta : brand.defaultCta,
      fallbackLabel: 'ORDER NOW',
    );
    final ctaBitmap = _bitmapSafeText(
      ctaDisplay.toUpperCase(),
      rtlFallback: 'ORDER NOW ON WHATSAPP',
    );
    final ctaHeight = (height * 0.075).round();
    final ctaTop = cardBottom - ctaHeight - 28;
    img.fillRect(
      canvas,
      x1: margin + 28,
      y1: ctaTop,
      x2: width - margin - 28,
      y2: ctaTop + ctaHeight,
      color: primary,
    );
    img.drawString(
      canvas,
      ctaBitmap,
      font: img.arial24,
      x: margin + 52,
      y: ctaTop + (ctaHeight * 0.30).round(),
      color: white,
    );

    final footerText = _bitmapSafeText(
      [
        if (brand.contactPhone.trim().isNotEmpty)
          'Tel: ${brand.contactPhone.trim()}',
        if (brand.storefrontUrl.trim().isNotEmpty) brand.storefrontUrl.trim(),
      ].join('  |  '),
      rtlFallback: brand.contactPhone.trim(),
    );
    if (footerText.isNotEmpty) {
      img.drawString(
        canvas,
        footerText,
        font: img.arial24,
        x: margin,
        y: (height * 0.89).round(),
        color: white,
      );
    }

    final Uint8List encoded = format == MarketingCreativeFormat.png
        ? Uint8List.fromList(img.encodePng(canvas))
        : Uint8List.fromList(img.encodeJpg(canvas, quality: 92));

    final digest = sha256.convert(encoded).toString();
    final now = DateTime.now().toUtc();
    return MarketingCreativeAsset(
      assetId: 'asset_${campaign.campaignId}_${now.microsecondsSinceEpoch}',
      businessId: campaign.businessId.trim(),
      campaignId: campaign.campaignId.trim(),
      campaignRevision: campaign.revision,
      aspectRatio: aspectRatio,
      format: format,
      widthPx: width,
      heightPx: height,
      sha256Hash: digest,
      headline: headlineDisplay,
      subheadline: captionDisplay,
      priceBadgeText: priceBadgeText,
      ctaText: ctaDisplay,
      isApprovedCampaign: campaign.hasValidApproval,
      bytes: encoded,
      createdAtUtc: now,
    );
  }
}
