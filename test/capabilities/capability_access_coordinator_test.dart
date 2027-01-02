import 'package:flutter_test/flutter_test.dart';

import 'package:tmg_app/core/capabilities/capability_access_coordinator.dart';
import 'package:tmg_app/core/capabilities/capability_actor_trust_policy.dart';
import 'package:tmg_app/core/capabilities/capability_entitlement_adapter.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

void main() {
  group('Stage 05F-1G3A: Registry Authority', () {
    const businessId = 'biz_coordinator_test';

    final actor = TmgUserContext.verified(
      userId: 'boss_uid',
      userName: 'Verified Boss',
      roleCode: 'BOSS',
      businessId: businessId,
    );

    const evidence = CapabilityActorEvidence(
      expectedBusinessId: businessId,
      firebaseClaimsVerified: true,
      verifiedFirebaseUid: 'boss_uid',
      verifiedFirebaseBusinessId: businessId,
      verifiedFirebaseRole: 'BOSS',
      verifiedFirebaseBranchId: 'ALL',
    );

    const entitlement = WorkspaceEntitlementDecision(
      status: WorkspaceLicenseStatus.active,
      canEnterWorkspace: true,
      canCreateTransactions: true,
      isReadOnlyMode: false,
    );

    test(
      '1. Forged capability metadata cannot remove required permissions',
      () {
        final registered = TmgCapabilityRegistry.byId(
          'operations.industry.water',
        )!;

        final forged = TmgCapabilityDefinition(
          id: registered.id,
          name: registered.name,
          description: registered.description,
          pillar: registered.pillar,
          primaryFamily: registered.primaryFamily,
          industries: {BusinessType.retail},
          routeKey: registered.routeKey,
          screenPath: registered.screenPath,
          requiredPermissions: const {},
        );

        final result = CapabilityAccessCoordinator.evaluate(
          capability: forged,
          industry: BusinessType.retail,
          actor: actor,
          actorEvidence: evidence,
          workspaceEntitlement: entitlement,
          businessId: businessId,
          accessMode: CapabilityAccessMode.mixed,
          action: CapabilityEntitlementAction.openWorkspace,
        );

        expect(result.allowed, isFalse);
      },
    );

    test('2. Unknown capability IDs are rejected', () {
      const unknown = TmgCapabilityDefinition(
        id: 'unknown.capability',
        name: 'Unknown',
        description: 'Unregistered capability',
        pillar: BosModule.operations,
        primaryFamily: 'F3',
        industries: {BusinessType.retail},
        routeKey: 'worker_pos',
        screenPath: 'lib/features/retail/worker_terminal_screen.dart',
      );

      final result = CapabilityAccessCoordinator.evaluate(
        capability: unknown,
        industry: BusinessType.retail,
        actor: actor,
        actorEvidence: evidence,
        workspaceEntitlement: entitlement,
        businessId: businessId,
        accessMode: CapabilityAccessMode.readOnly,
        action: CapabilityEntitlementAction.openWorkspace,
      );

      expect(result.allowed, isFalse);
    });
  });
}
