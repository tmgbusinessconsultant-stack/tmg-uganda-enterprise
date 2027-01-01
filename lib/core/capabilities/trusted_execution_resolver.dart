import 'package:flutter/foundation.dart';

import '../../services/firebase/firebase_auth_guard.dart';
import 'capability_actor_trust_policy.dart';
import 'trusted_execution_policy.dart';

typedef VerifiedActorClaimsLoader = Future<Map<String, dynamic>?> Function({
  String? expectedBusinessId,
});

abstract final class TrustedExecutionResolver {
  @visibleForTesting
  static VerifiedActorClaimsLoader? claimsResolverOverride;

  static bool get hasActiveTestOverride {
    var inDebugOrTest = false;
    assert(() {
      inDebugOrTest = claimsResolverOverride != null;
      return true;
    }());
    return inDebugOrTest;
  }

  /// Authoritative mapping from sensitive execution actions to server-issued
  /// permission claims. Callers cannot substitute weaker permissions.
  static String requiredPermissionFor(TrustedExecutionAction action) {
    return switch (action) {
      TrustedExecutionAction.documentCreate => 'documents.write',
      TrustedExecutionAction.documentEdit => 'documents.write',
      TrustedExecutionAction.documentApprove => 'documents.approve',
      TrustedExecutionAction.taskAssign => 'governance.tasks.assign',
      TrustedExecutionAction.taskComplete => 'governance.tasks.complete',
      TrustedExecutionAction.governanceApprove => 'governance.approve',
      TrustedExecutionAction.financialApprove => 'finance.approve',
      TrustedExecutionAction.payoutExecute => 'payout.execute',
    };
  }

  static Future<TrustedExecutionResult> authorize({
    required TrustedExecutionAction action,
    required String expectedActorUid,
    required String businessId,
    required String branchId,
  }) async {
    final cleanActorUid = expectedActorUid.trim();
    final cleanBusinessId = businessId.trim();
    final cleanBranchId = branchId.trim();

    if (cleanActorUid.isEmpty ||
        cleanBusinessId.isEmpty ||
        cleanBranchId.isEmpty) {
      return const TrustedExecutionResult(
        decision: TrustedExecutionDecision.denied,
        reason: 'Authorization actor or tenant scope is incomplete.',
      );
    }

    VerifiedActorClaimsLoader loader =
        FirebaseAuthGuard.resolveVerifiedActorClaims;
    assert(() {
      if (claimsResolverOverride != null) {
        loader = claimsResolverOverride!;
      }
      return true;
    }());

    final claims = await loader(expectedBusinessId: cleanBusinessId);

    if (claims == null) {
      return const TrustedExecutionResult(
        decision: TrustedExecutionDecision.denied,
        reason: 'Verified Firebase actor session required.',
      );
    }

    final claimUid = (claims['uid'] ?? '').toString().trim();
    if (claimUid.isEmpty || claimUid != cleanActorUid) {
      return const TrustedExecutionResult(
        decision: TrustedExecutionDecision.denied,
        reason: 'Authenticated actor UID does not match requested actor.',
      );
    }

    final claimBusinessId = (claims['businessId'] ?? '').toString().trim();
    final claimBranchId = (claims['branchId'] ?? '').toString().trim();
    final rawPermissions = claims['permissions'];

    if (rawPermissions is! List) {
      return const TrustedExecutionResult(
        decision: TrustedExecutionDecision.denied,
        reason: 'Trusted permission claims are unavailable.',
      );
    }

    final requiredPermission = requiredPermissionFor(action);
    final permissions = rawPermissions.whereType<String>().toSet();
    final tenantMatches = claimBusinessId == cleanBusinessId;
    final branchMatches =
        claimBranchId == 'ALL' || claimBranchId == cleanBranchId;
    final hasRequiredPermission = permissions.contains(requiredPermission);

    const onlineTrust = CapabilityActorTrustResult(
      level: CapabilityActorTrustLevel.onlineVerified,
      explanation: 'Firebase actor-session claims resolved.',
    );

    return TrustedExecutionPolicy.evaluate(
      action: action,
      actorTrust: onlineTrust,
      hasRequiredPermission: hasRequiredPermission,
      tenantMatches: tenantMatches,
      branchMatches: branchMatches,
      isOnline: true,
    );
  }
}
