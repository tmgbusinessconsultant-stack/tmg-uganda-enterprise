import '../../services/offline/tmg_store.dart';
import '../constants/bos_architecture.dart';
import 'capability_access_coordinator.dart';
import 'capability_entitlement_adapter.dart';
import 'capability_trusted_evidence_provider.dart';
import 'tmg_capability_registry.dart';

class CapabilityRouteAccessDecision {
  final String routeKey;
  final BosModule pillar;
  final bool allowed;
  final CapabilityAccessResult? capabilityResult;
  final String explanation;

  const CapabilityRouteAccessDecision({
    required this.routeKey,
    required this.pillar,
    required this.allowed,
    this.capabilityResult,
    required this.explanation,
  });
}

/// Evaluates navigation entry to registered BOS routes through the
/// Global Capability Registry and Trusted Evidence Provider.
abstract final class CapabilityNavigationGate {
  static Future<CapabilityRouteAccessDecision> evaluateRoute(
    TmgStore store, {
    required String routeKey,
    CapabilityAccessMode accessMode = CapabilityAccessMode.mixed,
    CapabilityEntitlementAction action =
        CapabilityEntitlementAction.openWorkspace,
    bool isOnline = true,
    Set<String>? enabledCapabilities,
    Set<String>? activePlanFeatures,
    bool requireVerifiedImplementation = false,
  }) async {
    final cleanRoute = routeKey.trim();
    if (!BosGovernanceGuard.routePillarRegistry.containsKey(cleanRoute)) {
      return CapabilityRouteAccessDecision(
        routeKey: cleanRoute,
        pillar: BosModule.operations,
        allowed: false,
        explanation: 'Unregistered route "$cleanRoute" denied by default.',
      );
    }

    final pillar = BosGovernanceGuard.pillarForRoute(cleanRoute);
    final matchingCaps = TmgCapabilityRegistry.definitions
        .where((c) => c.routeKey == cleanRoute)
        .toList(growable: false);

    if (matchingCaps.isEmpty) {
      return CapabilityRouteAccessDecision(
        routeKey: cleanRoute,
        pillar: pillar,
        allowed: false,
        explanation: 'No registered capability bound to route "$cleanRoute".',
      );
    }

    final ctx = await CapabilityTrustedEvidenceProvider.resolveFromStore(
      store,
      isOnline: isOnline,
    );

    CapabilityAccessResult? lastResult;
    for (final cap in matchingCaps) {
      final res = CapabilityAccessCoordinator.evaluate(
        capability: cap,
        businessId: ctx.businessId,
        industry: ctx.industry,
        actor: ctx.actor,
        actorEvidence: ctx.actorEvidence,
        workspaceEntitlement: ctx.workspaceEntitlement,
        accessMode: accessMode,
        action: action,
        enabledCapabilities: enabledCapabilities,
        activePlanFeatures: activePlanFeatures,
        isOnline: ctx.isOnline,
        requireVerifiedImplementation: requireVerifiedImplementation,
      );
      lastResult = res;
      if (res.allowed) {
        return CapabilityRouteAccessDecision(
          routeKey: cleanRoute,
          pillar: pillar,
          allowed: true,
          capabilityResult: res,
          explanation: res.explanation,
        );
      }
    }

    return CapabilityRouteAccessDecision(
      routeKey: cleanRoute,
      pillar: pillar,
      allowed: false,
      capabilityResult: lastResult,
      explanation: lastResult?.explanation ?? 'Route access denied.',
    );
  }
}
