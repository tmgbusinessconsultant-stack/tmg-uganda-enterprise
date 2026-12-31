import '../../features/ai_center/domain/document_permissions.dart';
import '../../services/security/tmg_workspace_authorization_service.dart';

import '../constants/bos_architecture.dart';
import '../constants/business_types.dart';

import 'capability_actor_trust_policy.dart';
import 'capability_entitlement_adapter.dart';
import 'capability_dependency_policy.dart';
import 'capability_rbac_adapter.dart';
import 'tmg_capability_registry.dart';

enum CapabilityAccessDecision { allowed, denied, unsupported }

enum CapabilityAccessReason {
  allowed,
  unknownCapability,
  businessMismatch,
  industryDenied,
  sectorDenied,
  actorUnverified,
  offlineActorMutationDenied,
  permissionDenied,
  permissionUnsupported,
  entitlementDenied,
  subscriptionDenied,
  businessCapabilityDisabled,
  connectivityDenied,
  dependencyDenied,
  dependencyMissing,
  dependencyCycle,
  implementationUnverified,
}

class CapabilityAccessResult {
  final CapabilityAccessDecision decision;
  final String explanation;
  final CapabilityAccessReason reason;
  final String? failedCapabilityId;
  final String? failedDependencyId;

  const CapabilityAccessResult({
    required this.decision,
    required this.explanation,
    this.reason = CapabilityAccessReason.permissionDenied,
    this.failedCapabilityId,
    this.failedDependencyId,
  });

  bool get allowed => decision == CapabilityAccessDecision.allowed;
}

