import '../../../models/business_model.dart';
import '../../../models/catalog_item_model.dart';
import '../presentation/p3_marketplace_growth_tab.dart';

class MarketplacePublicationDecision {
  final bool allowed;
  final SellerPublicationLifecycleState lifecycleState;
  final MarketplaceListingStatus effectiveModerationStatus;
  final String reason;

  const MarketplacePublicationDecision({
    required this.allowed,
    required this.lifecycleState,
    required this.effectiveModerationStatus,
    required this.reason,
  });
}

/// Authoritative governance policy for TMG Global Marketplace listing visibility.
/// Decouples seller KYC verification from independent product moderation approval.
class MarketplacePublicationPolicy {
  static MarketplaceListingStatus resolveExplicitModerationStatus({
    required CatalogItemModel item,
    MarketplaceListingStatus? remoteModerationStatus,
  }) {
    if (remoteModerationStatus != null) {
      return remoteModerationStatus;
    }
    final rawAttr = item.industryAttributes['marketplaceModerationStatus']
        ?.toString()
        .trim();
    if (rawAttr != null && rawAttr.isNotEmpty) {
      return MarketplaceListingStatus.fromName(rawAttr);
    }
    return MarketplaceListingStatus.pendingReview;
  }

  static MarketplacePublicationDecision evaluate({
    required BusinessModel biz,
    required CatalogItemModel item,
    MarketplaceListingStatus? explicitModerationStatus,
    bool requireInStock = false,
  }) {
    final effectiveMod = resolveExplicitModerationStatus(
      item: item,
      remoteModerationStatus: explicitModerationStatus,
    );

    if (biz.verificationStatus == SellerVerificationStatus.suspended ||
        effectiveMod == MarketplaceListingStatus.suspended) {
      return MarketplacePublicationDecision(
        allowed: false,
        lifecycleState: SellerPublicationLifecycleState.suspended,
        effectiveModerationStatus: effectiveMod,
        reason: 'Seller or listing is suspended by marketplace governance.',
      );
    }

    if (biz.verificationStatus == SellerVerificationStatus.rejected ||
        effectiveMod == MarketplaceListingStatus.rejected) {
      return MarketplacePublicationDecision(
        allowed: false,
        lifecycleState: SellerPublicationLifecycleState.rejected,
        effectiveModerationStatus: effectiveMod,
        reason: 'Seller verification or listing moderation was rejected.',
      );
    }

    if (!biz.isOnMarketplace || !item.isPublishedToMarketplace) {
      return MarketplacePublicationDecision(
        allowed: false,
        lifecycleState: SellerPublicationLifecycleState.draft,
        effectiveModerationStatus: effectiveMod,
        reason: 'Seller or product is not opted into the public marketplace.',
      );
    }

    if (item.name.trim().isEmpty || item.sellingPriceUGX <= 0) {
      return MarketplacePublicationDecision(
        allowed: false,
        lifecycleState: SellerPublicationLifecycleState.draft,
        effectiveModerationStatus: effectiveMod,
        reason: 'Listing requires a valid product name and positive price.',
      );
    }

    if (requireInStock && item.isOutOfStock) {
      return MarketplacePublicationDecision(
        allowed: false,
        lifecycleState: SellerPublicationLifecycleState.draft,
        effectiveModerationStatus: effectiveMod,
        reason: 'Listing is currently out of stock.',
      );
    }

    if (!biz.isVerifiedSeller) {
      return MarketplacePublicationDecision(
        allowed: false,
        lifecycleState:
            SellerPublicationLifecycleState.awaitingSellerVerification,
        effectiveModerationStatus: effectiveMod,
        reason: 'Seller KYC verification is still pending.',
      );
    }

    if (effectiveMod != MarketplaceListingStatus.approved) {
      return MarketplacePublicationDecision(
        allowed: false,
        lifecycleState: SellerPublicationLifecycleState.pendingReview,
        effectiveModerationStatus: effectiveMod,
        reason: 'Listing has not received independent moderation approval.',
      );
    }

    return MarketplacePublicationDecision(
      allowed: true,
      lifecycleState: SellerPublicationLifecycleState.published,
      effectiveModerationStatus: MarketplaceListingStatus.approved,
      reason: 'Verified seller and approved listing.',
    );
  }
}
