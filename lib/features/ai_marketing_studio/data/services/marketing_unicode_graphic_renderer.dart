import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_models.dart';

class MarketingUnicodeGraphicRenderer {
  const MarketingUnicodeGraphicRenderer._();

  static final RegExp _arabicScriptRegex = RegExp(r'[\u0600-\u06FF]');

  static bool containsArabicScript(String text) =>
      _arabicScriptRegex.hasMatch(text);

  static Color _parseHexColor(String hex, Color fallback) {
    final clean = hex.trim().replaceFirst('#', '');
    if (clean.length != 6) return fallback;
    final parsed = int.tryParse(clean, radix: 16);
    if (parsed == null) return fallback;
    return Color(0xFF000000 | parsed);
  }

  /// Renders a high-resolution PNG/JPEG MarketingCreativeAsset using Flutter's native
  /// HarfBuzz + Skia text shaping engine so Arabic contextual ligatures, bidirectional
  /// (Arabic + English) text, and Unicode scripts render cleanly into pixel data.
  static Future<MarketingCreativeAsset> renderUnicodeGraphic({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
    MarketingCreativeAspectRatio aspectRatio =
        MarketingCreativeAspectRatio.square1x1,
    MarketingCreativeFormat format = MarketingCreativeFormat.png,
    String? customHeadlineOverride,
    bool previewScale = false,
  }) async {
    final cleanBiz = campaign.businessId.trim();
    if (cleanBiz.isEmpty || cleanBiz != brand.businessId.trim()) {
      throw StateError(
        'Cross-tenant mismatch rejected before Unicode graphic rendering.',
      );
    }

    final scale = previewScale ? 0.5 : 1.0;
    final width = (aspectRatio.widthPx * scale).round();
    final height = (aspectRatio.heightPx * scale).round();
    final isRtl =
        campaign.language.trim().toLowerCase() == 'ar' ||
        containsArabicScript(campaign.headline) ||
        containsArabicScript(brand.businessName);
    final textDirection = isRtl ? ui.TextDirection.rtl : ui.TextDirection.ltr;

    final primary = _parseHexColor(brand.primaryHex, const Color(0xFF0A192F));
    final accent = _parseHexColor(brand.accentHex, const Color(0xFFD4AF37));

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );

    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..color = primary,
    );

    final stripeW = (width * 0.032).clamp(12.0, 40.0);
    final stripeX = isRtl ? (width - stripeW) : 0.0;
    canvas.drawRect(
      ui.Rect.fromLTWH(stripeX, 0, stripeW, height.toDouble()),
      ui.Paint()..color = accent,
    );

    final pad = (width * 0.065).roundToDouble();
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(pad, pad, width - (pad * 2), height - (pad * 2)),
        const ui.Radius.circular(24),
      ),
      ui.Paint()
        ..color = accent.withValues(alpha: 0.45)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    final contentLeft = pad + 28;
    final contentWidth = width - ((pad + 28) * 2);

    void paintBlock({
      required String text,
      required double top,
      required double fontSize,
      required FontWeight weight,
      required Color color,
      int maxLines = 3,
    }) {
      if (text.trim().isEmpty) return;
      final tp = TextPainter(
        text: TextSpan(
          text: text.trim(),
          style: TextStyle(
            color: color,
            fontSize: fontSize,
            fontWeight: weight,
            height: 1.32,
          ),
        ),
        textDirection: textDirection,
        textAlign: isRtl ? TextAlign.right : TextAlign.left,
        maxLines: maxLines,
        ellipsis: '...',
      )..layout(maxWidth: contentWidth);
      tp.paint(canvas, ui.Offset(contentLeft, top));
    }

    paintBlock(
      text: brand.businessName,
      top: pad + 32,
      fontSize: (width * 0.036).clamp(16.0, 42.0),
      weight: FontWeight.w800,
      color: accent,
      maxLines: 1,
    );

    final headlineText =
        (customHeadlineOverride != null &&
            customHeadlineOverride.trim().isNotEmpty)
        ? customHeadlineOverride.trim()
        : campaign.headline;
    paintBlock(
      text: headlineText,
      top: height * 0.24,
      fontSize: (width * 0.054).clamp(22.0, 62.0),
      weight: FontWeight.w900,
      color: const Color(0xFFFFFFFF),
      maxLines: 3,
    );

    paintBlock(
      text: campaign.caption,
      top: height * 0.48,
      fontSize: (width * 0.032).clamp(14.0, 36.0),
      weight: FontWeight.w500,
      color: const Color(0xFFE2E8F0),
      maxLines: 4,
    );

    final ctaText = '${campaign.callToAction}  •  ${brand.contactPhone}';
    final ctaY = height * 0.76;
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(contentLeft, ctaY, contentWidth, height * 0.095),
        const ui.Radius.circular(14),
      ),
      ui.Paint()..color = accent,
    );
    paintBlock(
      text: ctaText,
      top: ctaY + (height * 0.025),
      fontSize: (width * 0.030).clamp(13.0, 34.0),
      weight: FontWeight.w800,
      color: const Color(0xFF0F172A),
      maxLines: 1,
    );

    final picture = recorder.endRecording();
    final uiImage = await picture.toImage(width, height);
    final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
    uiImage.dispose();
    picture.dispose();

    final pngBytes = byteData!.buffer.asUint8List();
    final Uint8List finalBytes;
    if (format == MarketingCreativeFormat.jpeg) {
      final decoded = img.decodePng(pngBytes)!;
      finalBytes = Uint8List.fromList(img.encodeJpg(decoded, quality: 90));
    } else {
      finalBytes = pngBytes;
    }

    final now = DateTime.now().toUtc();
    final digest = sha256.convert(finalBytes).toString();
    return MarketingCreativeAsset(
      assetId: 'crt_uni_${now.microsecondsSinceEpoch}',
      businessId: cleanBiz,
      campaignId: campaign.campaignId.trim(),
      campaignRevision: campaign.revision,
      aspectRatio: aspectRatio,
      format: format,
      widthPx: width,
      heightPx: height,
      sha256Hash: digest,
      headline: headlineText,
      subheadline: campaign.caption,
      ctaText: ctaText,
      isApprovedCampaign: campaign.hasValidApproval,
      bytes: finalBytes,
      createdAtUtc: now,
    );
  }
}
