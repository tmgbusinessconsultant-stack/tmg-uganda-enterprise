import '../models/marketing_models.dart';

class CampaignValidationService {
  static const List<String> _unsupportedSuperlatives = <String>[
    '100% guaranteed cure',
    'miracle cure',
    'zero risk forever',
    'free forever',
    'government endorsed',
    'guaranteed 10x returns',
  ];

  static final RegExp _currencyAfterNumber = RegExp(
    r'\b(\d+(?:,\d{3})*(?:\.\d+)?)\s*(qar|qr|ugx|ush|usd|kes|ksh|tzs|rwf|aed|sar|eur|gbp|inr)\b',
    caseSensitive: false,
  );

  static final RegExp _currencyBeforeNumber = RegExp(
    r'(?:\b(qar|qr|ugx|ush|usd|kes|ksh|tzs|rwf|aed|sar|eur|gbp|inr)|(\$))\s*(\d+(?:,\d{3})*(?:\.\d+)?)\b',
    caseSensitive: false,
  );

  static String _normalizeCurrencyCode(String raw) {
    final clean = raw.trim().toUpperCase();
    if (clean == 'QR') return 'QAR';
    if (clean == 'USH') return 'UGX';
    if (clean == 'KSH') return 'KES';
    if (clean == r'$') return 'USD';
    return clean;
  }

  static int _toMinorUnits(double amount) => (amount * 100).round();

  static List<({int minorUnits, String displayAmount, String currency})>
  _extractPriceClaims(String text) {
    final claims =
        <({int minorUnits, String displayAmount, String currency})>[];
    for (final m in _currencyAfterNumber.allMatches(text)) {
      final rawNum = (m.group(1) ?? '').replaceAll(',', '');
      final parsed = double.tryParse(rawNum);
      final curr = _normalizeCurrencyCode(m.group(2) ?? '');
      if (parsed != null && curr.isNotEmpty) {
        claims.add((
          minorUnits: _toMinorUnits(parsed),
          displayAmount: rawNum,
          currency: curr,
        ));
      }
    }
    for (final m in _currencyBeforeNumber.allMatches(text)) {
      final rawCurr = (m.group(1) ?? m.group(2) ?? '');
      final curr = _normalizeCurrencyCode(rawCurr);
      final rawNum = (m.group(3) ?? '').replaceAll(',', '');
      final parsed = double.tryParse(rawNum);
      if (parsed != null && curr.isNotEmpty) {
        claims.add((
          minorUnits: _toMinorUnits(parsed),
          displayAmount: rawNum,
          currency: curr,
        ));
      }
    }
    return claims;
  }

