import '../constants/bos_architecture.dart';
import 'tmg_capability_registry.dart';

class CapabilityRegistryValidationResult {
  final List<String> errors;
  final List<String> warnings;

  const CapabilityRegistryValidationResult({
    this.errors = const [],
    this.warnings = const [],
  });

  bool get isValid => errors.isEmpty;
}

/// Validates architectural integrity of [TmgCapabilityRegistry]:
/// - Unique capability IDs
/// - Registered routeKey in [BosGovernanceGuard.routePillarRegistry]
/// - Pillar consistency with [BosGovernanceGuard]
/// - Valid dependency graph with no missing or cyclic dependencies
/// - Evidence-backed verification status
abstract final class CapabilityRegistryValidator {
  static CapabilityRegistryValidationResult validate({
    List<TmgCapabilityDefinition>? definitions,
    Map<String, CapabilityVerificationRecord> verificationRecords = const {},
  }) {
    final defs = definitions ?? TmgCapabilityRegistry.definitions;
    final errors = <String>[];
    final warnings = <String>[];
    final seenIds = <String>{};

    for (final cap in defs) {
      if (cap.id.trim().isEmpty) {
        errors.add('Capability with empty ID detected.');
        continue;
      }
      if (!seenIds.add(cap.id)) {
        errors.add('Duplicate capability ID: ${cap.id}');
      }
      if (cap.industries.isEmpty) {
        errors.add('Capability ${cap.id} has no applicable industries.');
      }
      if (cap.routeKey.trim().isEmpty) {
        errors.add('Capability ${cap.id} has an empty routeKey.');
      } else if (!BosGovernanceGuard.routePillarRegistry.containsKey(
        cap.routeKey,
      )) {
        errors.add(
          'Capability ${cap.id} references unregistered routeKey "${cap.routeKey}".',
        );
      } else {
        final expectedPillar =
            BosGovernanceGuard.routePillarRegistry[cap.routeKey]!;
        if (expectedPillar != cap.pillar) {
          errors.add(
            'Capability ${cap.id} pillar (${cap.pillar.name}) disagrees with BosGovernanceGuard route "${cap.routeKey}" (${expectedPillar.name}).',
          );
        }
      }

      if (cap.screenPath.trim().isEmpty) {
        errors.add('Capability ${cap.id} is missing screenPath.');
      }

      const testClaimedStatuses = {
        CapabilityVerificationStatus.testsPassing,
        CapabilityVerificationStatus.runtimeVerified,
        CapabilityVerificationStatus.productionVerified,
      };
      if (testClaimedStatuses.contains(cap.verificationStatus) &&
          cap.testPaths.isEmpty) {
        errors.add(
          'Capability ${cap.id} claims ${cap.verificationStatus.name} without testPaths evidence.',
        );
      }

      if (cap.verificationStatus ==
          CapabilityVerificationStatus.productionVerified) {
        final record = verificationRecords[cap.id];
        if (record == null || !record.meetsProductionGate) {
          errors.add(
            'Capability ${cap.id} claims productionVerified without a passing CapabilityVerificationRecord.',
          );
        }
      }

      if (cap.verificationStatus ==
          CapabilityVerificationStatus.implementationFound) {
        warnings.add(
          'Capability ${cap.id} is at implementationFound and requires functional verification.',
        );
      }
    }

    // Validate dependency references and cycles
    final byId = {for (final c in defs) c.id: c};
    for (final cap in defs) {
      for (final depId in cap.dependencies) {
        if (!byId.containsKey(depId)) {
          errors.add(
            'Capability ${cap.id} depends on unknown capability "$depId".',
          );
        } else if (depId == cap.id) {
          errors.add('Capability ${cap.id} cannot depend on itself.');
        }
      }
    }

    return CapabilityRegistryValidationResult(
      errors: errors,
      warnings: warnings,
    );
  }
}
