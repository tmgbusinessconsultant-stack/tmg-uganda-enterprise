import '../models/marketing_models.dart';

class CampaignValidationService {
  static const List<String> _unsupportedSuperlatives = <String>[
    '100% guaranteed cure',
    'miracle cure',
    'zero risk forever',
    'free forever',
    'government endorsed',
  ];

  static CampaignQualityReport evaluate({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
  }) {
    final blocking = <String>[];
    final warnings = <String>[];

    if (campaign.businessId.trim().isEmpty || campaign.businessId.trim() != brand.businessId.trim()) {
      blocking.add('Tenant mismatch between campaign and brand profile.');
    }
    if (campaign.headline.trim().isEmpty) {
      blocking.add('Campaign headline is required.');
    }
    if (campaign.caption.trim().isEmpty && campaign.whatsappMessage.trim().isEmpty) {
      blocking.add('At least one promotional copy block (caption or WhatsApp message) is required.');
    }
    if (campaign.callToAction.trim().isEmpty) {
      blocking.add('Call-to-action (CTA) is required.');
    }

    final combinedLower = [
      campaign.title,
      campaign.headline,
      campaign.caption,
      campaign.whatsappMessage,
      campaign.callToAction,
      ...campaign.scenes.map((s) => '${s.voiceover} ${s.onScreenText}'),
    ].join('\n').toLowerCase();

    // Product factual grounding checks
    final snap = campaign.productSnapshot;
    if (snap != null) {
      if (snap.businessId.trim() != campaign.businessId.trim()) {
        blocking.add('Cross-tenant product snapshot detected.');
      }
      if (snap.isExpiredOffer) {
        blocking.add('Cannot promote an expired inventory batch or expired offer.');
      }
      if (snap.sellingPrice != null && snap.sellingPrice! > 0) {
        final expectedPriceStr = snap.sellingPrice! == snap.sellingPrice!.roundToDouble()
            ? snap.sellingPrice!.toInt().toString()
            : snap.sellingPrice!.toStringAsFixed(2);
        final expectedCurrency = snap.currency.trim().toLowerCase();
        if (!combinedLower.contains(expectedPriceStr)) {
          blocking.add('Verified product price ($expectedPriceStr ${snap.currency}) is missing or altered in campaign copy.');
        }
        if (!combinedLower.contains(expectedCurrency)) {
          blocking.add('Verified product currency (${snap.currency}) must match the catalog currency.');
        }
      } else {
        // When price is unavailable/unlisted, block fabricated currency+number price tags
        final fabricatedPricePattern = RegExp(r'\b(qar|ugx|usd|kes|aed|eur|gbp)\s*\d+([.,]\d+)?\b', caseSensitive: false);
        if (fabricatedPricePattern.hasMatch(combinedLower)) {
          blocking.add('Fabricated price detected for a product without a confirmed selling price.');
        }
      }
      if (snap.availability == 'OUT_OF_STOCK') {
        warnings.add('Selected product is currently OUT_OF_STOCK; verify restock before publishing.');
      }
      if (snap.dataSource == 'offline_cache') {
        warnings.add('Product snapshot was captured from offline cache; revalidate online before publishing.');
      }
    }

    // Scene timeline integrity checks
    if (campaign.scenes.isEmpty) {
      blocking.add('At least one storyboard scene is required.');
    } else {
      int prevEnd = 0;
      for (int i = 0; i < campaign.scenes.length; i++) {
        final s = campaign.scenes[i];
        if (s.startSeconds < prevEnd || s.endSeconds <= s.startSeconds) {
          blocking.add('Scene ${i + 1} has invalid timing (${s.startSeconds}s-${s.endSeconds}s).');
        }
        if (s.visualDirection.trim().isEmpty || s.voiceover.trim().isEmpty) {
          blocking.add('Scene ${i + 1} requires both visual direction and voiceover narration.');
        }
        prevEnd = s.endSeconds;
      }
      if (prevEnd > campaign.durationSeconds + 2) {
        warnings.add('Total scene runtime (${prevEnd}s) exceeds target duration (${campaign.durationSeconds}s).');
      }
    }

    // Policy & unsupported claims check
    for (final phrase in _unsupportedSuperlatives) {
      if (combinedLower.contains(phrase)) {
        blocking.add('Unsupported promotional claim detected: "$phrase".');
      }
    }

    if (brand.businessName.trim().isNotEmpty &&
        !combinedLower.contains(brand.businessName.trim().toLowerCase())) {
      warnings.add('Brand name "${brand.businessName}" is not explicitly mentioned in the ad copy.');
    }

    final int score = (100 - (blocking.length * 25) - (warnings.length * 8)).clamp(0, 100);
    return CampaignQualityReport(
      passedDeterministicChecks: blocking.isEmpty,
      blockingErrors: List.unmodifiable(blocking),
      editorialWarnings: List.unmodifiable(warnings),
      qualityScore: score,
    );
  }
}
