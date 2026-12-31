import 'tmg_capability_registry.dart';

enum CapabilityDependencyDecision { allowed, missing, denied, cyclic }

enum CapabilityDependencyFailureReason { none, missing, unauthorized, cyclic }

class CapabilityDependencyAuthorizationResult {
  final bool allowed;
  final String reasonCode;

  const CapabilityDependencyAuthorizationResult({
    required this.allowed,
    this.reasonCode = '',
  });
}

class CapabilityDependencyResult {
  final CapabilityDependencyDecision decision;
  final String explanation;

  final CapabilityDependencyFailureReason failureReason;
  final String? failedCapabilityId;
  final List<String> dependencyPath;
  final String? authorizationReasonCode;

  const CapabilityDependencyResult({
    required this.decision,
    required this.explanation,
    this.failureReason = CapabilityDependencyFailureReason.none,
    this.failedCapabilityId,
    this.dependencyPath = const [],
    this.authorizationReasonCode,
  });

  bool get allowed => decision == CapabilityDependencyDecision.allowed;
}

typedef CapabilityDependencyLookup = TmgCapabilityDefinition? Function(
  String capabilityId,
);

typedef CapabilityDependencyAuthorization = bool Function(
  TmgCapabilityDefinition capability,
);

typedef CapabilityDetailedDependencyAuthorization =
    CapabilityDependencyAuthorizationResult Function(
      TmgCapabilityDefinition capability,
    );

/// Authoritative capability dependency evaluation.
///
/// Security requirements:
/// - Missing dependencies fail closed.
/// - Unauthorized dependencies fail closed.
/// - Direct and indirect cycles are rejected.
/// - Failed dependency identity is preserved.
/// - Existing Boolean authorization callers remain supported.
abstract final class CapabilityDependencyPolicy {
  static CapabilityDependencyResult evaluate({
    required String capabilityId,
    required CapabilityDependencyLookup lookup,
    CapabilityDependencyAuthorization? authorize,
    CapabilityDetailedDependencyAuthorization? authorizeDetailed,
  }) {
    if (authorize == null && authorizeDetailed == null) {
      return const CapabilityDependencyResult(
        decision: CapabilityDependencyDecision.denied,
        explanation: 'Dependency authorization callback missing.',
        failureReason: CapabilityDependencyFailureReason.unauthorized,
      );
    }

    final visited = <String>{};
    final activePath = <String>[];

    CapabilityDependencyResult visit(String id) {
      if (activePath.contains(id)) {
        return CapabilityDependencyResult(
          decision: CapabilityDependencyDecision.cyclic,
          explanation: 'Dependency cycle detected.',
          failureReason: CapabilityDependencyFailureReason.cyclic,
          failedCapabilityId: id,
          dependencyPath: [...activePath, id],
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
          explanation: 'Required dependency is missing.',
          failureReason: CapabilityDependencyFailureReason.missing,
          failedCapabilityId: id,
          dependencyPath: [...activePath, id],
        );
      }

      final authorization = authorizeDetailed != null
          ? authorizeDetailed(capability)
          : CapabilityDependencyAuthorizationResult(
              allowed: authorize!(capability),
            );

      if (!authorization.allowed) {
        return CapabilityDependencyResult(
          decision: CapabilityDependencyDecision.denied,
          explanation: 'Dependency authorization denied.',
          failureReason: CapabilityDependencyFailureReason.unauthorized,
          failedCapabilityId: id,
          dependencyPath: [...activePath, id],
          authorizationReasonCode: authorization.reasonCode.isEmpty
              ? null
              : authorization.reasonCode,
        );
      }

      activePath.add(id);

      try {
        for (final dependencyId in capability.dependencies) {
          final result = visit(dependencyId);

          if (!result.allowed) {
            return result;
          }
        }

        visited.add(id);

        return const CapabilityDependencyResult(
          decision: CapabilityDependencyDecision.allowed,
          explanation: 'Dependency graph authorized.',
        );
      } finally {
        activePath.removeLast();
      }
    }

    return visit(capabilityId);
  }
}
