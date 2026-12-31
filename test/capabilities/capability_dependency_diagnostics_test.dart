import 'package:flutter_test/flutter_test.dart';

import 'package:tmg_app/core/capabilities/capability_dependency_policy.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';

void main() {
  group('Stage 05F-1G3F: Dependency Diagnostics', () {
    test('1. Missing dependency identifies exact capability', () {
      final result = CapabilityDependencyPolicy.evaluate(
        capabilityId: 'operations.assets.registry',
        lookup: (id) {
          if (id == 'operations.bos.workspace') {
            return null;
          }

          return TmgCapabilityRegistry.byId(id);
        },
        authorize: (_) => true,
      );

      expect(result.decision, CapabilityDependencyDecision.missing);

      expect(result.failedCapabilityId, 'operations.bos.workspace');

      expect(result.dependencyPath, [
        'operations.assets.registry',
        'operations.bos.workspace',
      ]);
    });

    test('2. Unauthorized dependency preserves reason', () {
      final result = CapabilityDependencyPolicy.evaluate(
        capabilityId: 'operations.assets.registry',
        lookup: TmgCapabilityRegistry.byId,
        authorizeDetailed: (capability) {
          if (capability.id == 'operations.bos.workspace') {
            return const CapabilityDependencyAuthorizationResult(
              allowed: false,
              reasonCode: 'permissionDenied',
            );
          }

          return const CapabilityDependencyAuthorizationResult(allowed: true);
        },
      );

      expect(result.decision, CapabilityDependencyDecision.denied);

      expect(result.failedCapabilityId, 'operations.bos.workspace');

      expect(result.authorizationReasonCode, 'permissionDenied');
    });

    test('3. Fully authorized dependency graph succeeds', () {
      final result = CapabilityDependencyPolicy.evaluate(
        capabilityId: 'operations.assets.registry',
        lookup: TmgCapabilityRegistry.byId,
        authorize: (_) => true,
      );

      expect(result.allowed, isTrue);
    });

    test('4. Missing authorization callback fails closed', () {
      final result = CapabilityDependencyPolicy.evaluate(
        capabilityId: 'operations.assets.registry',
        lookup: TmgCapabilityRegistry.byId,
      );

      expect(result.allowed, isFalse);

      expect(result.decision, CapabilityDependencyDecision.denied);
    });
  });
}
