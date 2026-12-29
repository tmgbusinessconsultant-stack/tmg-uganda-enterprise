/// Dynamic multi-tenant & white-label storefront URL generator.
class MarketplaceUrlService {
  static const String defaultMarketplaceHost = 'https://tmg.global';

  static String _normalizeDomain(String raw) {
    var clean = raw.trim();
    if (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
      clean = 'https://$clean';
    }
    return clean;
  }

  /// Generates a tenant-isolated storefront URL supporting custom white-label domains,
  /// white-label subdomains, and canonical global marketplace routing.
  static String storefrontUrlForBusiness(
    String businessId, {
    String? customDomain,
    String? whiteLabelSlug,
    String baseHost = defaultMarketplaceHost,
  }) {
    final safeId = Uri.encodeComponent(businessId.trim());
    final domain = (customDomain ?? '').trim();
    if (domain.isNotEmpty) {
      return '${_normalizeDomain(domain)}/store';
    }
    final slug = (whiteLabelSlug ?? '').trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9-]'),
      '',
    );
    if (slug.isNotEmpty) {
      return 'https://$slug.tmg.global/store';
    }
    final host = _normalizeDomain(baseHost);
    return '$host/store/$safeId';
  }

  /// Generates a direct deep-link URL to a specific marketplace listing.
  static String listingUrlForItem(
    String businessId,
    String listingId, {
    String? customDomain,
    String? whiteLabelSlug,
    String baseHost = defaultMarketplaceHost,
  }) {
    final storeUrl = storefrontUrlForBusiness(
      businessId,
      customDomain: customDomain,
      whiteLabelSlug: whiteLabelSlug,
      baseHost: baseHost,
    );
    final safeListing = Uri.encodeComponent(listingId.trim());
    return '$storeUrl/item/$safeListing';
  }
}
