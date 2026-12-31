import 'package:flutter_test/flutter_test.dart';

import 'package:tmg_app/core/capabilities/capability_access_coordinator.dart';
import 'package:tmg_app/core/capabilities/capability_actor_trust_policy.dart';
import 'package:tmg_app/core/capabilities/capability_entitlement_adapter.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

void main() {
  group('Stage 05F-1G3E: Coordinator Dependency Integration', () {
    const businessId = 'biz_dependency_integration';

    late TmgUserContext actor;

    const evidence = CapabilityActorEvidence(
      expectedBusinessId: businessId,
      firebaseClaimsVerified: true,
      verifiedFirebaseUid: 'boss_dependency_uid',
      verifiedFirebaseBusinessId: businessId,
      verifiedFirebaseRole: 'BOSS',
      verifiedFirebaseBranchId: 'ALL',
    );

    const activeEntitlement = WorkspaceEntitlementDecision(
      status: WorkspaceLicenseStatus.active,
      canEnterWorkspace: true,
      canCreateTransactions: true,
      isReadOnlyMode: false,
    );

    setUp(() {
      actor = TmgUserContext.verified(
        userId: 'boss_dependency_uid',
        userName: 'Dependency Test Boss',
        roleCode: 'BOSS',
        businessId: businessId,
      );
    });

    CapabilityAccessResult evaluate(
      String capabilityId, {
      BusinessType industry = BusinessType.retail,
      Set<String>? enabledCapabilities,
      Set<String>? activePlanFeatures,
      bool isOnline = true,
      bool strict = false,
    }) {
      final capability = TmgCapabilityRegistry.byId(capabilityId)!;

      return CapabilityAccessCoordinator.evaluate(
        capability: capability,
        industry: industry,
        actor: actor,
        actorEvidence: evidence,
        workspaceEntitlement: activeEntitlement,
        businessId: businessId,
        accessMode: CapabilityAccessMode.mixed,
        action: CapabilityEntitlementAction.openWorkspace,
        enabledCapabilities: enabledCapabilities,
        activePlanFeatures: activePlanFeatures,
        isOnline: isOnline,
        requireVerifiedImplementation: strict,
      );
    }

    test('1. Existing registered dependency graph is evaluated', () {
      final result = evaluate('operations.assets.registry');

      expect(result.allowed, isFalse);
      expect(result.decision, isNot(CapabilityAccessDecision.allowed));
    });

    test('2. Disabled root capability is denied', () {
      final result = evaluate(
        'operations.assets.registry',
        enabledCapabilities: {'operations.bos.workspace'},
      );

      expect(result.allowed, isFalse);
    });

    test('3. Disabled dependency is denied', () {
      final result = evaluate(
        'operations.assets.registry',
        enabledCapabilities: {'operations.assets.registry'},
      );

      expect(result.allowed, isFalse);
    });

    test('4. Industry mismatch denies dependent capability', () {
      final result = evaluate(
        'operations.assets.registry',
        industry: BusinessType.water,
        enabledCapabilities: {
          'operations.assets.registry',
          'operations.bos.workspace',
        },
      );

      expect(result.allowed, isFalse);
    });

    test('5. Strict verification rejects unverified dependencies', () {
      final result = evaluate(
        'operations.industry.water',
        industry: BusinessType.water,
        strict: true,
      );

      expect(result.allowed, isFalse);
    });

    test('6. Online-required capability is denied offline', () {
      final result = evaluate(
        'inspector_ai.copilot.diagnostics',
        isOnline: false,
      );

      expect(result.allowed, isFalse);
    });

    test('7. Empty business allowlist denies all capabilities', () {
      final result = evaluate(
        'operations.assets.registry',
        enabledCapabilities: {},
      );

      expect(result.allowed, isFalse);
    });

    test('8. Unknown capability cannot be evaluated as authorized', () {
      final unknown = TmgCapabilityRegistry.byId(
        'unknown.dependency.capability',
      );

      expect(unknown, isNull);
    });
  });
}
