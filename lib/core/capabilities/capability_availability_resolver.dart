import '../../features/ai_center/domain/document_permissions.dart';
import '../constants/bos_architecture.dart';
import '../constants/business_types.dart';
import 'tmg_capability_registry.dart';

enum CapabilityAvailabilityReason {
  available,
  notSupportedForIndustry,
  disabledByBusiness,
  subscriptionRequired,
  permissionDenied,
  dependencyUnavailable,
  unavailableOffline,
  implementationNotVerified,
}

class CapabilityAvailability {
  final bool available;
  final CapabilityAvailabilityReason reason;
  final String explanation;

  const CapabilityAvailability({
    required this.available,
    required this.reason,
    required this.explanation,
  });
}

/// Evaluates whether an active business and authenticated actor can use a
/// registered capability. Descriptive metadata only — backend security rules
/// and service-level authorization remain authoritative.
abstract final class CapabilityAvailabilityResolver {
  static CapabilityAvailability evaluate({
    required TmgCapabilityDefinition capability,
    required BusinessType industry,
    required TmgUserContext actor,
    Set<String> enabledCapabilities = const {},
    Set<String> activePlanFeatures = const {},
    bool isOnline = true,
    bool requireVerifiedImplementation = false,
    bool enableConnectionLoans = false,
  }) {
    // 1. Industry applicability check
    if (!capability.industries.contains(industry)) {
      return CapabilityAvailability(
        available: false,
        reason: CapabilityAvailabilityReason.notSupportedForIndustry,
        explanation:
            '${capability.name} is not enabled for ${industry.name} businesses.',
      );
    }

    // 2. Cross-sector module isolation check via BosGovernanceGuard
    final sectorPrefix = capability.id.startsWith('operations.industry.')
        ? capability.id.replaceFirst('operations.industry.', '')
        : null;
    if (sectorPrefix != null) {
      final normalizedModule = sectorPrefix == 'services'
          ? 'service'
          : sectorPrefix;
      if (!BosGovernanceGuard.isModuleAllowed(
        industry,
        normalizedModule,
        enableConnectionLoans: enableConnectionLoans,
      )) {
        return CapabilityAvailability(
          available: false,
          reason: CapabilityAvailabilityReason.notSupportedForIndustry,
          explanation:
              'Sector guard blocks $normalizedModule module for ${industry.name}.',
        );
      }
    }

    // 3. Explicit business-level disable check (when business specifies allowlist)
    if (enabledCapabilities.isNotEmpty &&
        !enabledCapabilities.contains(capability.id)) {
      return CapabilityAvailability(
        available: false,
        reason: CapabilityAvailabilityReason.disabledByBusiness,
        explanation:
            '${capability.name} is disabled in business feature settings.',
      );
    }

    // 4. Subscription entitlement check
    if (capability.requiredPlanFeatures.isNotEmpty &&
        !capability.requiredPlanFeatures.every(activePlanFeatures.contains)) {
      return CapabilityAvailability(
        available: false,
        reason: CapabilityAvailabilityReason.subscriptionRequired,
        explanation:
            'Subscription entitlement required: ${capability.requiredPlanFeatures.join(", ")}.',
      );
    }

    // 5. Verified actor identity & role authority check
    if (!actor.hasVerifiedIdentity) {
      return const CapabilityAvailability(
        available: false,
        reason: CapabilityAvailabilityReason.permissionDenied,
        explanation: 'Verified actor identity is required.',
      );
    }

    final normalizedRole = actor.roleCode.trim().toUpperCase();
    const privilegedRoles = {'ADMIN', 'BOSS', 'OWNER', 'MANAGER'};
    if (capability.requiredPermissions.isNotEmpty &&
        !privilegedRoles.contains(normalizedRole)) {
      final isReadOnly = capability.requiredPermissions.every(
        (p) => p.endsWith('.read'),
      );
      if (!isReadOnly) {
        return CapabilityAvailability(
          available: false,
          reason: CapabilityAvailabilityReason.permissionDenied,
          explanation:
              'Role $normalizedRole lacks required permissions (${capability.requiredPermissions.join(", ")}).',
        );
      }
    }

    // 6. Connectivity check
    if (!isOnline &&
        capability.requiresOnline &&
        !capability.supportsOfflineQueue) {
      return CapabilityAvailability(
        available: false,
        reason: CapabilityAvailabilityReason.unavailableOffline,
        explanation:
            '${capability.name} requires an active internet connection.',
      );
    }

    // 7. Dependency resolution check
    for (final depId in capability.dependencies) {
      final dep = TmgCapabilityRegistry.byId(depId);
      if (dep == null) {
        return CapabilityAvailability(
          available: false,
          reason: CapabilityAvailabilityReason.dependencyUnavailable,
          explanation: 'Missing required capability dependency: $depId.',
        );
      }
      final depResult = evaluate(
        capability: dep,
        industry: industry,
        actor: actor,
        enabledCapabilities: enabledCapabilities,
        activePlanFeatures: activePlanFeatures,
        isOnline: isOnline,
        requireVerifiedImplementation: requireVerifiedImplementation,
        enableConnectionLoans: enableConnectionLoans,
      );
      if (!depResult.available) {
        return CapabilityAvailability(
          available: false,
          reason: CapabilityAvailabilityReason.dependencyUnavailable,
          explanation:
              'Dependency ${dep.name} unavailable: ${depResult.explanation}',
        );
      }
    }

    // 8. Verification status gate (when strict certification mode is enabled)
    if (requireVerifiedImplementation) {
      const verifiedStatuses = {
        CapabilityVerificationStatus.testsPassing,
        CapabilityVerificationStatus.runtimeVerified,
        CapabilityVerificationStatus.productionVerified,
      };
      if (!verifiedStatuses.contains(capability.verificationStatus)) {
        return CapabilityAvailability(
          available: false,
          reason: CapabilityAvailabilityReason.implementationNotVerified,
          explanation:
              '${capability.name} is currently ${capability.verificationStatus.name} and awaiting verification evidence.',
        );
      }
    }

    return CapabilityAvailability(
      available: true,
      reason: CapabilityAvailabilityReason.available,
      explanation: '${capability.name} is available.',
    );
  }
}
