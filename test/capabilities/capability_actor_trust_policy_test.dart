import 'package:flutter_test/flutter_test.dart';

import 'package:tmg_app/core/capabilities/capability_actor_trust_policy.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';

void main() {
  group('Stage 05F-1E5: Actor Trust Policy', () {
    const businessId = 'biz_trust_test';

    late TmgUserContext boss;

    setUp(() {
      boss = TmgUserContext.verified(
        userId: 'firebase_uid_boss',
        userName: 'Verified Boss',
        roleCode: 'BOSS',
        businessId: businessId,
        branchId: 'br_main',
      );
    });

    CapabilityActorTrustResult evaluate(CapabilityActorEvidence evidence) {
      return CapabilityActorTrustPolicy.evaluate(
        actor: boss,
        evidence: evidence,
      );
    }

    test('1. Matching verified Firebase claims qualify for online trust', () {
      final result = evaluate(
        const CapabilityActorEvidence(
          expectedBusinessId: businessId,
          expectedBranchId: 'br_main',
          firebaseClaimsVerified: true,
          verifiedFirebaseUid: 'firebase_uid_boss',
          verifiedFirebaseBusinessId: businessId,
          verifiedFirebaseRole: 'BOSS',
          verifiedFirebaseBranchId: 'br_main',
        ),
      );

      expect(result.isOnlineVerified, isTrue);
    });

    test('2. Missing Firebase claims are denied', () {
      final result = evaluate(
        const CapabilityActorEvidence(expectedBusinessId: businessId),
      );

      expect(result.isUnverified, isTrue);
    });

    test('3. Cross-tenant Firebase claims are denied', () {
      final result = evaluate(
        const CapabilityActorEvidence(
          expectedBusinessId: businessId,
          firebaseClaimsVerified: true,
          verifiedFirebaseUid: 'firebase_uid_boss',
          verifiedFirebaseBusinessId: 'another_business',
          verifiedFirebaseRole: 'BOSS',
          verifiedFirebaseBranchId: 'br_main',
        ),
      );

      expect(result.isUnverified, isTrue);
    });

    test('4. Branch mismatch is denied', () {
      final result = evaluate(
        const CapabilityActorEvidence(
          expectedBusinessId: businessId,
          expectedBranchId: 'br_other',
          firebaseClaimsVerified: true,
          verifiedFirebaseUid: 'firebase_uid_boss',
          verifiedFirebaseBusinessId: businessId,
          verifiedFirebaseRole: 'BOSS',
          verifiedFirebaseBranchId: 'br_main',
        ),
      );

      expect(result.isUnverified, isTrue);
    });

    test('5. Expired session is denied', () {
      final result = evaluate(
        const CapabilityActorEvidence(
          expectedBusinessId: businessId,
          localSessionAuthenticated: true,
          sessionExpired: true,
        ),
      );

      expect(result.isUnverified, isTrue);
    });

    test('6. Revoked session is denied', () {
      final result = evaluate(
        const CapabilityActorEvidence(
          expectedBusinessId: businessId,
          localSessionAuthenticated: true,
          sessionRevoked: true,
        ),
      );

      expect(result.isUnverified, isTrue);
    });

    test(
      '7. Authenticated local session receives restricted offline trust',
      () {
        final result = evaluate(
          const CapabilityActorEvidence(
            expectedBusinessId: businessId,
            localSessionAuthenticated: true,
          ),
        );

        expect(result.isOfflineRestricted, isTrue);
      },
    );

    test('8. Demo workspace cannot qualify for production trust', () {
      final result = evaluate(
        const CapabilityActorEvidence(
          expectedBusinessId: businessId,
          localSessionAuthenticated: true,
          isDemoWorkspace: true,
        ),
      );

      expect(result.isUnverified, isTrue);
    });

    test('9. Local lease alone does not establish online trust', () {
      final result = evaluate(
        const CapabilityActorEvidence(expectedBusinessId: businessId),
      );

      expect(result.isOnlineVerified, isFalse);
    });

    test('10. Unknown role is denied', () {
      final unknownActor = TmgUserContext.verified(
        userId: 'unknown_uid',
        userName: 'Unknown Actor',
        roleCode: 'UNKNOWN_ROLE',
        businessId: businessId,
      );

      final result = CapabilityActorTrustPolicy.evaluate(
        actor: unknownActor,
        evidence: const CapabilityActorEvidence(
          expectedBusinessId: businessId,
          localSessionAuthenticated: true,
        ),
      );

      expect(result.isUnverified, isTrue);
    });
  });
}
