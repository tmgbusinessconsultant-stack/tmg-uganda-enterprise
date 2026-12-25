import 'dart:typed_data';

enum MarketingCreativeAspectRatio {
  square1x1('1:1 Square (Feed)', 1080, 1080),
  vertical9x16('9:16 Vertical (Reels/Story)', 1080, 1920),
  landscape16x9('16:9 Landscape (Banner)', 1920, 1080);

  final String label;
  final int widthPx;
  final int heightPx;
  const MarketingCreativeAspectRatio(this.label, this.widthPx, this.heightPx);
}

enum MarketingCreativeFormat {
  png('png', 'image/png'),
  jpeg('jpg', 'image/jpeg');

  final String extension;
  final String mimeType;
  const MarketingCreativeFormat(this.extension, this.mimeType);
}

class MarketingCreativeAsset {
  final String assetId;
  final String businessId;
  final String campaignId;
  final int campaignRevision;
  final MarketingCreativeAspectRatio aspectRatio;
  final MarketingCreativeFormat format;
  final int widthPx;
  final int heightPx;
  final String sha256Hash;
  final String headline;
  final String subheadline;
  final String? priceBadgeText;
  final String ctaText;
  final bool isApprovedCampaign;
  final Uint8List bytes;
  final DateTime createdAtUtc;

  const MarketingCreativeAsset({
    required this.assetId,
    required this.businessId,
    required this.campaignId,
    required this.campaignRevision,
    required this.aspectRatio,
    required this.format,
    required this.widthPx,
    required this.heightPx,
    required this.sha256Hash,
    required this.headline,
    required this.subheadline,
    this.priceBadgeText,
    required this.ctaText,
    required this.isApprovedCampaign,
    required this.bytes,
    required this.createdAtUtc,
  });

  String get suggestedFileName =>
      '${campaignId}_rev${campaignRevision}_${aspectRatio.name}.${format.extension}';
}
