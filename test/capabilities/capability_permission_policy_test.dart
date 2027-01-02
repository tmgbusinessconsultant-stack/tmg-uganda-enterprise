import 'package:flutter_test/flutter_test.dart';

import 'package:tmg_app/core/capabilities/capability_permission_policy.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';

void main() {
  group('Stage 05F-1B: Typed Capability Permission Policy', () {
    test('1. All 22 registered permission identifiers are recognized', () {
      final registeredCodes = TmgCapabilityRegistry.definitions
          .expand((capability) => capability.requiredPermissions)
          .toSet();

      expect(registeredCodes.length, 22);

      for (final code in registeredCodes) {
        final permission = CapabilityPermission.fromCode(code);

        expect(
          permission,
          isNotNull,
          reason: 'Unrecognized registered permission: $code',
        );

        expect(permission!.code, code);
      }
    });

    test('2. Typed vocabulary exactly matches registry permissions', () {
      final registeredCodes = TmgCapabilityRegistry.definitions
          .expand((capability) => capability.requiredPermissions)
          .toSet();

      final typedCodes = CapabilityPermission.values
          .map((permission) => permission.code)
          .toSet();

      expect(typedCodes, registeredCodes);
      expect(typedCodes.length, CapabilityPermission.values.length);
    });

    test('3. Unknown permission identifiers are rejected', () {
      expect(CapabilityPermission.fromCode('unknown.permission'), isNull);
      expect(CapabilityPermission.fromCode(''), isNull);
      expect(CapabilityPermission.fromCode('admin.everything'), isNull);
    });

    test('4. Permission parser normalizes whitespace and case', () {
      expect(
        CapabilityPermission.fromCode(' SALES.READ '),
        CapabilityPermission.salesRead,
      );
    });

    test('5. Recognized permissions never imply authorization', () {
      for (final capability in TmgCapabilityRegistry.definitions) {
        final result = CapabilityPermissionPolicy.validateVocabulary(
          capability,
        );

        expect(
          result.allowed,
          isFalse,
          reason: '${capability.id} must not receive implicit access',
        );

        expect(result.decision, CapabilityPermissionDecision.denied);
      }
    });

    test('6. Unsupported permission fails closed', () {
      final existing = TmgCapabilityRegistry.definitions.first;

      final unsupported = TmgCapabilityDefinition(
        id: 'test.unsupported.permission',
        name: 'Unsupported Permission',
        description: 'Security regression test',
        pillar: existing.pillar,
        primaryFamily: existing.primaryFamily,
        industries: existing.industries,
        routeKey: existing.routeKey,
        screenPath: existing.screenPath,
        requiredPermissions: const {'admin.everything'},
      );

      final result = CapabilityPermissionPolicy.validateVocabulary(unsupported);

      expect(result.decision, CapabilityPermissionDecision.unsupported);

      expect(result.allowed, isFalse);
    });
  });
}
