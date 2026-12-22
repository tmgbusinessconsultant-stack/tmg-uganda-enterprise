import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/platform_v2/services/marketplace_discovery_service.dart';

void main() {
  group('Phase 8: MarketplaceDiscoveryService Geo & Radius Accuracy', () {
    test('Calculates Haversine distance accurately between Kampala and Entebbe (~35km)', () {
      final km = MarketplaceDiscoveryService.distanceKmBetween(
        lat1: 0.3476,
        lon1: 32.5825,
        lat2: 0.0512,
        lon2: 32.4637,
      );
      expect(km, greaterThan(30));
      expect(km, lessThan(42));
    });

    test('Keeps same-named cities in different countries distinct', () {
      final londonUk = MarketplaceDiscoveryService.matchesLocationFilters(
        selectedCountry: 'GB',
        selectedHub: 'London',
        nearbyOnly: false,
        itemCountryCode: 'GB',
        itemCity: 'London',
        itemRegion: 'Greater London',
        itemLocationText: 'London, UK',
        itemServiceCoverage: 'London',
      );
      final londonCa = MarketplaceDiscoveryService.matchesLocationFilters(
        selectedCountry: 'GB',
        selectedHub: 'London',
        nearbyOnly: false,
        itemCountryCode: 'CA',
        itemCity: 'London',
        itemRegion: 'Ontario',
        itemLocationText: 'London, Ontario, Canada',
        itemServiceCoverage: 'London',
      );
      expect(londonUk, isTrue);
      expect(londonCa, isFalse);
    });

    test('Guest buyer without coordinates or active business preserves global discovery', () {
      final visible = MarketplaceDiscoveryService.matchesLocationFilters(
        selectedCountry: 'ALL',
        selectedHub: 'ALL',
        nearbyOnly: true,
        itemCountryCode: 'QA',
        itemCity: 'Doha',
        itemRegion: 'Doha',
        itemLocationText: 'West Bay, Doha, Qatar',
        itemServiceCoverage: 'Doha',
        viewerCity: '',
        viewerRegion: '',
        viewerCountryCode: '',
        fallbackDetectedHub: null,
      );
      expect(visible, isTrue);
    });
  });
}
