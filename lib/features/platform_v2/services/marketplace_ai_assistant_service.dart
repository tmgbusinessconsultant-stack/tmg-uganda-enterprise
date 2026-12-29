import 'dart:convert';

import '../../../services/analytics/tmg_ai_gateway_client.dart';
import '../models/marketplace_quotation.dart';
import '../presentation/p3_marketplace_growth_tab.dart';
import 'marketplace_discovery_service.dart';

enum MarketplaceAiProvenance { groundedLiveAi, groundedDeterministicOffline }

class MarketplaceAiMatchExplanation {
  final PublicMarketplaceListing listing;
  final List<String> matchReasons;

  const MarketplaceAiMatchExplanation({
    required this.listing,
    required this.matchReasons,
  });
}

class MarketplaceAiDiscoveryResult {
  final MarketplaceAiProvenance provenance;
  final String summary;
  final List<MarketplaceAiMatchExplanation> matches;

  const MarketplaceAiDiscoveryResult({
    required this.provenance,
    required this.summary,
    required this.matches,
  });
}

class MarketplaceRfqDraft {
  final MarketplaceAiProvenance provenance;
  final String buyerPrompt;
  final String targetHub;
  final List<MarketplaceRfqItem> suggestedLines;
  final String draftNote;
  final bool requiresBuyerApproval;

  const MarketplaceRfqDraft({
    required this.provenance,
    required this.buyerPrompt,
    required this.targetHub,
    required this.suggestedLines,
    required this.draftNote,
    this.requiresBuyerApproval = true,
  });
}

class MarketplaceQuotationComparisonResult {
  final MarketplaceAiProvenance provenance;
  final MarketplaceQuotation? lowestTotalQuotation;
  final bool hasMixedCurrencies;
  final List<String> deterministicFindings;
  final String advisorySummary;

  const MarketplaceQuotationComparisonResult({
    required this.provenance,
    required this.lowestTotalQuotation,
    required this.hasMixedCurrencies,
    required this.deterministicFindings,
    required this.advisorySummary,
  });
}

class MarketplaceSellerContentDraft {
  final MarketplaceAiProvenance provenance;
  final String suggestedTitle;
  final String suggestedDescription;
  final List<String> suggestedKeywords;
  final List<String> missingSpecifications;
  final bool requiresGovernanceApproval;

  const MarketplaceSellerContentDraft({
    required this.provenance,
    required this.suggestedTitle,
    required this.suggestedDescription,
    required this.suggestedKeywords,
    required this.missingSpecifications,
    this.requiresGovernanceApproval = true,
  });
}

/// Grounded Marketplace Intelligence Assistant (Phase 12).
/// Orchestrates existing TMG AI Gateway & MarketplaceDiscoveryService without
/// bypassing governance, fabricating suppliers/prices, or mutating commercial state.
class MarketplaceAiAssistantService {
  static String sanitizeUntrustedText(String raw, {int maxLength = 280}) {
    final withoutControl = raw.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ');
    final neutralized = withoutControl
        .replaceAll(
          RegExp(
            r'(ignore\s+previous\s+instructions|system\s*:|assistant\s*:)',
            caseSensitive: false,
          ),
          '[filtered]',
        )
        .trim();
    if (neutralized.length <= maxLength) return neutralized;
    return neutralized.substring(0, maxLength);
  }

  /// Phase 12.3 & 12.4: Natural-language discovery grounded strictly in verified,
  /// moderation-approved listings.
  static Future<MarketplaceAiDiscoveryResult> searchAndMatchSuppliers({
    required String businessId,
    required String naturalLanguageQuery,
    required List<PublicMarketplaceListing> eligibleListings,
    String? workspaceRole,
    bool forceOffline = false,
  }) async {
    final cleanQuery = naturalLanguageQuery.trim();
    final verifiedPool = eligibleListings
        .where((l) => l.isVerifiedSeller && l.isApprovedForPublic)
        .toList();

    if (cleanQuery.isEmpty || verifiedPool.isEmpty) {
      return const MarketplaceAiDiscoveryResult(
        provenance: MarketplaceAiProvenance.groundedDeterministicOffline,
        summary: 'No eligible verified marketplace listings matched the query.',
        matches: [],
      );
    }

    String extractedHub = 'ALL';
    String extractedCountry = 'ALL';
    List<String> keywords = cleanQuery
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.length >= 3 && !_stopWords.contains(w))
        .toList();
    var provenance = MarketplaceAiProvenance.groundedDeterministicOffline;

