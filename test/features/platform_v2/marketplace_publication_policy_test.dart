import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:tmg_app/features/platform_v2/services/marketplace_publication_policy.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';

void main() {
  BusinessModel makeBiz({
    SellerVerificationStatus verification = SellerVerificationStatus.verified,
    bool isOnMarketplace = true,
  }) {
    return BusinessModel(
      id: 'biz_1',
      businessName: 'Kampala Agro Exports',
      bossName: 'Sarah',
      phone: '+256700000001',
      businessType: BusinessType.retail,
      planName: 'Enterprise',
      monthlyFeeUGX: 50000,
      amountPaidUGX: 50000,
      branches: const [],
      verificationStatus: verification,
      isOnMarketplace: isOnMarketplace,
    );
  }

  CatalogItemModel makeItem({
    bool isPublished = true,
    String? modStatus,
    double price = 25000,
  }) {
    return CatalogItemModel(
      id: 'prod_1',
      businessId: 'biz_1',
      branchId: 'branch_1',
      name: 'Organic Coffee Beans 1kg',
      category: 'Agriculture',
      costPriceUGX: 15000,
      sellingPriceUGX: price,
      isPublishedToMarketplace: isPublished,
      industryAttributes: modStatus != null
          ? {'marketplaceModerationStatus': modStatus}
          : const {},
    );
  }

  group('MarketplacePublicationPolicy Governance Matrix (MKT-001 & MKT-002)', () {
    test('Verified seller creating listing without explicit approval stays pendingReview (Hidden)', () {
      final decision = MarketplacePublicationPolicy.evaluate(
        biz: makeBiz(verification: SellerVerificationStatus.verified),
        item: makeItem(isPublished: true, modStatus: null),
      );
      expect(decision.allowed, isFalse);
      expect(
        decision.lifecycleState,
        SellerPublicationLifecycleState.pendingReview,
      );
      expect(
        decision.effectiveModerationStatus,
        MarketplaceListingStatus.pendingReview,
      );
    });

    test('Pending seller with approved listing remains hidden until seller verified', () {
      final decision = MarketplacePublicationPolicy.evaluate(
        biz: makeBiz(verification: SellerVerificationStatus.pending),
        item: makeItem(isPublished: true, modStatus: 'approved'),
      );
      expect(decision.allowed, isFalse);
      expect(
        decision.lifecycleState,
        SellerPublicationLifecycleState.awaitingSellerVerification,
      );
    });

    test(
      'Verified seller + explicitly approved listing becomes publicly visible',
      () {
        final decision = MarketplacePublicationPolicy.evaluate(
          biz: makeBiz(verification: SellerVerificationStatus.verified),
          item: makeItem(isPublished: true, modStatus: 'approved'),
        );
        expect(decision.allowed, isTrue);
        expect(
          decision.lifecycleState,
          SellerPublicationLifecycleState.published,
        );
      },
    );

    test('Suspended seller hides even an approved listing', () {
      final decision = MarketplacePublicationPolicy.evaluate(
        biz: makeBiz(verification: SellerVerificationStatus.suspended),
        item: makeItem(isPublished: true, modStatus: 'approved'),
      );
      expect(decision.allowed, isFalse);
      expect(
        decision.lifecycleState,
        SellerPublicationLifecycleState.suspended,
      );
    });

    test('Rejected listing remains hidden for a verified seller', () {
      final decision = MarketplacePublicationPolicy.evaluate(
        biz: makeBiz(verification: SellerVerificationStatus.verified),
        item: makeItem(isPublished: true, modStatus: 'rejected'),
      );
      expect(decision.allowed, isFalse);
      expect(decision.lifecycleState, SellerPublicationLifecycleState.rejected);
    });
  });
}
