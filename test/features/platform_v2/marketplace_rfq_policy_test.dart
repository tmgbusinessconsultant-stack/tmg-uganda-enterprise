import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/platform_v2/services/marketplace_rfq_policy.dart';

void main() {
  group('MarketplaceRfqPolicy Actor & State-Transition Contract', () {
    test(
      'Seller can transition PENDING -> QUOTED and PENDING -> DECLINED only',
      () {
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'PENDING',
            nextStatus: 'QUOTED',
            actor: MarketplaceRfqActor.seller,
          ).allowed,
          isTrue,
        );
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'PENDING',
            nextStatus: 'DECLINED',
            actor: MarketplaceRfqActor.seller,
          ).allowed,
          isTrue,
        );
        // Seller MUST NOT self-accept or convert
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'PENDING',
            nextStatus: 'ACCEPTED',
            actor: MarketplaceRfqActor.seller,
          ).allowed,
          isFalse,
        );
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'QUOTED',
            nextStatus: 'ACCEPTED',
            actor: MarketplaceRfqActor.seller,
          ).allowed,
          isFalse,
        );
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'ACCEPTED',
            nextStatus: 'CONVERTED',
            actor: MarketplaceRfqActor.seller,
          ).allowed,
          isFalse,
        );
      },
    );

    test(
      'Buyer can cancel PENDING, accept/reject QUOTED, and convert ACCEPTED',
      () {
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'PENDING',
            nextStatus: 'CANCELLED',
            actor: MarketplaceRfqActor.buyer,
          ).allowed,
          isTrue,
        );
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'QUOTED',
            nextStatus: 'ACCEPTED',
            actor: MarketplaceRfqActor.buyer,
          ).allowed,
          isTrue,
        );
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'QUOTED',
            nextStatus: 'REJECTED',
            actor: MarketplaceRfqActor.buyer,
          ).allowed,
          isTrue,
        );
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'ACCEPTED',
            nextStatus: 'CONVERTED',
            actor: MarketplaceRfqActor.buyer,
          ).allowed,
          isTrue,
        );
        // Buyer MUST NOT forge a quote or skip QUOTED state
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'PENDING',
            nextStatus: 'QUOTED',
            actor: MarketplaceRfqActor.buyer,
          ).allowed,
          isFalse,
        );
        expect(
          MarketplaceRfqPolicy.validateTransition(
            currentStatus: 'PENDING',
            nextStatus: 'ACCEPTED',
            actor: MarketplaceRfqActor.buyer,
          ).allowed,
          isFalse,
        );
      },
    );

    test('Unauthorized actor is always blocked', () {
      expect(
        MarketplaceRfqPolicy.validateTransition(
          currentStatus: 'PENDING',
          nextStatus: 'CANCELLED',
          actor: MarketplaceRfqActor.unauthorized,
        ).allowed,
        isFalse,
      );
    });
  });
}
