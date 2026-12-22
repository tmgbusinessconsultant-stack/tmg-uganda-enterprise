enum MarketplaceSubmissionState {
  draft,
  pendingSync,
  submitted,
  failed,
}

enum MarketplaceRfqActor {
  buyer,
  seller,
  platformAdmin,
  unauthorized,
}

class MarketplaceRfqTransitionResult {
  final bool allowed;
  final String reason;

  const MarketplaceRfqTransitionResult({
    required this.allowed,
    required this.reason,
  });
}

/// Single authoritative state-transition contract for TMG Marketplace RFQs.
/// Mirrors `firestore.rules` (marketplace_rfqs) 1:1.
class MarketplaceRfqPolicy {
  static const String statusPending = 'PENDING';
  static const String statusQuoted = 'QUOTED';
  static const String statusDeclined = 'DECLINED';
  static const String statusAccepted = 'ACCEPTED';
  static const String statusRejected = 'REJECTED';
  static const String statusCancelled = 'CANCELLED';
  static const String statusConverted = 'CONVERTED';

  static String normalizeStatus(String raw) {
    final s = raw.trim().toUpperCase();
    if (s == 'CONVERTED TO SALE' || s == statusConverted) return statusConverted;
    if (s == 'CONFIRMED' || s == statusAccepted) return statusAccepted;
    if (s == statusQuoted) return statusQuoted;
    if (s == statusDeclined) return statusDeclined;
    if (s == statusRejected) return statusRejected;
    if (s == statusCancelled) return statusCancelled;
    return statusPending;
  }

  static MarketplaceRfqActor resolveActor({
    required bool isPlatformAdmin,
    required String activeBusinessId,
    required String currentUserUid,
    required String sellerBusinessId,
    required String buyerBusinessId,
    required String buyerUid,
    required bool isPublicBuyerMode,
  }) {
    if (isPlatformAdmin) return MarketplaceRfqActor.platformAdmin;

    final cleanActiveBiz = activeBusinessId.trim();
    final cleanSellerBiz = sellerBusinessId.trim();
    final cleanBuyerBiz = buyerBusinessId.trim();
    final cleanUid = currentUserUid.trim();
    final cleanBuyerUid = buyerUid.trim();

    if (!isPublicBuyerMode &&
        cleanActiveBiz.isNotEmpty &&
        cleanActiveBiz == cleanSellerBiz) {
      return MarketplaceRfqActor.seller;
    }

    if ((cleanBuyerBiz.isNotEmpty && cleanActiveBiz == cleanBuyerBiz) ||
        (cleanBuyerUid.isNotEmpty && cleanUid == cleanBuyerUid)) {
      return MarketplaceRfqActor.buyer;
    }

    return MarketplaceRfqActor.unauthorized;
  }

  static MarketplaceRfqTransitionResult validateTransition({
    required String currentStatus,
    required String nextStatus,
    required MarketplaceRfqActor actor,
  }) {
    final from = normalizeStatus(currentStatus);
    final to = normalizeStatus(nextStatus);

    if (actor == MarketplaceRfqActor.unauthorized) {
      return const MarketplaceRfqTransitionResult(
        allowed: false,
        reason: 'Actor is not authorized for this RFQ.',
      );
    }

    if (actor == MarketplaceRfqActor.platformAdmin) {
      return const MarketplaceRfqTransitionResult(
        allowed: true,
        reason: 'Authorized platform admin override.',
      );
    }

    if (from == to) {
      return const MarketplaceRfqTransitionResult(
        allowed: true,
        reason: 'Note update without status transition.',
      );
    }

    if (actor == MarketplaceRfqActor.seller) {
      if (from == statusPending &&
          (to == statusQuoted || to == statusDeclined)) {
        return const MarketplaceRfqTransitionResult(
          allowed: true,
          reason: 'Seller authorized to quote or decline pending RFQ.',
        );
      }
      return MarketplaceRfqTransitionResult(
        allowed: false,
        reason: 'Seller cannot transition RFQ from $from to $to.',
      );
    }

    if (actor == MarketplaceRfqActor.buyer) {
      if (from == statusPending && to == statusCancelled) {
        return const MarketplaceRfqTransitionResult(
          allowed: true,
          reason: 'Buyer authorized to cancel pending RFQ.',
        );
      }
      if (from == statusQuoted &&
          (to == statusAccepted ||
              to == statusRejected ||
              to == statusCancelled)) {
        return const MarketplaceRfqTransitionResult(
          allowed: true,
          reason: 'Buyer authorized to respond to seller quotation.',
        );
      }
      if (from == statusAccepted && to == statusConverted) {
        return const MarketplaceRfqTransitionResult(
          allowed: true,
          reason: 'Buyer authorized to convert accepted quotation to order.',
        );
      }
      return MarketplaceRfqTransitionResult(
        allowed: false,
        reason: 'Buyer cannot transition RFQ from $from to $to.',
      );
    }

    return const MarketplaceRfqTransitionResult(
      allowed: false,
      reason: 'Unhandled actor transition.',
    );
  }
}