  static CampaignQualityReport evaluate({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
    DateTime? referenceUtc,
    bool strictApprovalGate = false,
  }) {
    final nowUtc = (referenceUtc ?? DateTime.now()).toUtc();
    final structuralAndFactualBlocking = <String>[];
    final editorialWarnings = <String>[];

    // =========================================================================
    // LAYER 1: STRUCTURAL & EXACT STORYBOARD TIMELINE VALIDATION
    // =========================================================================
    if (campaign.businessId.trim().isEmpty ||
        campaign.businessId.trim() != brand.businessId.trim()) {
      structuralAndFactualBlocking.add(
        'Tenant mismatch between campaign and brand profile.',
      );
    }
    if (campaign.headline.trim().isEmpty) {
      structuralAndFactualBlocking.add('Campaign headline is required.');
    }
    if (campaign.caption.trim().isEmpty &&
        campaign.whatsappMessage.trim().isEmpty) {
      structuralAndFactualBlocking.add(
        'At least one promotional copy block (caption or WhatsApp message) is required.',
      );
    }
    if (campaign.callToAction.trim().isEmpty) {
      structuralAndFactualBlocking.add('Call-to-action (CTA) is required.');
    }

    if (campaign.scenes.isEmpty) {
      structuralAndFactualBlocking.add(
        'At least one storyboard scene is required.',
      );
    } else {
      int prevEnd = 0;
      for (int i = 0; i < campaign.scenes.length; i++) {
        final s = campaign.scenes[i];
        if (s.startSeconds < prevEnd) {
          structuralAndFactualBlocking.add(
            'Scene ${i + 1} overlaps previous scene (${s.startSeconds}s < ${prevEnd}s).',
          );
        } else if (s.startSeconds > prevEnd) {
          structuralAndFactualBlocking.add(
            'Timeline gap detected before Scene ${i + 1} (${prevEnd}s to ${s.startSeconds}s).',
          );
        }
        if (s.endSeconds <= s.startSeconds) {
          structuralAndFactualBlocking.add(
            'Scene ${i + 1} has invalid timing (${s.startSeconds}s-${s.endSeconds}s).',
          );
        }
        if (s.visualDirection.trim().isEmpty || s.voiceover.trim().isEmpty) {
          structuralAndFactualBlocking.add(
            'Scene ${i + 1} requires both visual direction and voiceover narration.',
          );
        }
        prevEnd = s.endSeconds;
      }
      if (prevEnd != campaign.durationSeconds) {
        structuralAndFactualBlocking.add(
          'Storyboard must end at exactly ${campaign.durationSeconds} seconds (found ${prevEnd}s).',
        );
      }
    }

    final combinedRaw = [
      campaign.title,
      campaign.headline,
      campaign.caption,
      campaign.whatsappMessage,
      campaign.callToAction,
      ...campaign.scenes.map((s) => '${s.voiceover} ${s.onScreenText}'),
    ].join('\n');
    final combinedLower = combinedRaw.toLowerCase();

    // =========================================================================
    // LAYER 2: FACTUAL, CURRENCY & PRODUCT FRESHNESS GROUNDING VALIDATION
    // =========================================================================
    final snap = campaign.productSnapshot;
    if (snap != null) {
      if (snap.businessId.trim() != campaign.businessId.trim()) {
        structuralAndFactualBlocking.add(
          'Cross-tenant product snapshot detected.',
        );
      }
      if (snap.isExpiredOffer) {
        structuralAndFactualBlocking.add(
          'Cannot promote an expired inventory batch or expired offer.',
        );
      }
      final claims = _extractPriceClaims(combinedRaw);
      if (snap.sellingPrice != null && snap.sellingPrice! > 0) {
        final expectedMinor = _toMinorUnits(snap.sellingPrice!);
        final expectedPriceStr =
            snap.sellingPrice! == snap.sellingPrice!.roundToDouble()
            ? snap.sellingPrice!.toInt().toString()
            : snap.sellingPrice!.toStringAsFixed(2);
        final expectedCurrency = _normalizeCurrencyCode(snap.currency);

        final hasMatchingClaim = claims.any(
          (c) =>
              c.currency == expectedCurrency && c.minorUnits == expectedMinor,
        );
        if (!hasMatchingClaim && !combinedLower.contains(expectedPriceStr)) {
          structuralAndFactualBlocking.add(
            'Verified product price ($expectedPriceStr $expectedCurrency) is missing or altered in campaign copy.',
          );
        }
        if (!hasMatchingClaim &&
            !combinedLower.contains(expectedCurrency.toLowerCase())) {
          structuralAndFactualBlocking.add(
            'Verified product currency ($expectedCurrency) must match the catalog currency.',
          );
        }

        for (final claim in claims) {
          if (claim.currency != expectedCurrency ||
              claim.minorUnits != expectedMinor) {
            structuralAndFactualBlocking.add(
              'Conflicting price claim (${claim.displayAmount} ${claim.currency}) does not match verified catalog price ($expectedPriceStr $expectedCurrency).',
            );
          }
        }
      } else if (claims.isNotEmpty) {
        structuralAndFactualBlocking.add(
          'Fabricated price detected for a product without a confirmed selling price.',
        );
      }

      if (snap.availability == 'OUT_OF_STOCK') {
        editorialWarnings.add(
          'Selected product is currently OUT_OF_STOCK; verify restock before publishing.',
        );
      }
      if (snap.dataSource == 'offline_cache') {
        if (strictApprovalGate) {
          structuralAndFactualBlocking.add(
            'Offline-cached product snapshot must be refreshed online before approval.',
          );
        } else {
          editorialWarnings.add(
            'Product snapshot was captured from offline cache; revalidate online before publishing.',
          );
        }
      }
      if (nowUtc.difference(snap.capturedAtUtc).inHours >= 24) {
        if (strictApprovalGate) {
          structuralAndFactualBlocking.add(
            'Product snapshot is older than 24 hours; refresh catalog price before approval.',
          );
        } else {
          editorialWarnings.add(
            'Product snapshot is older than 24 hours; refresh catalog price before approval.',
          );
        }
      }
    }

    for (final phrase in _unsupportedSuperlatives) {
      if (combinedLower.contains(phrase)) {
        structuralAndFactualBlocking.add(
          'Unsupported promotional claim detected: "$phrase".',
        );
      }
    }

    // =========================================================================
    // LAYER 3: EDITORIAL & BRAND CONSISTENCY REVIEW (cannot override Layer 1/2)
    // =========================================================================
    if (brand.businessName.trim().isNotEmpty &&
        !combinedLower.contains(brand.businessName.trim().toLowerCase())) {
      editorialWarnings.add(
        'Brand name "${brand.businessName}" is not explicitly mentioned in the ad copy.',
      );
    }

    final cleanPhone = brand.contactPhone.trim();
    final cleanUrl = brand.storefrontUrl.trim();
    if (cleanPhone.isNotEmpty &&
        cleanUrl.isNotEmpty &&
        !combinedRaw.contains(cleanPhone) &&
        !combinedLower.contains(cleanUrl.toLowerCase())) {
      editorialWarnings.add(
        'Neither verified contact phone ($cleanPhone) nor storefront URL is included in CTA.',
      );
    }

    final int score =
        (100 -
                (structuralAndFactualBlocking.length * 25) -
                (editorialWarnings.length * 8))
            .clamp(0, 100);
    return CampaignQualityReport(
      passedDeterministicChecks: structuralAndFactualBlocking.isEmpty,
      blockingErrors: List.unmodifiable(structuralAndFactualBlocking),
      editorialWarnings: List.unmodifiable(editorialWarnings),
      qualityScore: score,
    );
  }
}
