import 'dart:math' as math;

class MarketplaceDiscoveryService {
  /// Haversine great-circle distance in kilometers between two coordinates.
  static double distanceKmBetween({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);

  /// Evaluates whether a listing matches country, hub/city, and nearby constraints.
  /// Ensures same-named cities in different countries stay distinct and guest buyers
  /// without an active business are never locked out of global browsing.
  static bool matchesLocationFilters({
    required String selectedCountry,
    required String selectedHub,
    required bool nearbyOnly,
    required String itemCountryCode,
    required String itemCity,
    required String itemRegion,
    required String itemLocationText,
    required String itemServiceCoverage,
    double? itemLatitude,
    double? itemLongitude,
    double? viewerLatitude,
    double? viewerLongitude,
    double maxRadiusKm = 75.0,
    String? viewerCity,
    String? viewerRegion,
    String? viewerCountryCode,
    String? fallbackDetectedHub,
  }) {
    final cleanSelCountry = selectedCountry.trim().toUpperCase();
    final cleanItemCountry = itemCountryCode.trim().toUpperCase();

    if (cleanSelCountry != 'ALL' && cleanSelCountry.isNotEmpty) {
      if (cleanItemCountry != cleanSelCountry) return false;
    }

    final cleanSelHub = selectedHub.trim().toLowerCase();
    if (cleanSelHub != 'all' && cleanSelHub.isNotEmpty) {
      final cityMatches = itemCity.trim().toLowerCase() == cleanSelHub;
      final locMatches = itemLocationText.toLowerCase().contains(cleanSelHub);
      if (!cityMatches && !locMatches) return false;
    }

    if (!nearbyOnly) return true;

    // 1. Coordinate-based radius discovery when both viewer and listing have coordinates
    if (viewerLatitude != null &&
        viewerLongitude != null &&
        itemLatitude != null &&
        itemLongitude != null) {
      final km = distanceKmBetween(
        lat1: viewerLatitude,
        lon1: viewerLongitude,
        lat2: itemLatitude,
        lon2: itemLongitude,
      );
      return km <= maxRadiusKm;
    }

    // 2. Structured locality fallback (uses viewer city/region or detected visitor hub for guests)
    final resolvedCity = (viewerCity ?? '').trim().isNotEmpty
        ? viewerCity!.trim().toLowerCase()
        : (fallbackDetectedHub ?? '').trim().toLowerCase();
    final resolvedRegion = (viewerRegion ?? '').trim().toLowerCase();
    final resolvedCountry = (viewerCountryCode ?? '').trim().toUpperCase();

    // If no viewer location or detected hub is available (e.g., guest with GPS denied),
    // preserve global browsing instead of returning an empty screen.
    if (resolvedCity.isEmpty && resolvedRegion.isEmpty) {
      return true;
    }

    // Keep same-named cities in different countries distinct when both specify a country
    if (resolvedCountry.isNotEmpty &&
        cleanItemCountry.isNotEmpty &&
        resolvedCountry != cleanItemCountry) {
      return false;
    }

    final hay = '$itemLocationText $itemCity $itemRegion $itemServiceCoverage'
        .toLowerCase();
    final cityHit =
        resolvedCity.isNotEmpty &&
        (itemCity.trim().toLowerCase() == resolvedCity ||
            hay.contains(resolvedCity));
    final regionHit =
        resolvedRegion.isNotEmpty &&
        (itemRegion.trim().toLowerCase() == resolvedRegion ||
            hay.contains(resolvedRegion));

    return cityHit || regionHit;
  }
}
