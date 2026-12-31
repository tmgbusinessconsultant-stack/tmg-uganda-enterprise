import 'package:flutter_test/flutter_test.dart';

import 'package:tmg_app/core/capabilities/capability_dependency_policy.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/core/constants/business_types.dart';

void main() {
  group('Stage 05F-1G3C: Capability Dependency Security', () {
    TmgCapabilityDefinition cap(
      String id, {
      Set<String> dependencies = const {},
    }) {
      return TmgCapabilityDefinition(
        id: id,
        name: id,
        description: 'Dependency security test',
        pillar: BosModule.operations,
        primaryFamily: 'F3',
        industries: const {BusinessType.retail},
        routeKey: 'business_operations',
        screenPath:
            'lib/features/enterprise/bos_enterprise_workspace_screen.dart',
        dependencies: dependencies,
      );
    }

    CapabilityDependencyResult run(
      Map<String, TmgCapabilityDefinition> graph, {
      String root = 'root',
      Set<String> denied = const {},
    }) {
      return CapabilityDependencyPolicy.evaluate(
        capabilityId: root,
        lookup: (id) => graph[id],
        authorize: (capability) => !denied.contains(capability.id),
      );
    }

    test('1. Capability without dependencies is allowed', () {
      final result = run({'root': cap('root')});

      expect(result.allowed, isTrue);
    });

    test('2. Authorized dependency is allowed', () {
      final result = run({
        'root': cap('root', dependencies: {'child'}),
        'child': cap('child'),
      });

      expect(result.allowed, isTrue);
    });

    test('3. Missing dependency fails closed', () {
      final result = run({
        'root': cap('root', dependencies: {'missing'}),
      });

      expect(result.decision, CapabilityDependencyDecision.missing);
    });

    test('4. Unauthorized dependency is denied', () {
      final result = run(
        {
          'root': cap('root', dependencies: {'child'}),
          'child': cap('child'),
        },
        denied: {'child'},
      );

      expect(result.decision, CapabilityDependencyDecision.denied);
    });

    test('5. Self-dependency is detected as cyclic', () {
      final result = run({
        'root': cap('root', dependencies: {'root'}),
      });

      expect(result.decision, CapabilityDependencyDecision.cyclic);
    });

    test('6. Indirect dependency cycle is detected', () {
      final result = run({
        'root': cap('root', dependencies: {'a'}),
        'a': cap('a', dependencies: {'b'}),
        'b': cap('b', dependencies: {'root'}),
      });

      expect(result.decision, CapabilityDependencyDecision.cyclic);
    });

    test('7. Shared dependency graph is evaluated safely', () {
      final result = run({
        'root': cap('root', dependencies: {'a', 'b'}),
        'a': cap('a', dependencies: {'shared'}),
        'b': cap('b', dependencies: {'shared'}),
        'shared': cap('shared'),
      });

      expect(result.allowed, isTrue);
    });

    test('8. Nested unauthorized dependency is denied', () {
      final result = run(
        {
          'root': cap('root', dependencies: {'a'}),
          'a': cap('a', dependencies: {'b'}),
          'b': cap('b'),
        },
        denied: {'b'},
      );

      expect(result.decision, CapabilityDependencyDecision.denied);
    });
  });
}
