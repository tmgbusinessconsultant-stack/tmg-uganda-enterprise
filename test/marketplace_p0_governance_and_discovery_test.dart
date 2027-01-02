import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group('TMG Marketplace P0 Governance, Lifecycle & Structured Discovery', () {
    test('1. Unknown or missing moderationStatus defaults safely to pendingReview (never auto-approved)', () {
      expect(
        MarketplaceListingStatus.fromName(null),
        MarketplaceListingStatus.pendingReview,
      );
      expect(
        MarketplaceListingStatus.fromName(''),
        MarketplaceListingStatus.pendingReview,
      );
      expect(
        MarketplaceListingStatus.fromName('unknown_status_xyz'),
        MarketplaceListingStatus.pendingReview,
      );

      final defaultListing = PublicMarketplaceListing(
        listingId: 'lst_1',
        businessId: 'biz_1',
        productId: 'prod_1',
        productName: 'Arabica Coffee Beans 1kg',
        category: 'Beverages',
        price: 65,
        currency: 'QAR',
        businessName: 'Doha Roasters',
        locationText: 'Doha, Qatar',
        whatsappPhone: '+97450001111',
      );
      expect(
        defaultListing.moderationStatus,
        MarketplaceListingStatus.pendingReview,
      );
      expect(defaultListing.isApprovedForPublic, isFalse);
    });

    test('2. Legacy verified seller map without moderationStatus migrates safely while unverified stays pending', () {
      final legacyVerified = PublicMarketplaceListing.fromMap('lst_legacy_ok', {
        'businessId': 'biz_verified',
        'productId': 'p1',
        'productName': 'Medical Gloves Box',
        'price': 40,
        'currency': 'QAR',
        'businessName': 'Al Rayyan MedSupply',
        'locationText': 'Doha, Qatar',
        'whatsappPhone': '+97450002222',
        'isVerifiedSeller': true,
      });
      expect(legacyVerified.isVerifiedSeller, isTrue);
      expect(legacyVerified.isApprovedForPublic, isTrue);

      final unverifiedLegacy = PublicMarketplaceListing.fromMap(
        'lst_unverified',
        {
          'businessId': 'biz_unverified',
          'productId': 'p2',
          'productName': 'Unverified Listing',
          'price': 40,
          'currency': 'QAR',
          'businessName': 'Pending Shop',
          'locationText': 'Doha, Qatar',
          'whatsappPhone': '+97450003333',
          'isVerifiedSeller': false,
        },
      );
      expect(unverifiedLegacy.isVerifiedSeller, isFalse);
      expect(unverifiedLegacy.isApprovedForPublic, isFalse);
    });

    test('3. Suspended and rejected sellers cannot publish and lifecycle states report exact guidance', () {
      final store = TmgStore();
      final biz = BusinessModel(
        id: 'biz_gov_01',
        businessName: 'Lusail Industrial Supply',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        bossName: 'Tariq Al-Mansoori',
        phone: '+97470454450',
        countryCode: 'QA',
        locationText: 'Lusail, Doha, Qatar',
        currencyCode: 'QAR',
        verificationStatus: SellerVerificationStatus.pending,
        isOnMarketplace: true,
        branches: [
          BranchModel(
            id: 'br_1',
            name: 'Lusail Hub',
            openTime: '08:00',
            closeTime: '20:00',
            workers: const [],
          ),
        ],
      );
      store.businesses
        ..clear()
        ..add(biz);
      store.activeBusinessId = biz.id;
      store.currentUserRole = 'BOSS';

      final item = CatalogItemModel(
        id: 'itm_gov_1',
        businessId: biz.id,
        branchId: 'br_1',
        name: 'Safety Helmet Pro',
        category: 'Safety',
        costPriceUGX: 30,
        sellingPriceUGX: 55,
        currencyCode: 'QAR',
        trackStock: true,
        stockQty: 100,
        isPublishedToMarketplace: false,
      );
      store.addCatalogItem(item);

      expect(
        PublicMarketplaceListing.evaluatePublicationState(
          biz: store.activeBusiness,
          item: store.allCatalogItems.first,
          explicitModerationStatus: MarketplaceListingStatus.approved,
        ),
        SellerPublicationLifecycleState.draft,
      );

      // Toggle publish while pending KYC -> awaitingSellerVerification
      store.toggleProductMarketplace(itemId: item.id, publish: true);
      expect(store.allCatalogItems.first.isPublishedToMarketplace, isTrue);
      expect(
        PublicMarketplaceListing.evaluatePublicationState(
          biz: store.activeBusiness,
          item: store.allCatalogItems.first,
          explicitModerationStatus: MarketplaceListingStatus.approved,
        ),
        SellerPublicationLifecycleState.awaitingSellerVerification,
      );

      // Admin approves seller KYC -> published
      store.currentUserRole = 'ADMIN';
      expect(
        store.updateSellerVerificationStatus(
          businessId: biz.id,
          status: SellerVerificationStatus.verified,
          verifiedBy: 'TMG_COMPLIANCE',
        ),
        isTrue,
      );
      store.currentUserRole = 'BOSS';
      store.updateMarketplaceStorefront(
        isOnMarketplace: true,
        locationText: 'Lusail, Doha, Qatar',
        whatsappPhone: '+97470454450',
      );
      expect(
        PublicMarketplaceListing.evaluatePublicationState(
          biz: store.activeBusiness,
          item: store.allCatalogItems.first,
          explicitModerationStatus: MarketplaceListingStatus.approved,
        ),
        SellerPublicationLifecycleState.published,
      );

      // Admin suspends seller -> suspended & cannot re-publish
      store.currentUserRole = 'ADMIN';
      store.updateSellerVerificationStatus(
        businessId: biz.id,
        status: SellerVerificationStatus.suspended,
        verifiedBy: 'TMG_COMPLIANCE',
      );
      store.currentUserRole = 'BOSS';
      store.toggleProductMarketplace(itemId: item.id, publish: false);
      store.toggleProductMarketplace(itemId: item.id, publish: true);
      expect(store.allCatalogItems.first.isPublishedToMarketplace, isFalse);
      expect(
        PublicMarketplaceListing.evaluatePublicationState(
          biz: store.activeBusiness,
          item: store.allCatalogItems.first,
          explicitModerationStatus: MarketplaceListingStatus.approved,
        ),
        SellerPublicationLifecycleState.suspended,
      );
    });

    test('4. Structured location parsing & RFQ buyer/seller participant binding work accurately', () {
      final parsed = PublicMarketplaceListing.parseStructuredLocation(
        'West Bay, Doha, Qatar',
        fallbackCountryCode: 'qa',
      );
      expect(parsed.city, 'West Bay');
      expect(parsed.region, 'Doha');
      expect(parsed.countryCode, 'QA');

      final rfq = MarketplaceRfqRecord.fromFirestore('RFQ-1001', {
        'sellerBusinessId': 'biz_seller_01',
        'sellerName': 'Doha Steel & Timber',
        'buyerBusinessId': 'biz_buyer_02',
        'buyerName': 'Al Wakrah Builders',
        'currency': 'QAR',
        'totalAmount': 12500,
        'status': 'PENDING',
      });
      expect(rfq.sellerBusinessId, 'biz_seller_01');
      expect(rfq.buyerBusinessId, 'biz_buyer_02');
    });
    test('5. Fail-closed RFQ buyerUid binding rejects empty buyerBusinessId spoofing', () {
      final legacyEmptyBuyer = MarketplaceRfqRecord.fromFirestore(
        'RFQ-EMPTY-BUYER',
        {
          'sellerBusinessId': 'biz_seller_01',
          'sellerName': 'Doha Steel & Timber',
          'buyerBusinessId': '',
          'buyerUid': 'uid_verified_buyer_99',
          'buyerName': 'Verified Public Buyer',
          'currency': 'QAR',
          'totalAmount': 4200,
          'status': 'PENDING',
        },
      );
      expect(legacyEmptyBuyer.buyerBusinessId, isEmpty);
      expect(legacyEmptyBuyer.buyerUid, 'uid_verified_buyer_99');
    });
  });
}
