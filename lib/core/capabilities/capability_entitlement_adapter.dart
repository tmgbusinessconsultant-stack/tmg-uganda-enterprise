import '../../services/security/tmg_workspace_authorization_service.dart';

enum CapabilityAccessMode { readOnly, transactional, mixed }

enum CapabilityEntitlementAction { openWorkspace, executeMutation }

enum CapabilityEntitlementDecision { allowed, denied }

class CapabilityEntitlementResult {
  final CapabilityEntitlementDecision decision;
  final String explanation;

  const CapabilityEntitlementResult({
    required this.decision,
    required this.explanation,
  });

  bool get allowed => decision == CapabilityEntitlementDecision.allowed;
}

/// Interprets an already-evaluated workspace entitlement.
///
/// This adapter does not verify licenses, authenticate actors,
/// or grant domain-specific permissions.
abstract final class CapabilityEntitlementAdapter {
  static CapabilityEntitlementResult evaluate({
    required WorkspaceEntitlementDecision workspace,
    required CapabilityAccessMode accessMode,
    required CapabilityEntitlementAction action,
  }) {
    if (!workspace.canEnterWorkspace) {
      return const CapabilityEntitlementResult(
        decision: CapabilityEntitlementDecision.denied,
        explanation: 'Workspace entry is not permitted.',
      );
    }

    if (action == CapabilityEntitlementAction.openWorkspace) {
      return const CapabilityEntitlementResult(
        decision: CapabilityEntitlementDecision.allowed,
        explanation:
            'Workspace entry permitted by existing entitlement policy.',
      );
    }

    if (accessMode == CapabilityAccessMode.readOnly) {
      return const CapabilityEntitlementResult(
        decision: CapabilityEntitlementDecision.denied,
        explanation: 'Read-only capabilities cannot execute mutations.',
      );
    }

    if (!workspace.canCreateTransactions || workspace.isReadOnlyMode) {
      return CapabilityEntitlementResult(
        decision: CapabilityEntitlementDecision.denied,
        explanation: workspace.denialReason.isNotEmpty
            ? workspace.denialReason
            : 'Workspace is currently read-only.',
      );
    }

    return const CapabilityEntitlementResult(
      decision: CapabilityEntitlementDecision.allowed,
      explanation: 'Mutation permitted by workspace entitlement policy.',
    );
  }
}
