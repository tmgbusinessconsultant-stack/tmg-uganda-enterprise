import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_models.dart';

class MarketingImageGenerationService {
  const MarketingImageGenerationService._();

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

  static String _asciiSafe(String input) {
    final buffer = StringBuffer();
    for (final code in input.runes) {
      if (code >= 32 && code <= 126) {
        buffer.writeCharCode(code);
      } else {
        buffer.write(' ');
      }
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Generates a real branded promotional graphic (PNG or JPEG) from a campaign & Brand Kit.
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

    // Top accent bar & outer frame
    final margin = (width * 0.055).round();
    img.fillRect(
      canvas,
      x1: 0,
      y1: 0,
      x2: width,
      y2: (height * 0.018).round(),
      color: accent,
    );

    // Central bright content card for crisp contrast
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
      x1: margin,
      y1: cardTop,
      x2: width - margin,
      y2: cardTop + (height * 0.012).round(),
      color: accent,
    );

    // Brand header text on primary top band
    final brandTitle = _asciiSafe(brand.businessName.toUpperCase());
    img.drawString(
      canvas,
      brandTitle.isEmpty ? 'TMG MERCHANT' : brandTitle,
      font: img.arial48,
      x: margin,
      y: (height * 0.06).round(),
      color: white,
    );

    final statusBadge = campaign.hasValidApproval
        ? 'VERIFIED APPROVED CREATIVE'
        : 'DRAFT PREVIEW - REVIEW REQUIRED';
    img.drawString(
      canvas,
      statusBadge,
      font: img.arial24,
      x: margin,
      y: (height * 0.115).round(),
      color: accent,
    );

    // Product price & verified catalog badge if present
    String? priceBadgeText;
    var contentY = cardTop + (height * 0.05).round();
    final snap = campaign.productSnapshot;
    if (snap != null) {
      final priceLabel = snap.sellingPrice != null
          ? ' - ${snap.currency} ${snap.sellingPrice!.toStringAsFixed(0)}'
          : '';
      priceBadgeText = _asciiSafe('${snap.productName}$priceLabel');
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
        priceBadgeText,
        font: img.arial24,
        x: margin + 48,
        y: contentY + (badgeHeight * 0.28).round(),
        color: darkInk,
      );
      contentY += badgeHeight + (height * 0.04).round();
    }

    // Headline lines
    final rawHeadline = (customHeadlineOverride ?? campaign.headline).trim();
    final headlineSafe = _asciiSafe(
      rawHeadline.isNotEmpty ? rawHeadline : campaign.title,
    );
    final maxCharsHeadline =
        aspectRatio == MarketingCreativeAspectRatio.landscape16x9 ? 44 : 28;
    final headlineLines = _wrapText(headlineSafe, maxCharsHeadline, 3);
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

    // Supporting caption lines
    final captionSafe = _asciiSafe(campaign.caption);
    final maxCharsCaption =
        aspectRatio == MarketingCreativeAspectRatio.landscape16x9 ? 64 : 40;
    final captionLines = _wrapText(captionSafe, maxCharsCaption, 4);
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

    // CTA pill at bottom of card
    final rawCta = (customCtaOverride ?? campaign.callToAction).trim();
    final ctaSafe = _asciiSafe(rawCta.isNotEmpty ? rawCta : brand.defaultCta);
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
      ctaSafe.isEmpty ? 'ORDER NOW' : ctaSafe.toUpperCase(),
      font: img.arial24,
      x: margin + 52,
      y: ctaTop + (ctaHeight * 0.30).round(),
      color: white,
    );

    // Footer contact & storefront line
    final footerText = _asciiSafe(
      [
        if (brand.contactPhone.trim().isNotEmpty)
          'Tel: ${brand.contactPhone.trim()}',
        if (brand.storefrontUrl.trim().isNotEmpty) brand.storefrontUrl.trim(),
      ].join('  |  '),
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
      headline: headlineSafe,
      subheadline: captionSafe,
      priceBadgeText: priceBadgeText,
      ctaText: ctaSafe,
      isApprovedCampaign: campaign.hasValidApproval,
      bytes: encoded,
      createdAtUtc: now,
    );
  }
}
