import 'capability_actor_trust_policy.dart';

enum TrustedExecutionAction {
  documentCreate,
  documentEdit,
  documentApprove,
  taskAssign,
  taskComplete,
  governanceApprove,
  financialApprove,
  payoutExecute,
}

enum TrustedExecutionDecision { allowed, denied, requiresOnlineVerification }

class TrustedExecutionResult {
  final TrustedExecutionDecision decision;
  final String reason;

  const TrustedExecutionResult({required this.decision, required this.reason});

  bool get allowed => decision == TrustedExecutionDecision.allowed;
}

abstract final class TrustedExecutionPolicy {
  static TrustedExecutionResult evaluate({
    required TrustedExecutionAction action,
    required CapabilityActorTrustResult actorTrust,
    required bool hasRequiredPermission,
    required bool tenantMatches,
    required bool branchMatches,
    required bool isOnline,
  }) {
    if (!tenantMatches || !branchMatches) {
      return const TrustedExecutionResult(
        decision: TrustedExecutionDecision.denied,
        reason: 'Tenant or branch authorization mismatch.',
      );
    }

    if (!hasRequiredPermission) {
      return const TrustedExecutionResult(
        decision: TrustedExecutionDecision.denied,
        reason: 'Required permission is missing.',
      );
    }

    if (actorTrust.isUnverified) {
      return const TrustedExecutionResult(
        decision: TrustedExecutionDecision.denied,
        reason: 'Verified actor authority is required.',
      );
    }

    if (!isOnline || !actorTrust.isOnlineVerified) {
      return const TrustedExecutionResult(
        decision: TrustedExecutionDecision.requiresOnlineVerification,
        reason: 'Trusted online authorization is required.',
      );
    }

    return const TrustedExecutionResult(
      decision: TrustedExecutionDecision.allowed,
      reason: 'Trusted execution requirements satisfied.',
    );
  }
}
