import 'dart:convert';

import 'package:hive/hive.dart';

import 'audit_log_service.dart';

enum EnterpriseRole {
  systemAdmin('SYSTEM_ADMIN', 'System Administrator'),
  bossOwner('BOSS', 'Owner / Executive Director'),
  branchManager('BRANCH_MANAGER', 'Branch Manager'),
  accountingManager('ACCOUNTING_MANAGER', 'Accounting Manager'),
  procurementManager('PROCUREMENT_MANAGER', 'Procurement Manager'),
  hrManager('HR_MANAGER', 'HR Manager'),
  complianceOfficer('COMPLIANCE_OFFICER', 'Compliance Officer'),
  documentController('DOCUMENT_CONTROLLER', 'Document Controller'),
  supervisor('SUPERVISOR', 'Shift Supervisor'),
  workerCashier('WORKER', 'Frontline Cashier / Staff'),
  auditorReadOnly('AUDITOR', 'Statutory Auditor (Read-Only)'),
  externalPartner('EXTERNAL_PARTNER', 'External Client / Supplier');

  final String code;
  final String label;
  const EnterpriseRole(this.code, this.label);

  static EnterpriseRole fromCode(String raw) {
    final norm = raw.trim().toUpperCase();
    return EnterpriseRole.values.firstWhere(
      (r) => r.code == norm || r.name.toUpperCase() == norm,
      orElse: () => EnterpriseRole.workerCashier,
    );
  }
}

enum EnterpriseModule {
  posCommerce('POS & Commerce'),
  accountingGl('Accounting & GL'),
  procurementGrn('Procurement & GRN'),
  hrWorkforce('HR & Workforce'),
  documentCenter('Document Center'),
  crmPipeline('CRM & Sales'),
  assetManagement('Asset Register'),
  governanceSecurity('Governance & Security');

  final String label;
  const EnterpriseModule(this.label);
}

enum PermissionAction {
  view('View'),
  create('Create'),
  approve('Approve'),
  delete('Delete'),
  export('Export'),
  admin('Admin');

  final String label;
  const PermissionAction(this.label);
}

class RbacAccessDeniedException implements Exception {
  final String message;
  const RbacAccessDeniedException(this.message);
  @override
  String toString() => 'RbacAccessDeniedException: $message';
}

/// Phase 11.1 (v3.81.0): Enterprise Role-Based Access Control (RBAC) & Permission Matrix Engine
class EnterpriseRbacEngine {
  static const String _boxName = 'enterprise_rbac_overrides_v1';
  static final Map<String, Map<String, bool>> _overridesByBusiness =
      <String, Map<String, bool>>{};

  static String _key(
    EnterpriseRole role,
    EnterpriseModule mod,
    PermissionAction act,
  ) => '${role.code}:${mod.name}:${act.name}';