/// Combines independently evaluated capability security policies.
///
/// IMPORTANT:
/// This coordinator does not authenticate evidence providers.
/// It must not become a production authorization authority until
/// actor evidence and workspace entitlements come from trusted sources.
abstract final class CapabilityAccessCoordinator {
  static CapabilityAccessResult evaluate({
    required TmgCapabilityDefinition capability,
    required BusinessType industry,
    required TmgUserContext actor,
    required CapabilityActorEvidence actorEvidence,
    required WorkspaceEntitlementDecision workspaceEntitlement,
    required String businessId,
    required CapabilityAccessMode accessMode,
    required CapabilityEntitlementAction action,
    Set<String>? enabledCapabilities,
    Set<String>? activePlanFeatures,
    bool isOnline = true,
    bool requireVerifiedImplementation = false,
    bool enableConnectionLoans = false,
  }) {
    CapabilityAccessResult deny(
      CapabilityAccessReason reason, {
      String? failedCapabilityId,
      String? failedDependencyId,
    }) {
      return CapabilityAccessResult(
        decision: CapabilityAccessDecision.denied,
        explanation: 'Capability access denied.',
        reason: reason,
        failedCapabilityId: failedCapabilityId,
        failedDependencyId: failedDependencyId,
      );
    }

    final cleanBusinessId = businessId.trim();

    if (cleanBusinessId.isEmpty ||
        actor.businessId.trim() != cleanBusinessId ||
        actorEvidence.expectedBusinessId.trim() != cleanBusinessId) {
      return deny(CapabilityAccessReason.businessMismatch);
    }

    // 1. Resolve authoritative capability metadata from the registry.
    final registered = TmgCapabilityRegistry.byId(capability.id);

    if (registered == null) {
      return deny(CapabilityAccessReason.unknownCapability);
    }

    // Never authorize using caller-supplied capability metadata.
    final authoritativeCapability = registered;

    // 2. Industry applicability.
    if (!authoritativeCapability.industries.contains(industry)) {
      return deny(CapabilityAccessReason.industryDenied);
    }

    // 3. Sector isolation.
    if (authoritativeCapability.id.startsWith('operations.industry.')) {
      final module = authoritativeCapability.id.replaceFirst(
        'operations.industry.',
        '',
      );

      if (!BosGovernanceGuard.isModuleAllowed(
        industry,
        module == 'services' ? 'service' : module,
        enableConnectionLoans: enableConnectionLoans,
      )) {
        return deny(CapabilityAccessReason.sectorDenied);
      }
    }

    // 4. Explicit business capability restrictions.
    if (enabledCapabilities != null &&
        !enabledCapabilities.contains(authoritativeCapability.id)) {
      return deny(CapabilityAccessReason.businessCapabilityDisabled);
    }

    // 5. Subscription feature requirements.
    if (authoritativeCapability.requiredPlanFeatures.isNotEmpty) {
      if (activePlanFeatures == null ||
          !authoritativeCapability.requiredPlanFeatures.every(
            activePlanFeatures.contains,
          )) {
        return deny(CapabilityAccessReason.subscriptionDenied);
      }
    }

    // 6. Connectivity.
    if (!isOnline &&
        authoritativeCapability.requiresOnline &&
        !authoritativeCapability.supportsOfflineQueue) {
      return deny(CapabilityAccessReason.connectivityDenied);
    }

    // 7. Actor trust.
    final trust = CapabilityActorTrustPolicy.evaluate(
      actor: actor,
      evidence: actorEvidence,
    );

    if (trust.isUnverified) {
      return deny(CapabilityAccessReason.actorUnverified);
    }

    // Restricted offline actors are not eligible for mutations.
    if (trust.isOfflineRestricted &&
        action == CapabilityEntitlementAction.executeMutation) {
      return deny(CapabilityAccessReason.offlineActorMutationDenied);
    }

    // 8. Exact RBAC permissions.
    final rbac = CapabilityRbacAdapter.evaluateAll(
      requiredPermissions: authoritativeCapability.requiredPermissions,
      actor: actor,
      businessId: cleanBusinessId,
    );

    if (!rbac.allowed) {
      final unsupported = rbac.decision.name == 'unsupported';

      return CapabilityAccessResult(
        decision: unsupported
            ? CapabilityAccessDecision.unsupported
            : CapabilityAccessDecision.denied,
        explanation: rbac.explanation,
        reason: unsupported
            ? CapabilityAccessReason.permissionUnsupported
            : CapabilityAccessReason.permissionDenied,
        failedCapabilityId: authoritativeCapability.id,
      );
    }

    // 9. Workspace entitlement.
    final entitlement = CapabilityEntitlementAdapter.evaluate(
      workspace: workspaceEntitlement,
      accessMode: accessMode,
      action: action,
    );

    if (!entitlement.allowed) {
      return CapabilityAccessResult(
        decision: CapabilityAccessDecision.denied,
        explanation: entitlement.explanation,
        reason: CapabilityAccessReason.entitlementDenied,
        failedCapabilityId: authoritativeCapability.id,
      );
    }

    // 10. Authorize the complete dependency graph.
    final dependencyResult = CapabilityDependencyPolicy.evaluate(
      capabilityId: authoritativeCapability.id,
      lookup: TmgCapabilityRegistry.byId,
      authorizeDetailed: (dependency) {
        CapabilityDependencyAuthorizationResult reject(
          CapabilityAccessReason reason,
        ) {
          return CapabilityDependencyAuthorizationResult(
            allowed: false,
            reasonCode: reason.name,
          );
        }

        if (!dependency.industries.contains(industry)) {
          return reject(CapabilityAccessReason.industryDenied);
        }

        if (dependency.id.startsWith('operations.industry.')) {
          final module = dependency.id.replaceFirst('operations.industry.', '');

          if (!BosGovernanceGuard.isModuleAllowed(
            industry,
            module == 'services' ? 'service' : module,
            enableConnectionLoans: enableConnectionLoans,
          )) {
            return reject(CapabilityAccessReason.sectorDenied);
          }
        }

        if (enabledCapabilities != null &&
            !enabledCapabilities.contains(dependency.id)) {
          return reject(CapabilityAccessReason.businessCapabilityDisabled);
        }

        if (dependency.requiredPlanFeatures.isNotEmpty &&
            (activePlanFeatures == null ||
                !dependency.requiredPlanFeatures.every(
                  activePlanFeatures.contains,
                ))) {
          return reject(CapabilityAccessReason.subscriptionDenied);
        }

        if (!isOnline &&
            dependency.requiresOnline &&
            !dependency.supportsOfflineQueue) {
          return reject(CapabilityAccessReason.connectivityDenied);
        }

        if (trust.isOfflineRestricted &&
            action == CapabilityEntitlementAction.executeMutation) {
          return reject(CapabilityAccessReason.offlineActorMutationDenied);
        }

        final permissionResult = CapabilityRbacAdapter.evaluateAll(
          requiredPermissions: dependency.requiredPermissions,
          actor: actor,
          businessId: cleanBusinessId,
        );

        if (!permissionResult.allowed) {
          return reject(
            permissionResult.decision.name == 'unsupported'
                ? CapabilityAccessReason.permissionUnsupported
                : CapabilityAccessReason.permissionDenied,
          );
        }

        final entitlementResult = CapabilityEntitlementAdapter.evaluate(
          workspace: workspaceEntitlement,
          accessMode: accessMode,
          action: action,
        );

        if (!entitlementResult.allowed) {
          return reject(CapabilityAccessReason.entitlementDenied);
        }

        if (requireVerifiedImplementation) {
          const verifiedStatuses = {
            CapabilityVerificationStatus.testsPassing,
            CapabilityVerificationStatus.runtimeVerified,
            CapabilityVerificationStatus.productionVerified,
          };

          if (!verifiedStatuses.contains(dependency.verificationStatus)) {
            return reject(CapabilityAccessReason.implementationUnverified);
          }
        }

        return const CapabilityDependencyAuthorizationResult(allowed: true);
      },
    );

    if (!dependencyResult.allowed) {
      CapabilityAccessReason resolveDeniedDependencyReason(String? code) {
        if (code == null || code.trim().isEmpty) {
          return CapabilityAccessReason.dependencyDenied;
        }
        for (final value in CapabilityAccessReason.values) {
          if (value.name == code.trim()) {
            return value;
          }
        }
        return CapabilityAccessReason.dependencyDenied;
      }

      final dependencyReason = switch (dependencyResult.decision) {
        CapabilityDependencyDecision.missing =>
          CapabilityAccessReason.dependencyMissing,
        CapabilityDependencyDecision.cyclic =>
          CapabilityAccessReason.dependencyCycle,
        CapabilityDependencyDecision.denied => resolveDeniedDependencyReason(
          dependencyResult.authorizationReasonCode,
        ),
        CapabilityDependencyDecision.allowed =>
          CapabilityAccessReason.dependencyDenied,
      };

      final isUnsupported =
          dependencyReason == CapabilityAccessReason.permissionUnsupported;

      return CapabilityAccessResult(
        decision: isUnsupported
            ? CapabilityAccessDecision.unsupported
            : CapabilityAccessDecision.denied,
        explanation: dependencyResult.explanation,
        reason: dependencyReason,
        failedCapabilityId: authoritativeCapability.id,
        failedDependencyId: dependencyResult.failedCapabilityId,
      );
    }

    // 11. Optional strict implementation verification.
    if (requireVerifiedImplementation) {
      const verifiedStatuses = {
        CapabilityVerificationStatus.testsPassing,
        CapabilityVerificationStatus.runtimeVerified,
        CapabilityVerificationStatus.productionVerified,
      };

      if (!verifiedStatuses.contains(
        authoritativeCapability.verificationStatus,
      )) {
        return deny(CapabilityAccessReason.implementationUnverified);
      }
    }

    return const CapabilityAccessResult(
      decision: CapabilityAccessDecision.allowed,
      explanation: 'All configured capability access checks passed.',
      reason: CapabilityAccessReason.allowed,
    );
  }
}
