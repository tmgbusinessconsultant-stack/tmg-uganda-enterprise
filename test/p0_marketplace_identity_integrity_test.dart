import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:tmg_app/features/platform_v2/services/marketplace_url_service.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';

void main() {
  group('P0 Marketplace Identity Integrity', () {
    test('1. Uses registered businessName instead of owner bossName', () {
      final biz = BusinessModel(
        id: 'biz_const_01',
        businessName: 'ABC Construction Ltd',
        bossName: 'John Smith',
        phone: '+9745550101',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        monthlyFeeUGX: 50000,
        amountPaidUGX: 50000,
        branches: const [],
      );
      final item = CatalogItemModel(
        id: 'item_cement_01',
        businessId: 'biz_const_01',
        branchId: 'br_const_01',
        name: 'Portland Cement 50kg',
        category: 'Building Materials',
        sellingPriceUGX: 32,
      );
      final listing = PublicMarketplaceListing.fromBusinessAndProduct(
        biz: biz,
        item: item,
      );
      expect(listing.businessName, 'ABC Construction Ltd');
      expect(listing.businessName, isNot('John Smith'));
    });
    test('2. SellerVerificationStatus replaces fake location+WhatsApp verification', () {
      final unverifiedBiz = BusinessModel(
        id: 'biz_med_02',
        businessName: 'Doha Medical Supplies',
        bossName: 'Ahmed Hassan',
        phone: '+9745550202',
        whatsappPhone: '+9745550202',
        locationText: 'Industrial Area, Doha',
        businessType: BusinessType.pharmacy,
        planName: 'Business',
        monthlyFeeUGX: 25000,
        amountPaidUGX: 25000,
        branches: const [],
      );
      final item = CatalogItemModel(
        id: 'item_gloves_01',
        businessId: 'biz_med_02',
        branchId: 'br_med_02',
        name: 'Surgical Gloves Box',
        category: 'Medical',
        sellingPriceUGX: 15,
      );
      final pendingListing = PublicMarketplaceListing.fromBusinessAndProduct(
        biz: unverifiedBiz,
        item: item,
      );
      expect(
        pendingListing.verificationStatus,
        SellerVerificationStatus.pending,
      );
      expect(pendingListing.isVerifiedSeller, isFalse);
      // Round-trip legacy/serialized map without false-positive verification
      final restoredPending = PublicMarketplaceListing.fromMap(
        pendingListing.listingId,
        pendingListing.toPublicMap(),
      );
      expect(restoredPending.isVerifiedSeller, isFalse);
      // Admin-approved KYC verification
      final verifiedBiz = unverifiedBiz.copyWith(
        verificationStatus: SellerVerificationStatus.verified,
        verifiedAtUtc: DateTime.utc(2026, 12, 3),
        verifiedBy: 'admin_super_01',
        verificationReference: 'CR-2026-88412',
      );
      final jsonRoundTrip = BusinessModel.fromJson(verifiedBiz.toJson());
      expect(jsonRoundTrip.businessName, 'Doha Medical Supplies');
      expect(
        jsonRoundTrip.verificationStatus,
        SellerVerificationStatus.verified,
      );
      expect(jsonRoundTrip.isVerifiedSeller, isTrue);
      expect(jsonRoundTrip.verificationReference, 'CR-2026-88412');
      final verifiedListing = PublicMarketplaceListing.fromBusinessAndProduct(
        biz: jsonRoundTrip,
        item: item,
      );
      expect(verifiedListing.isVerifiedSeller, isTrue);
      expect(
        PublicMarketplaceListing.fromMap(
          verifiedListing.listingId,
          verifiedListing.toPublicMap(),
        ).isVerifiedSeller,
        isTrue,
      );
    });
    test('3. Dynamic MarketplaceUrlService supports tenant isolation and white-label domains', () {
      expect(
        MarketplaceUrlService.storefrontUrlForBusiness('biz_log_03'),
        'https://tmg.global/store/biz_log_03',
      );
      expect(
        MarketplaceUrlService.storefrontUrlForBusiness(
          'biz_log_03',
          whiteLabelSlug: 'global-logistics',
        ),
        'https://global-logistics.tmg.global/store',
      );
      expect(
        MarketplaceUrlService.storefrontUrlForBusiness(
          'biz_log_03',
          customDomain: 'trade.globallogistics.example',
        ),
        'https://trade.globallogistics.example/store',
      );
      final listing = PublicMarketplaceListing(
        listingId: 'biz_log_03_item_1',
        businessId: 'biz_log_03',
        productId: 'item_1',
        productName: 'Freight Container 40ft',
        category: 'Logistics',
        price: 4500,
        currency: 'USD',
        businessName: 'Global Logistics Group',
        locationText: 'Port Terminal',
        whatsappPhone: '+9745550303',
      );
      expect(listing.shareStorefrontUrl, 'https://tmg.global/store/biz_log_03');
      expect(
        listing.shareStorefrontUrl.contains('tmgbusinessconsulting.com'),
        isFalse,
      );
    });
  });
}
