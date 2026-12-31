import '../../features/ai_center/domain/document_permissions.dart';
import '../../services/firebase/firebase_auth_guard.dart';
import '../../services/offline/tmg_store.dart';
import '../../features/platform_v2/domain/platform_v2_models.dart';
import '../../services/security/tmg_workspace_authorization_service.dart';
import '../constants/business_types.dart';
import 'capability_actor_trust_policy.dart';

class TrustedCapabilityEvaluationContext {
  final String businessId;
  final BusinessType industry;
  final TmgUserContext actor;
  final CapabilityActorEvidence actorEvidence;
  final WorkspaceEntitlementDecision workspaceEntitlement;
  final bool isOnline;

  const TrustedCapabilityEvaluationContext({
    required this.businessId,
    required this.industry,
    required this.actor,
    required this.actorEvidence,
    required this.workspaceEntitlement,
    required this.isOnline,
  });
}

/// Resolves authoritative [CapabilityActorEvidence] and
/// [WorkspaceEntitlementDecision] directly from trusted authentication,
/// session, and workspace license services — never from caller-forged flags.
abstract final class CapabilityTrustedEvidenceProvider {
  static Future<TrustedCapabilityEvaluationContext> resolveFromStore(
    TmgStore store, {
    bool isOnline = true,
    String? expectedBranchId,
    DateTime? nowUtc,
  }) async {
    final business = store.activeBusiness;
    final cleanBusinessId = business.id.trim();
    final isDemo = business.isDemo;

    // 1. Attempt server-verified Firebase custom claims resolution when online.
    Map<String, dynamic>? verifiedClaims;
    if (isOnline && !isDemo) {
      verifiedClaims = await FirebaseAuthGuard.resolveVerifiedActorClaims(
        expectedBusinessId: cleanBusinessId,
      );
    }

    // 2. Build authoritative actor context.
    final TmgUserContext actor;
    final CapabilityActorEvidence evidence;

    if (verifiedClaims != null) {
      final uid = verifiedClaims['uid'] as String;
      final bizId = verifiedClaims['businessId'] as String;
      final role = verifiedClaims['role'] as String;
      final branchId = verifiedClaims['branchId'] as String;

      actor = TmgUserContext.verified(
        userId: uid,
        userName: store.loggedInUserName.trim().isNotEmpty
            ? store.loggedInUserName.trim()
            : (verifiedClaims['email']?.toString() ?? uid),
        roleCode: role,
        businessId: bizId,
        branchId: branchId,
        authenticatedUid: uid,
      );

      evidence = CapabilityActorEvidence(
        expectedBusinessId: cleanBusinessId,
        expectedBranchId: expectedBranchId,
        firebaseClaimsVerified: true,
        localSessionAuthenticated: true,
        sessionExpired: false,
        sessionRevoked:
            business.isBlocked ||
            business.lifecycleState == WorkspaceLifecycleState.suspended,
        isDemoWorkspace: isDemo,
        verifiedFirebaseUid: uid,
        verifiedFirebaseBusinessId: bizId,
        verifiedFirebaseRole: role,
        verifiedFirebaseBranchId: branchId,
      );
    } else {
      actor = TmgUserContext.fromStore(store);
      final hasLocalRole = (store.currentUserRole ?? '').trim().isNotEmpty;
      evidence = CapabilityActorEvidence(
        expectedBusinessId: cleanBusinessId,
        expectedBranchId: expectedBranchId,
        firebaseClaimsVerified: false,
        localSessionAuthenticated: hasLocalRole && actor.hasVerifiedIdentity,
        sessionExpired: hasLocalRole && !actor.hasVerifiedIdentity,
        sessionRevoked:
            business.isBlocked ||
            business.lifecycleState == WorkspaceLifecycleState.suspended,
        isDemoWorkspace: isDemo,
      );
    }

    // 3. Evaluate signed workspace license / entitlement state.
    final entitlement = TmgWorkspaceAuthorizationService.evaluateWorkspace(
      business,
      nowUtc: nowUtc,
      activeActorUid: actor.userId,
    );

    return TrustedCapabilityEvaluationContext(
      businessId: cleanBusinessId,
      industry: business.businessType,
      actor: actor,
      actorEvidence: evidence,
      workspaceEntitlement: entitlement,
      isOnline: isOnline,
    );
  }
}