    if (!forceOffline && businessId.trim().isNotEmpty) {
      final rawReply = await TmgAiGatewayClient.generateText(
        businessId: businessId,
        model: 'gemini-2.5-flash',
        workspaceRole: workspaceRole,
        systemInstruction:
            'Extract structured marketplace search filters as JSON ONLY with keys: '
            'keywords (string array), countryCode (2-letter ISO or "ALL"), city (string or "ALL"). '
            'Never invent suppliers or prices.',
        prompt:
            'Buyer search request: ${sanitizeUntrustedText(cleanQuery, maxLength: 300)}',
        timeout: const Duration(seconds: 20),
      );

      if (rawReply != null && rawReply.isNotEmpty) {
        try {
          final jsonStart = rawReply.indexOf('{');
          final jsonEnd = rawReply.lastIndexOf('}');
          if (jsonStart >= 0 && jsonEnd > jsonStart) {
            final parsed = jsonDecode(
              rawReply.substring(jsonStart, jsonEnd + 1),
            ) as Map<String, dynamic>;
            if (parsed['keywords'] is List) {
              final aiKw = (parsed['keywords'] as List)
                  .map((e) => e.toString().trim().toLowerCase())
                  .where((e) => e.length >= 2)
                  .toList();
              if (aiKw.isNotEmpty) keywords = aiKw;
            }
            final cc = (parsed['countryCode'] ?? 'ALL')
                .toString()
                .trim()
                .toUpperCase();
            if (cc.length == 2 || cc == 'ALL') extractedCountry = cc;
            final city = (parsed['city'] ?? 'ALL').toString().trim();
            if (city.isNotEmpty) extractedHub = city;
            provenance = MarketplaceAiProvenance.groundedLiveAi;
          }
        } catch (_) {}
      }
    }

    // Heuristic hub detection if offline or AI returned ALL
    if (extractedHub == 'ALL') {
      for (final hub in const [
        'Kampala',
        'Entebbe',
        'Jinja',
        'Doha',
        'Nairobi',
        'Dubai',
        'London',
      ]) {
        if (cleanQuery.toLowerCase().contains(hub.toLowerCase())) {
          extractedHub = hub;
          break;
        }
      }
    }

    final scored = <MapEntry<MarketplaceAiMatchExplanation, int>>[];
    for (final item in verifiedPool) {
      final geoOk = MarketplaceDiscoveryService.matchesLocationFilters(
        selectedCountry: extractedCountry,
        selectedHub: extractedHub,
        nearbyOnly: false,
        itemCountryCode: item.countryCode,
        itemCity: item.city,
        itemRegion: item.region,
        itemLocationText: item.locationText,
        itemServiceCoverage: item.serviceCoverage,
      );
      if (!geoOk) continue;

      final hay =
          '${item.productName} ${item.category} ${item.sectorLabel} ${item.description} ${item.businessName}'
              .toLowerCase();
      int hits = 0;
      for (final kw in keywords) {
        if (hay.contains(kw)) hits++;
      }
      if (keywords.isNotEmpty && hits == 0) continue;

      final reasons = <String>[
        'Verified TMG Seller (${item.businessName})',
        'Location: ${item.locationText.trim().isNotEmpty ? item.locationText : "Not provided"}',
        'Availability: ${item.isAvailable ? "In Stock" : "Out of Stock"}',
        if (hits > 0) 'Matched $hits/${keywords.length} search term(s)',
      ];

      final score = (hits * 10) + (item.isAvailable ? 5 : 0);
      scored.add(
        MapEntry(
          MarketplaceAiMatchExplanation(listing: item, matchReasons: reasons),
          score,
        ),
      );
    }

    scored.sort((a, b) => b.value.compareTo(a.value));
    final topMatches = scored.take(8).map((e) => e.key).toList();

    final label = provenance == MarketplaceAiProvenance.groundedLiveAi
        ? 'Grounded Live AI Search'
        : 'Grounded Marketplace Search (Offline Mode)';

