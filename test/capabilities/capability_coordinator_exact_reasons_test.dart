import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/capabilities/capability_access_coordinator.dart';
import 'package:tmg_app/core/capabilities/capability_actor_trust_policy.dart';
import 'package:tmg_app/core/capabilities/capability_dependency_policy.dart';
import 'package:tmg_app/core/capabilities/capability_entitlement_adapter.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

void main() {
  group('Stage 05F-1G3F-D3: Exact Authorization Reasons & Positive Path', () {
    const bizId = 'biz_exact_d3';
    final verifiedBoss = TmgUserContext.verified(
      userId: 'usr_boss_d3',
      userName: 'Director Amina',
      roleCode: 'BOSS',
      businessId: bizId,
    );

    const bossEvidence = CapabilityActorEvidence(
      expectedBusinessId: bizId,
      firebaseClaimsVerified: true,
      verifiedFirebaseUid: 'usr_boss_d3',
      verifiedFirebaseBusinessId: bizId,
      verifiedFirebaseRole: 'BOSS',
      verifiedFirebaseBranchId: 'ALL',
    );

    const activeEntitlement = WorkspaceEntitlementDecision(
      status: WorkspaceLicenseStatus.active,
      canEnterWorkspace: true,
      canCreateTransactions: true,
      isReadOnlyMode: false,
    );

    const expiredEntitlement = WorkspaceEntitlementDecision(
      status: WorkspaceLicenseStatus.expired,
      canEnterWorkspace: true,
      canCreateTransactions: false,
      isReadOnlyMode: true,
    );

    final docsVault = TmgCapabilityRegistry.byId('documents.vault.governance')!;
    final assetsCapability = TmgCapabilityRegistry.byId(
      'operations.assets.registry',
    )!;

    test(
      '1. Propagates exact unsupported permission reason on root capability',
      () {
        final result = CapabilityAccessCoordinator.evaluate(
          capability: assetsCapability,
          businessId: bizId,
          industry: BusinessType.retail,
          actor: verifiedBoss,
          actorEvidence: bossEvidence,
          workspaceEntitlement: activeEntitlement,
          accessMode: CapabilityAccessMode.transactional,
          action: CapabilityEntitlementAction.executeMutation,
          enabledCapabilities: const {
            'operations.assets.registry',
            'operations.bos.workspace',
          },
        );

        expect(result.allowed, isFalse);
        expect(result.decision, CapabilityAccessDecision.unsupported);
        expect(result.reason, CapabilityAccessReason.permissionUnsupported);
        expect(result.failedCapabilityId, 'operations.assets.registry');
      },
    );

    test('2. Propagates exact dependency authorizationReasonCode through CapabilityDependencyPolicy', () {
      final depResult = CapabilityDependencyPolicy.evaluate(
        capabilityId: 'operations.assets.registry',
        lookup: TmgCapabilityRegistry.byId,
        authorizeDetailed: (dep) {
          if (dep.id == 'operations.bos.workspace') {
            return CapabilityDependencyAuthorizationResult(
              allowed: false,
              reasonCode:
                  CapabilityAccessReason.businessCapabilityDisabled.name,
            );
          }
          return const CapabilityDependencyAuthorizationResult(allowed: true);
        },
      );

      expect(depResult.allowed, isFalse);
      expect(depResult.decision, CapabilityDependencyDecision.denied);
      expect(depResult.failedCapabilityId, 'operations.bos.workspace');
      expect(
        depResult.authorizationReasonCode,
        CapabilityAccessReason.businessCapabilityDisabled.name,
      );
    });

    test('3. Propagates entitlementDenied on expired workspace mutation', () {
      final result = CapabilityAccessCoordinator.evaluate(
        capability: docsVault,
        businessId: bizId,
        industry: BusinessType.retail,
        actor: verifiedBoss,
        actorEvidence: bossEvidence,
        workspaceEntitlement: expiredEntitlement,
        accessMode: CapabilityAccessMode.transactional,
        action: CapabilityEntitlementAction.executeMutation,
      );

      expect(result.allowed, isFalse);
      expect(result.decision, CapabilityAccessDecision.denied);
      expect(result.reason, CapabilityAccessReason.entitlementDenied);
    });

    test('4. Positive path: allows access when registered capability satisfies all gates', () {
      final result = CapabilityAccessCoordinator.evaluate(
        capability: docsVault,
        businessId: bizId,
        industry: BusinessType.retail,
        actor: verifiedBoss,
        actorEvidence: bossEvidence,
        workspaceEntitlement: activeEntitlement,
        accessMode: CapabilityAccessMode.transactional,
        action: CapabilityEntitlementAction.executeMutation,
        enabledCapabilities: const {'documents.vault.governance'},
        requireVerifiedImplementation: true,
      );

      expect(result.allowed, isTrue);
      expect(result.decision, CapabilityAccessDecision.allowed);
      expect(result.reason, CapabilityAccessReason.allowed);
      expect(result.failedDependencyId, isNull);
    });
  });
}