  static Set<PermissionAction> defaultPermissionsFor(
    EnterpriseRole role,
    EnterpriseModule module,
  ) {
    switch (role) {
      case EnterpriseRole.systemAdmin:
      case EnterpriseRole.bossOwner:
        return Set<PermissionAction>.from(PermissionAction.values);

      case EnterpriseRole.auditorReadOnly:
        return {PermissionAction.view, PermissionAction.export};

      case EnterpriseRole.branchManager:
        if (module == EnterpriseModule.governanceSecurity) {
          return {PermissionAction.view, PermissionAction.export};
        }
        return {
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.approve,
          PermissionAction.export,
        };

      case EnterpriseRole.accountingManager:
        if (module == EnterpriseModule.accountingGl) {
          return {
            PermissionAction.view,
            PermissionAction.create,
            PermissionAction.approve,
            PermissionAction.export,
          };
        }
        return {PermissionAction.view, PermissionAction.export};

      case EnterpriseRole.procurementManager:
        if (module == EnterpriseModule.procurementGrn ||
            module == EnterpriseModule.assetManagement) {
          return {
            PermissionAction.view,
            PermissionAction.create,
            PermissionAction.approve,
            PermissionAction.export,
          };
        }
        return {PermissionAction.view};

      case EnterpriseRole.hrManager:
        if (module == EnterpriseModule.hrWorkforce) {
          return {
            PermissionAction.view,
            PermissionAction.create,
            PermissionAction.approve,
            PermissionAction.export,
          };
        }
        return {PermissionAction.view};

      case EnterpriseRole.complianceOfficer:
        if (module == EnterpriseModule.governanceSecurity ||
            module == EnterpriseModule.documentCenter) {
          return {
            PermissionAction.view,
            PermissionAction.create,
            PermissionAction.approve,
            PermissionAction.export,
          };
        }
        return {PermissionAction.view, PermissionAction.export};

      case EnterpriseRole.documentController:
        if (module == EnterpriseModule.documentCenter) {
          return {
            PermissionAction.view,
            PermissionAction.create,
            PermissionAction.export,
          };
        }
        return {PermissionAction.view};

      case EnterpriseRole.supervisor:
        if (module == EnterpriseModule.posCommerce ||
            module == EnterpriseModule.crmPipeline ||
            module == EnterpriseModule.hrWorkforce) {
          return {
            PermissionAction.view,
            PermissionAction.create,
            PermissionAction.approve,
          };
        }
        return {PermissionAction.view};

      case EnterpriseRole.workerCashier:
        if (module == EnterpriseModule.posCommerce ||
            module == EnterpriseModule.crmPipeline) {
          return {PermissionAction.view, PermissionAction.create};
        }
        if (module == EnterpriseModule.documentCenter ||
            module == EnterpriseModule.hrWorkforce) {
          return {PermissionAction.view};
        }
        return const <PermissionAction>{};

      case EnterpriseRole.externalPartner:
        if (module == EnterpriseModule.documentCenter) {
          return {PermissionAction.view, PermissionAction.approve};
        }
        return const <PermissionAction>{};
    }
  }

  static bool canPerform({
    required String businessId,
    required EnterpriseRole role,
    required EnterpriseModule module,
    required PermissionAction action,
  }) {
    final bizOverrides = _overridesByBusiness[businessId.trim()];
    final overrideVal = bizOverrides?[_key(role, module, action)];
    if (overrideVal != null) return overrideVal;
    return defaultPermissionsFor(role, module).contains(action);
  }

  static Future<void> enforceOrThrow({
    required String businessId,
    required String actorName,
    required EnterpriseRole role,
    required EnterpriseModule module,
    required PermissionAction action,
  }) async {
    final allowed = canPerform(
      businessId: businessId,
      role: role,
      module: module,
      action: action,
    );
    if (!allowed) {
      await AuditLogService.record(
        businessId: businessId,
        actorName: actorName,
        actorRole: role.code,
        action: 'RBAC_ACCESS_DENIED',
        details: '${role.label} denied ${action.label} on ${module.label}',
      );
      throw RbacAccessDeniedException(
        'Access denied: ${role.label} lacks ${action.label} permission on ${module.label}.',
      );
    }
  }

  static Future<void> setCustomOverride({
    required String businessId,
    required EnterpriseRole role,
    required EnterpriseModule module,
    required PermissionAction action,
    required bool allowed,
    required String updatedBy,
  }) async {
    final clean = businessId.trim();
    final map = _overridesByBusiness.putIfAbsent(clean, () => <String, bool>{});
    map[_key(role, module, action)] = allowed;

    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      await box.put(clean, jsonEncode(map));
    } catch (e) {
      // Safe offline/test fallback
    }

    await AuditLogService.record(
      businessId: clean,
      actorName: updatedBy,
      actorRole: 'BOSS',
      action: 'RBAC_OVERRIDE_UPDATED',
      details: '${role.label} -> ${module.label}.${action.name} = $allowed',
    );
  }

  static int grantedPermissionsCount(String businessId, EnterpriseRole role) {
    int count = 0;
    for (final m in EnterpriseModule.values) {
      for (final a in PermissionAction.values) {
        if (canPerform(
          businessId: businessId,
          role: role,
          module: m,
          action: a,
        )) {
          count++;
        }
      }
    }
    return count;
  }

  static void resetForTesting() {
    _overridesByBusiness.clear();
  }
}
