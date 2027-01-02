import '../../features/ai_center/domain/document_permissions.dart';
import '../../services/security/enterprise_rbac_engine.dart';

import 'capability_permission_policy.dart';

class CapabilityRbacMapping {
  final EnterpriseModule module;
  final PermissionAction action;

  const CapabilityRbacMapping({required this.module, required this.action});
}

/// Conservative capability-to-enterprise-RBAC adapter.
///
/// This is a provisional UI availability policy, not a replacement
/// for domain authorization, tenant security rules, or backend checks.
abstract final class CapabilityRbacAdapter {
  static const Map<CapabilityPermission, CapabilityRbacMapping> mappings = {
    CapabilityPermission.salesRead: CapabilityRbacMapping(
      module: EnterpriseModule.posCommerce,
      action: PermissionAction.view,
    ),
    CapabilityPermission.salesWrite: CapabilityRbacMapping(
      module: EnterpriseModule.posCommerce,
      action: PermissionAction.create,
    ),
    CapabilityPermission.crmWrite: CapabilityRbacMapping(
      module: EnterpriseModule.crmPipeline,
      action: PermissionAction.create,
    ),
    CapabilityPermission.financeRead: CapabilityRbacMapping(
      module: EnterpriseModule.accountingGl,
      action: PermissionAction.view,
    ),
    CapabilityPermission.documentsRead: CapabilityRbacMapping(
      module: EnterpriseModule.documentCenter,
      action: PermissionAction.view,
    ),
  };

  static EnterpriseRole? resolveRole(String raw) {
    final normalized = raw.trim().toUpperCase();

    for (final role in EnterpriseRole.values) {
      if (role.code == normalized) {
        return role;
      }
    }

    return null;
  }

  static CapabilityPermissionResult evaluate({
    required CapabilityPermission permission,
    required TmgUserContext actor,
    required String businessId,
  }) {
    final expectedBusinessId = businessId.trim();

    if (expectedBusinessId.isEmpty ||
        actor.businessId.trim() != expectedBusinessId) {
      return const CapabilityPermissionResult(
        decision: CapabilityPermissionDecision.denied,
        explanation: 'Business scope mismatch.',
      );
    }

    if (!actor.hasVerifiedIdentity) {
      return const CapabilityPermissionResult(
        decision: CapabilityPermissionDecision.denied,
        explanation: 'Verified actor identity required.',
      );
    }

    final role = resolveRole(actor.roleCode);

    if (role == null) {
      return const CapabilityPermissionResult(
        decision: CapabilityPermissionDecision.denied,
        explanation: 'Unsupported enterprise role.',
      );
    }

    final mapping = mappings[permission];

    if (mapping == null) {
      return CapabilityPermissionResult(
        decision: CapabilityPermissionDecision.unsupported,
        explanation: 'No approved RBAC mapping for ${permission.code}.',
      );
    }

    final allowed = EnterpriseRbacEngine.canPerform(
      businessId: expectedBusinessId,
      role: role,
      module: mapping.module,
      action: mapping.action,
    );

    if (!allowed) {
      return CapabilityPermissionResult(
        decision: CapabilityPermissionDecision.denied,
        explanation: 'Enterprise RBAC denied ${permission.code}.',
      );
    }

    return CapabilityPermissionResult(
      decision: CapabilityPermissionDecision.allowed,
      explanation: 'Enterprise RBAC permits ${permission.code}.',
    );
  }

  static CapabilityPermissionResult evaluateAll({
    required Set<String> requiredPermissions,
    required TmgUserContext actor,
    required String businessId,
  }) {
    if (requiredPermissions.isEmpty) {
      return const CapabilityPermissionResult(
        decision: CapabilityPermissionDecision.denied,
        explanation: 'No explicit capability permission requirements supplied.',
      );
    }

    for (final code in requiredPermissions) {
      final permission = CapabilityPermission.fromCode(code);

      if (permission == null) {
        return CapabilityPermissionResult(
          decision: CapabilityPermissionDecision.unsupported,
          explanation: 'Unknown capability permission: $code.',
        );
      }

      final result = evaluate(
        permission: permission,
        actor: actor,
        businessId: businessId,
      );

      if (!result.allowed) {
        return result;
      }
    }

    return const CapabilityPermissionResult(
      decision: CapabilityPermissionDecision.allowed,
      explanation: 'All mapped capability permissions authorized.',
    );
  }
}
