import 'tmg_capability_registry.dart';

enum CapabilityDependencyDecision { allowed, missing, denied, cyclic }

class CapabilityDependencyResult {
  final CapabilityDependencyDecision decision;
  final String explanation;

  const CapabilityDependencyResult({
    required this.decision,
    required this.explanation,
  });

  bool get allowed => decision == CapabilityDependencyDecision.allowed;
}

typedef CapabilityDependencyLookup = TmgCapabilityDefinition? Function(
  String capabilityId,
);

typedef CapabilityDependencyAuthorization = bool Function(
  TmgCapabilityDefinition capability,
);

/// Evaluates dependency graphs using authoritative lookup and
/// an explicit authorization callback.
///
/// The callback must evaluate the dependency against the same
/// actor, tenant, industry, subscription, and workspace context.
abstract final class CapabilityDependencyPolicy {
  static CapabilityDependencyResult evaluate({
    required String capabilityId,
    required CapabilityDependencyLookup lookup,
    required CapabilityDependencyAuthorization authorize,
  }) {
    final visited = <String>{};
    final activePath = <String>{};

    CapabilityDependencyResult visit(String id) {
      if (activePath.contains(id)) {
        return CapabilityDependencyResult(
          decision: CapabilityDependencyDecision.cyclic,
          explanation: 'Dependency cycle detected at $id.',
        );
      }

      if (visited.contains(id)) {
        return const CapabilityDependencyResult(
          decision: CapabilityDependencyDecision.allowed,
          explanation: 'Dependency already evaluated.',
        );
      }

      final capability = lookup(id);

      if (capability == null) {
        return CapabilityDependencyResult(
          decision: CapabilityDependencyDecision.missing,
          explanation: 'Missing dependency: $id.',
        );
      }

      if (!authorize(capability)) {
        return CapabilityDependencyResult(
          decision: CapabilityDependencyDecision.denied,
          explanation: 'Dependency authorization denied: $id.',
        );
      }

      activePath.add(id);

      for (final dependencyId in capability.dependencies) {
        final result = visit(dependencyId);

        if (!result.allowed) {
          return result;
        }
      }

      activePath.remove(id);
      visited.add(id);

      return const CapabilityDependencyResult(
        decision: CapabilityDependencyDecision.allowed,
        explanation: 'Dependency graph authorized.',
      );
    }

    return visit(capabilityId);
  }
}
