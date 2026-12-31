import 'package:flutter_test/flutter_test.dart';

import 'package:tmg_app/core/capabilities/capability_entitlement_adapter.dart';
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

void main() {
  group('Stage 05F-1F1: Capability Entitlement Adapter', () {
    const active = WorkspaceEntitlementDecision(
      status: WorkspaceLicenseStatus.active,
      canEnterWorkspace: true,
      canCreateTransactions: true,
      isReadOnlyMode: false,
    );

    const expired = WorkspaceEntitlementDecision(
      status: WorkspaceLicenseStatus.expired,
      canEnterWorkspace: true,
      canCreateTransactions: false,
      isReadOnlyMode: true,
      denialReason: 'Workspace license expired.',
    );

    const blocked = WorkspaceEntitlementDecision(
      status: WorkspaceLicenseStatus.suspended,
      canEnterWorkspace: false,
      canCreateTransactions: false,
      isReadOnlyMode: true,
    );

    test('1. Active workspace permits read-only entry', () {
      final result = CapabilityEntitlementAdapter.evaluate(
        workspace: active,
        accessMode: CapabilityAccessMode.readOnly,
        action: CapabilityEntitlementAction.openWorkspace,
      );

      expect(result.allowed, isTrue);
    });

    test('2. Active workspace permits transactional mutations', () {
      final result = CapabilityEntitlementAdapter.evaluate(
        workspace: active,
        accessMode: CapabilityAccessMode.transactional,
        action: CapabilityEntitlementAction.executeMutation,
      );

      expect(result.allowed, isTrue);
    });

    test('3. Expired workspace preserves read-only entry', () {
      final result = CapabilityEntitlementAdapter.evaluate(
        workspace: expired,
        accessMode: CapabilityAccessMode.mixed,
        action: CapabilityEntitlementAction.openWorkspace,
      );

      expect(result.allowed, isTrue);
    });

    test('4. Expired workspace blocks mutations', () {
      final result = CapabilityEntitlementAdapter.evaluate(
        workspace: expired,
        accessMode: CapabilityAccessMode.mixed,
        action: CapabilityEntitlementAction.executeMutation,
      );

      expect(result.allowed, isFalse);
    });

    test('5. Explicitly blocked workspace denies entry', () {
      final result = CapabilityEntitlementAdapter.evaluate(
        workspace: blocked,
        accessMode: CapabilityAccessMode.readOnly,
        action: CapabilityEntitlementAction.openWorkspace,
      );

      expect(result.allowed, isFalse);
    });

    test(
      '6. Read-only capabilities cannot mutate even with active license',
      () {
        final result = CapabilityEntitlementAdapter.evaluate(
          workspace: active,
          accessMode: CapabilityAccessMode.readOnly,
          action: CapabilityEntitlementAction.executeMutation,
        );

        expect(result.allowed, isFalse);
      },
    );

    test('7. Mixed capabilities can open but cannot mutate when read-only', () {
      final open = CapabilityEntitlementAdapter.evaluate(
        workspace: expired,
        accessMode: CapabilityAccessMode.mixed,
        action: CapabilityEntitlementAction.openWorkspace,
      );

      final mutate = CapabilityEntitlementAdapter.evaluate(
        workspace: expired,
        accessMode: CapabilityAccessMode.mixed,
        action: CapabilityEntitlementAction.executeMutation,
      );

      expect(open.allowed, isTrue);
      expect(mutate.allowed, isFalse);
    });
  });
}