    return MarketplaceAiDiscoveryResult(
      provenance: provenance,
      summary: topMatches.isEmpty
          ? '$label: No verified listings matched "$cleanQuery".'
          : '$label: Found ${topMatches.length} verified listing(s) matching your criteria.',
      matches: topMatches,
    );
  }

  /// Phase 12.5: Prepares an RFQ draft from matched listings for buyer review.
  /// Never auto-submits or binds commercial agreements.
  static MarketplaceRfqDraft draftRfqForReview({
    required String buyerPrompt,
    required List<PublicMarketplaceListing> selectedListings,
    int defaultQuantity = 1,
    String targetHub = '',
  }) {
    final qty = defaultQuantity < 1 ? 1 : defaultQuantity;
    final lines = selectedListings
        .where((l) => l.isVerifiedSeller && l.isApprovedForPublic)
        .map((l) => MarketplaceRfqItem(listing: l, quantity: qty))
        .toList();

    final hubText = targetHub.trim().isNotEmpty
        ? targetHub.trim()
        : 'Not specified';
    final note = StringBuffer()
      ..writeln('RFQ Draft (Requires Buyer Review Before Submission)')
      ..writeln('Requested Delivery Location: $hubText')
      ..writeln(
        'Buyer Specification: ${sanitizeUntrustedText(buyerPrompt, maxLength: 240)}',
      )
      ..writeln(
        'Please confirm: (1) Current stock availability, (2) Delivery timeline, (3) Applicable tax & payment terms.',
      );

    return MarketplaceRfqDraft(
      provenance: MarketplaceAiProvenance.groundedDeterministicOffline,
      buyerPrompt: buyerPrompt.trim(),
      targetHub: hubText,
      suggestedLines: lines,
      draftNote: note.toString().trim(),
      requiresBuyerApproval: true,
    );
  }

  /// Phase 12.6: Deterministic comparison of structured seller quotations.
  static MarketplaceQuotationComparisonResult compareQuotations({
    required List<MarketplaceQuotation> quotations,
  }) {
    if (quotations.isEmpty) {
      return const MarketplaceQuotationComparisonResult(
        provenance: MarketplaceAiProvenance.groundedDeterministicOffline,
        lowestTotalQuotation: null,
        hasMixedCurrencies: false,
        deterministicFindings: ['No quotations provided for comparison.'],
        advisorySummary:
            'Request at least one structured quotation from a verified seller.',
      );
    }
    final currencies = quotations
        .map((q) => q.currencyCode.trim().toUpperCase())
        .toSet();
    final mixedCurrencies = currencies.length > 1;
    final activeQuotes = quotations.where((q) => !q.isExpired).toList();
    final pool = activeQuotes.isNotEmpty ? activeQuotes : quotations;
    final sorted = List.from(pool)
      ..sort((a, b) => a.totalAmount.compareTo(b.totalAmount));
    final lowest = sorted.first;
    final findings = <String>[];
    if (mixedCurrencies) {
      findings.add(
        'Mixed currencies detected (${currencies.join(", ")}). Normalize FX rates before comparing totals.',
      );
    }
    for (final q in quotations) {
      final expiryNote = q.isExpired
          ? 'EXPIRED'
          : 'Valid until ${q.validUntil.toUtc().toIso8601String().split("T").first}';
      findings.add(
        '${q.sellerName} (${q.quotationId}): Total ${q.currencyCode} ${q.totalAmount.toStringAsFixed(2)} '
        '(Subtotal: ${q.subtotal.toStringAsFixed(2)}, Tax: ${q.taxAmount.toStringAsFixed(2)}, Delivery: ${q.deliveryFee.toStringAsFixed(2)}) • $expiryNote • Terms: ${q.paymentTerms}',
      );
    }
    return MarketplaceQuotationComparisonResult(
      provenance: MarketplaceAiProvenance.groundedDeterministicOffline,
      lowestTotalQuotation: mixedCurrencies ? null : lowest,
      hasMixedCurrencies: mixedCurrencies,
      deterministicFindings: findings,
      advisorySummary: mixedCurrencies
          ? 'Quotations use different currencies; review line items and FX conversion before buyer acceptance.'
          : 'Lowest active total is ${lowest.currencyCode} ${lowest.totalAmount.toStringAsFixed(2)} from ${lowest.sellerName} (${lowest.quotationId}). Buyer review and explicit acceptance required.',
    );
  }

  /// Phase 12.7: AI Seller Listing Assistant (Draft only — never invents certifications
  /// or bypasses moderation governance).
  static MarketplaceSellerContentDraft draftSellerListingContent({
    required String productName,
    required String category,
    required String unitLabel,
    String rawSpecs = '',
    String serviceCoverage = '',
  }) {
    final cleanName = sanitizeUntrustedText(productName, maxLength: 100);
    final cleanCat = sanitizeUntrustedText(category, maxLength: 60);
    final cleanSpecs = sanitizeUntrustedText(rawSpecs, maxLength: 220);
    final cleanCoverage = sanitizeUntrustedText(
      serviceCoverage,
      maxLength: 100,
    );
    final missing = [
      if (cleanSpecs.isEmpty) 'Technical specifications / dimensions',
      if (cleanCoverage.isEmpty) 'Delivery or service coverage area',
      'Minimum order quantity (MOQ) & lead time',
    ];
    final descParts = [
      '$cleanName available under $cleanCat (priced per $unitLabel).',
      if (cleanSpecs.isNotEmpty) 'Specifications: $cleanSpecs.',
      if (cleanCoverage.isNotEmpty)
        'Service / Delivery Coverage: $cleanCoverage.',
      'Contact seller via TMG Marketplace RFQ for formal quotation and availability confirmation.',
    ];
    final keywords = {
      ...cleanName
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9]+'))
          .where((w) => w.length >= 3),
      ...cleanCat
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9]+'))
          .where((w) => w.length >= 3),
    }.take(8).toList();
    return MarketplaceSellerContentDraft(
      provenance: MarketplaceAiProvenance.groundedDeterministicOffline,
      suggestedTitle: cleanName,
      suggestedDescription: descParts.join(' '),
      suggestedKeywords: keywords,
      missingSpecifications: missing,
      requiresGovernanceApproval: true,
    );
  }

  static const Set _stopWords = {
    'find',
    'show',
    'need',
    'want',
    'for',
    'the',
    'and',
    'with',
    'from',
    'verified',
    'suppliers',
    'supplier',
    'offering',
    'near',
  };
}
