import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/capabilities/capability_registry_validator.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/core/constants/business_types.dart';

void main() {
  group('Global Capability Registry v1.0 Schema & Integrity', () {
    test(
      '1. Registry validates with zero structural or route-pillar errors',
      () {
        final result = CapabilityRegistryValidator.validate();
        expect(result.errors, isEmpty);
        expect(result.isValid, isTrue);
      },
    );

    test('2. Every one of the 8 universal BOS pillars has at least one capability', () {
      for (final pillar in BosModule.values) {
        final caps = TmgCapabilityRegistry.forPillar(pillar);
        expect(
          caps,
          isNotEmpty,
          reason:
              'Expected at least one capability for BOS pillar ${pillar.name}',
        );
      }
    });

    test('3. Every one of the 13 BusinessType industries resolves applicable capabilities', () {
      for (final industry in BusinessType.values) {
        final caps = TmgCapabilityRegistry.forIndustry(industry);
        expect(
          caps,
          isNotEmpty,
          reason: 'Expected capabilities for industry ${industry.name}',
        );
      }
    });

    test('4. Rejects productionVerified claims lacking CapabilityVerificationRecord evidence', () {
      const unverifiedProd = TmgCapabilityDefinition(
        id: 'test.unverified.prod',
        name: 'Unverified Prod Feature',
        description: 'Should fail validation',
        pillar: BosModule.operations,
        primaryFamily: 'F3',
        industries: {BusinessType.retail},
        routeKey: 'worker_pos',
        screenPath: 'lib/features/retail/worker_terminal_screen.dart',
        verificationStatus: CapabilityVerificationStatus.productionVerified,
        testPaths: ['test/capabilities/capability_registry_test.dart'],
      );
      final res = CapabilityRegistryValidator.validate(
        definitions: const [unverifiedProd],
      );
      expect(res.isValid, isFalse);
      expect(
        res.errors.any((e) => e.contains('CapabilityVerificationRecord')),
        isTrue,
      );
    });
  });
}
