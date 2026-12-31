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

class CapabilityAccessResult {
  final CapabilityAccessDecision decision;
  final String explanation;

  const CapabilityAccessResult({
    required this.decision,
    required this.explanation,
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
    const denied = CapabilityAccessResult(
      decision: CapabilityAccessDecision.denied,
      explanation: 'Capability access denied.',
    );

    final cleanBusinessId = businessId.trim();

    if (cleanBusinessId.isEmpty ||
        actor.businessId.trim() != cleanBusinessId ||
        actorEvidence.expectedBusinessId.trim() != cleanBusinessId) {
      return denied;
    }

    // 1. Resolve authoritative capability metadata from the registry.
    final registered = TmgCapabilityRegistry.byId(capability.id);

    if (registered == null) {
      return denied;
    }

    // Never authorize using caller-supplied capability metadata.
    final authoritativeCapability = registered;

    // 2. Industry applicability.
    if (!authoritativeCapability.industries.contains(industry)) {
      return denied;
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
        return denied;
      }
    }

    // 4. Explicit business capability restrictions.
    if (enabledCapabilities != null &&
        !enabledCapabilities.contains(authoritativeCapability.id)) {
      return denied;
    }

    // 5. Subscription feature requirements.
    if (authoritativeCapability.requiredPlanFeatures.isNotEmpty) {
      if (activePlanFeatures == null ||
          !authoritativeCapability.requiredPlanFeatures.every(
            activePlanFeatures.contains,
          )) {
        return denied;
      }
    }

    // 6. Connectivity.
    if (!isOnline &&
        authoritativeCapability.requiresOnline &&
        !authoritativeCapability.supportsOfflineQueue) {
      return denied;
    }

    // 7. Actor trust.
    final trust = CapabilityActorTrustPolicy.evaluate(
      actor: actor,
      evidence: actorEvidence,
    );

    if (trust.isUnverified) {
      return denied;
    }

    // Restricted offline actors are not eligible for mutations.
    if (trust.isOfflineRestricted &&
        action == CapabilityEntitlementAction.executeMutation) {
      return denied;
    }

    // 8. Exact RBAC permissions.
    final rbac = CapabilityRbacAdapter.evaluateAll(
      requiredPermissions: authoritativeCapability.requiredPermissions,
      actor: actor,
      businessId: cleanBusinessId,
    );

    if (!rbac.allowed) {
      return CapabilityAccessResult(
        decision: rbac.decision.name == 'unsupported'
            ? CapabilityAccessDecision.unsupported
            : CapabilityAccessDecision.denied,
        explanation: rbac.explanation,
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
      );
    }

    // 10. Authorize the complete dependency graph.
    final dependencyResult = CapabilityDependencyPolicy.evaluate(
      capabilityId: authoritativeCapability.id,
      lookup: TmgCapabilityRegistry.byId,
      authorize: (dependency) {
        if (!dependency.industries.contains(industry)) {
          return false;
        }

        if (dependency.id.startsWith('operations.industry.')) {
          final module = dependency.id.replaceFirst('operations.industry.', '');

          if (!BosGovernanceGuard.isModuleAllowed(
            industry,
            module == 'services' ? 'service' : module,
            enableConnectionLoans: enableConnectionLoans,
          )) {
            return false;
          }
        }

        if (enabledCapabilities != null &&
            !enabledCapabilities.contains(dependency.id)) {
          return false;
        }

        if (dependency.requiredPlanFeatures.isNotEmpty &&
            (activePlanFeatures == null ||
                !dependency.requiredPlanFeatures.every(
                  activePlanFeatures.contains,
                ))) {
          return false;
        }

        if (!isOnline &&
            dependency.requiresOnline &&
            !dependency.supportsOfflineQueue) {
          return false;
        }

        final permissionResult = CapabilityRbacAdapter.evaluateAll(
          requiredPermissions: dependency.requiredPermissions,
          actor: actor,
          businessId: cleanBusinessId,
        );

        if (!permissionResult.allowed) {
          return false;
        }

        final entitlementResult = CapabilityEntitlementAdapter.evaluate(
          workspace: workspaceEntitlement,
          accessMode: accessMode,
          action: action,
        );

        if (!entitlementResult.allowed) {
          return false;
        }

        if (requireVerifiedImplementation) {
          const verifiedStatuses = {
            CapabilityVerificationStatus.testsPassing,
            CapabilityVerificationStatus.runtimeVerified,
            CapabilityVerificationStatus.productionVerified,
          };

          if (!verifiedStatuses.contains(dependency.verificationStatus)) {
            return false;
          }
        }

        return true;
      },
    );

    if (!dependencyResult.allowed) {
      return CapabilityAccessResult(
        decision: CapabilityAccessDecision.denied,
        explanation: dependencyResult.explanation,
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
        return denied;
      }
    }

    return const CapabilityAccessResult(
      decision: CapabilityAccessDecision.allowed,
      explanation: 'All configured capability access checks passed.',
    );
  }
}
