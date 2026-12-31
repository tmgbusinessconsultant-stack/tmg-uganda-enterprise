import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/capabilities/capability_access_coordinator.dart';
import 'package:tmg_app/core/capabilities/capability_actor_trust_policy.dart';
import 'package:tmg_app/core/capabilities/capability_entitlement_adapter.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

void main() {
  group('Stage 05F-1G3G: Offline Authorization & Lease Enforcement', () {
    const bizId = 'biz_offline_g3g';

    const activeEntitlement = WorkspaceEntitlementDecision(
      status: WorkspaceLicenseStatus.active,
      canEnterWorkspace: true,
      canCreateTransactions: true,
      isReadOnlyMode: false,
    );

    const offlineAuthenticatedEvidence = CapabilityActorEvidence(
      expectedBusinessId: bizId,
      firebaseClaimsVerified: false,
      localSessionAuthenticated: true,
    );

    final validOfflineBoss = TmgUserContext.verified(
      userId: 'usr_boss_offline',
      userName: 'Director Amina',
      roleCode: 'BOSS',
      businessId: bizId,
    );

    final docsVault = TmgCapabilityRegistry.byId('documents.vault.governance')!;
    final aiCopilot = TmgCapabilityRegistry.byId(
      'inspector_ai.copilot.diagnostics',
    )!;

    test('1. Authenticated offline actor with valid lease can open offline-capable workspace', () {
      final result = CapabilityAccessCoordinator.evaluate(
        capability: docsVault,
        businessId: bizId,
        industry: BusinessType.retail,
        actor: validOfflineBoss,
        actorEvidence: offlineAuthenticatedEvidence,
        workspaceEntitlement: activeEntitlement,
        accessMode: CapabilityAccessMode.mixed,
        action: CapabilityEntitlementAction.openWorkspace,
        isOnline: false,
      );

      expect(result.allowed, isTrue);
      expect(result.decision, CapabilityAccessDecision.allowed);
      expect(result.reason, CapabilityAccessReason.allowed);
    });

    test('2. Offline restricted actor is denied transactional mutations', () {
      final result = CapabilityAccessCoordinator.evaluate(
        capability: docsVault,
        businessId: bizId,
        industry: BusinessType.retail,
        actor: validOfflineBoss,
        actorEvidence: offlineAuthenticatedEvidence,
        workspaceEntitlement: activeEntitlement,
        accessMode: CapabilityAccessMode.transactional,
        action: CapabilityEntitlementAction.executeMutation,
        isOnline: false,
      );

      expect(result.allowed, isFalse);
      expect(result.decision, CapabilityAccessDecision.denied);
      expect(result.reason, CapabilityAccessReason.offlineActorMutationDenied);
    });

    test(
      '3. Expired offline authorization lease fails closed as actorUnverified',
      () {
        final expiredBoss = TmgUserContext.verified(
          userId: 'usr_boss_expired',
          userName: 'Director Amina',
          roleCode: 'BOSS',
          businessId: bizId,
          leaseTtl: const Duration(seconds: -10),
        );

        final result = CapabilityAccessCoordinator.evaluate(
          capability: docsVault,
          businessId: bizId,
          industry: BusinessType.retail,
          actor: expiredBoss,
          actorEvidence: offlineAuthenticatedEvidence,
          workspaceEntitlement: activeEntitlement,
          accessMode: CapabilityAccessMode.readOnly,
          action: CapabilityEntitlementAction.openWorkspace,
          isOnline: false,
        );

        expect(result.allowed, isFalse);
        expect(result.decision, CapabilityAccessDecision.denied);
        expect(result.reason, CapabilityAccessReason.actorUnverified);
      },
    );

    test('4. Unauthenticated local session is denied even with valid-looking lease', () {
      const unauthenticatedEvidence = CapabilityActorEvidence(
        expectedBusinessId: bizId,
        firebaseClaimsVerified: false,
        localSessionAuthenticated: false,
      );

      final result = CapabilityAccessCoordinator.evaluate(
        capability: docsVault,
        businessId: bizId,
        industry: BusinessType.retail,
        actor: validOfflineBoss,
        actorEvidence: unauthenticatedEvidence,
        workspaceEntitlement: activeEntitlement,
        accessMode: CapabilityAccessMode.readOnly,
        action: CapabilityEntitlementAction.openWorkspace,
        isOnline: false,
      );

      expect(result.allowed, isFalse);
      expect(result.decision, CapabilityAccessDecision.denied);
      expect(result.reason, CapabilityAccessReason.actorUnverified);
    });

    test('5. Online-only capability is denied offline even for verified Firebase claims', () {
      const onlineClaimsEvidence = CapabilityActorEvidence(
        expectedBusinessId: bizId,
        firebaseClaimsVerified: true,
        verifiedFirebaseUid: 'usr_boss_offline',
        verifiedFirebaseBusinessId: bizId,
        verifiedFirebaseRole: 'BOSS',
        verifiedFirebaseBranchId: 'ALL',
      );

      final result = CapabilityAccessCoordinator.evaluate(
        capability: aiCopilot,
        businessId: bizId,
        industry: BusinessType.retail,
        actor: validOfflineBoss,
        actorEvidence: onlineClaimsEvidence,
        workspaceEntitlement: activeEntitlement,
        accessMode: CapabilityAccessMode.readOnly,
        action: CapabilityEntitlementAction.openWorkspace,
        isOnline: false,
      );

      expect(result.allowed, isFalse);
      expect(result.decision, CapabilityAccessDecision.denied);
      expect(result.reason, CapabilityAccessReason.connectivityDenied);
    });
  });
}
