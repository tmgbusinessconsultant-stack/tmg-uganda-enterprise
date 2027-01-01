import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/capabilities/capability_actor_trust_policy.dart';
import 'package:tmg_app/core/capabilities/trusted_execution_policy.dart';

void main() {
  const onlineVerifiedTrust = CapabilityActorTrustResult(
    level: CapabilityActorTrustLevel.onlineVerified,
    explanation: 'Verified Firebase actor session',
  );

  const offlineRestrictedTrust = CapabilityActorTrustResult(
    level: CapabilityActorTrustLevel.offlineRestricted,
    explanation: 'Authenticated offline local session',
  );

  const unverifiedTrust = CapabilityActorTrustResult(
    level: CapabilityActorTrustLevel.unverified,
    explanation: 'Unverified session',
  );

  group('Stage 11A-6D3: TrustedExecutionPolicy Fail-Closed Evaluation', () {
    test('1. Online-verified actor with valid permission, tenant & branch is allowed', () {
      final res = TrustedExecutionPolicy.evaluate(
        action: TrustedExecutionAction.documentCreate,
        actorTrust: onlineVerifiedTrust,
        hasRequiredPermission: true,
        tenantMatches: true,
        branchMatches: true,
        isOnline: true,
      );
      expect(res.allowed, isTrue);
      expect(res.decision, TrustedExecutionDecision.allowed);
    });

    test('2. Unverified actor is denied even when permission & tenant flags are true', () {
      final res = TrustedExecutionPolicy.evaluate(
        action: TrustedExecutionAction.documentApprove,
        actorTrust: unverifiedTrust,
        hasRequiredPermission: true,
        tenantMatches: true,
        branchMatches: true,
        isOnline: true,
      );
      expect(res.allowed, isFalse);
      expect(res.decision, TrustedExecutionDecision.denied);
    });

    test('3. Offline-restricted actor requires online verification for sensitive mutations', () {
      final res = TrustedExecutionPolicy.evaluate(
        action: TrustedExecutionAction.financialApprove,
        actorTrust: offlineRestrictedTrust,
        hasRequiredPermission: true,
        tenantMatches: true,
        branchMatches: true,
        isOnline: false,
      );
      expect(res.allowed, isFalse);
      expect(res.decision, TrustedExecutionDecision.requiresOnlineVerification);
    });

    test('4. Offline-restricted trust is rejected even if caller passes isOnline: true', () {
      final res = TrustedExecutionPolicy.evaluate(
        action: TrustedExecutionAction.payoutExecute,
        actorTrust: offlineRestrictedTrust,
        hasRequiredPermission: true,
        tenantMatches: true,
        branchMatches: true,
        isOnline: true,
      );
      expect(res.allowed, isFalse);
      expect(res.decision, TrustedExecutionDecision.requiresOnlineVerification);
    });

    test('5. Cross-tenant access is denied immediately', () {
      final res = TrustedExecutionPolicy.evaluate(
        action: TrustedExecutionAction.taskAssign,
        actorTrust: onlineVerifiedTrust,
        hasRequiredPermission: true,
        tenantMatches: false,
        branchMatches: true,
        isOnline: true,
      );
      expect(res.allowed, isFalse);
      expect(res.decision, TrustedExecutionDecision.denied);
    });

    test('6. Branch mismatch is denied immediately', () {
      final res = TrustedExecutionPolicy.evaluate(
        action: TrustedExecutionAction.taskComplete,
        actorTrust: onlineVerifiedTrust,
        hasRequiredPermission: true,
        tenantMatches: true,
        branchMatches: false,
        isOnline: true,
      );
      expect(res.allowed, isFalse);
      expect(res.decision, TrustedExecutionDecision.denied);
    });

    test('7. Missing required permission is denied immediately', () {
      final res = TrustedExecutionPolicy.evaluate(
        action: TrustedExecutionAction.governanceApprove,
        actorTrust: onlineVerifiedTrust,
        hasRequiredPermission: false,
        tenantMatches: true,
        branchMatches: true,
        isOnline: true,
      );
      expect(res.allowed, isFalse);
      expect(res.decision, TrustedExecutionDecision.denied);
    });
  });
}
