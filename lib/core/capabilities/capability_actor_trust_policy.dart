import '../../features/ai_center/domain/document_permissions.dart';
import 'capability_rbac_adapter.dart';

enum CapabilityActorTrustLevel { onlineVerified, offlineRestricted, unverified }

class CapabilityActorEvidence {
  final String expectedBusinessId;
  final String? expectedBranchId;

  /// These flags must come from trusted authentication/session services.
  /// Caller-supplied booleans are not independent proof of identity.
  final bool firebaseClaimsVerified;
  final bool localSessionAuthenticated;
  final bool sessionExpired;
  final bool sessionRevoked;
  final bool isDemoWorkspace;

  final String? verifiedFirebaseUid;
  final String? verifiedFirebaseBusinessId;
  final String? verifiedFirebaseRole;
  final String? verifiedFirebaseBranchId;

  const CapabilityActorEvidence({
    required this.expectedBusinessId,
    this.expectedBranchId,
    this.firebaseClaimsVerified = false,
    this.localSessionAuthenticated = false,
    this.sessionExpired = false,
    this.sessionRevoked = false,
    this.isDemoWorkspace = false,
    this.verifiedFirebaseUid,
    this.verifiedFirebaseBusinessId,
    this.verifiedFirebaseRole,
    this.verifiedFirebaseBranchId,
  });
}

class CapabilityActorTrustResult {
  final CapabilityActorTrustLevel level;
  final String explanation;

  const CapabilityActorTrustResult({
    required this.level,
    required this.explanation,
  });

  bool get isOnlineVerified =>
      level == CapabilityActorTrustLevel.onlineVerified;

  bool get isOfflineRestricted =>
      level == CapabilityActorTrustLevel.offlineRestricted;

  bool get isUnverified => level == CapabilityActorTrustLevel.unverified;
}

/// Evaluates actor trust using evidence established elsewhere.
///
/// This policy is deliberately separate from TmgUserContext.hasVerifiedIdentity
/// because local authorization leases do not independently prove
/// server-verified tenant membership.
abstract final class CapabilityActorTrustPolicy {
  static CapabilityActorTrustResult evaluate({
    required TmgUserContext actor,
    required CapabilityActorEvidence evidence,
  }) {
    const denied = CapabilityActorTrustResult(
      level: CapabilityActorTrustLevel.unverified,
      explanation: 'Actor trust requirements not satisfied.',
    );

    final expectedBusinessId = evidence.expectedBusinessId.trim();
    if (expectedBusinessId.isEmpty ||
        actor.businessId.trim() != expectedBusinessId) {
      return denied;
    }

    if (evidence.sessionExpired || evidence.sessionRevoked) {
      return denied;
    }

    if (CapabilityRbacAdapter.resolveRole(actor.roleCode) == null) {
      return denied;
    }

    if (evidence.isDemoWorkspace) {
      return denied;
    }

    final expectedBranch = evidence.expectedBranchId?.trim();

    if (expectedBranch != null &&
        expectedBranch.isNotEmpty &&
        expectedBranch != 'ALL' &&
        actor.branchId != expectedBranch) {
      return denied;
    }

    if (evidence.firebaseClaimsVerified) {
      final uid = (evidence.verifiedFirebaseUid ?? '').trim();
      final biz = (evidence.verifiedFirebaseBusinessId ?? '').trim();
      final role = (evidence.verifiedFirebaseRole ?? '').trim().toUpperCase();
      final branch = (evidence.verifiedFirebaseBranchId ?? '').trim();

      if (uid.isEmpty ||
          biz != expectedBusinessId ||
          role != actor.roleCode.trim().toUpperCase() ||
          branch.isEmpty ||
          actor.userId.trim() != uid) {
        return denied;
      }

      if (expectedBranch != null &&
          expectedBranch.isNotEmpty &&
          expectedBranch != 'ALL' &&
          branch != expectedBranch) {
        return denied;
      }

      return const CapabilityActorTrustResult(
        level: CapabilityActorTrustLevel.onlineVerified,
        explanation: 'Verified Firebase actor claims match the expected scope.',
      );
    }

    if (evidence.localSessionAuthenticated && actor.hasVerifiedIdentity) {
      return const CapabilityActorTrustResult(
        level: CapabilityActorTrustLevel.offlineRestricted,
        explanation:
            'Authenticated local session with restricted offline trust.',
      );
    }

    return denied;
  }
}
