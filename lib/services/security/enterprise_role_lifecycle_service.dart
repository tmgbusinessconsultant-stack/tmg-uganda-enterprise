import 'dart:convert';

import 'package:hive/hive.dart';

import '../offline/tmg_store.dart';
import '../platform_core/enterprise_tenant_health_and_routing.dart';
import 'audit_log_service.dart';
import 'enterprise_membership_service.dart';
import 'enterprise_rbac_engine.dart';

class EnterpriseEmployeeAssignmentRecord {
  final String recordId;
  final String businessId;
  final String workerId;
  final String workerName;
  final String branchId;
  final String department;
  final EnterpriseRole enterpriseRole;
  final String status; // ACTIVE | REVOKED
  final String assignedBy;
  final DateTime assignedAtUtc;
  final DateTime? revokedAtUtc;

  const EnterpriseEmployeeAssignmentRecord({
    required this.recordId,
    required this.businessId,
    required this.workerId,
    required this.workerName,
    required this.branchId,
    required this.department,
    required this.enterpriseRole,
    this.status = 'ACTIVE',
    required this.assignedBy,
    required this.assignedAtUtc,
    this.revokedAtUtc,
  });

  bool get isActive => status.trim().toUpperCase() == 'ACTIVE';

  Map<String, dynamic> toJson() => {
    'recordId': recordId,
    'businessId': businessId,
    'workerId': workerId,
    'workerName': workerName,
    'branchId': branchId,
    'department': department,
    'enterpriseRole': enterpriseRole.code,
    'status': status,
    'assignedBy': assignedBy,
    'assignedAtUtc': assignedAtUtc.toUtc().toIso8601String(),
    if (revokedAtUtc != null)
      'revokedAtUtc': revokedAtUtc!.toUtc().toIso8601String(),
  };

  static EnterpriseEmployeeAssignmentRecord? fromJson(
    Map<String, dynamic> map,
  ) {
    try {
      final recordId = (map['recordId'] ?? '').toString().trim();
      final businessId = (map['businessId'] ?? '').toString().trim();
      final workerId = (map['workerId'] ?? '').toString().trim();
      if (recordId.isEmpty || businessId.isEmpty || workerId.isEmpty) {
        return null;
      }
      return EnterpriseEmployeeAssignmentRecord(
        recordId: recordId,
        businessId: businessId,
        workerId: workerId,
        workerName: (map['workerName'] ?? '').toString().trim(),
        branchId: (map['branchId'] ?? '').toString().trim(),
        department: (map['department'] ?? 'Frontline Operations')
            .toString()
            .trim(),
        enterpriseRole: EnterpriseRole.fromCode(
          (map['enterpriseRole'] ?? 'WORKER').toString(),
        ),
        status: (map['status'] ?? 'ACTIVE').toString().trim().toUpperCase(),
        assignedBy: (map['assignedBy'] ?? '').toString().trim(),
        assignedAtUtc: DateTime.parse(map['assignedAtUtc'].toString()).toUtc(),
        revokedAtUtc: map['revokedAtUtc'] != null
            ? DateTime.parse(map['revokedAtUtc'].toString()).toUtc()
            : null,
      );
    } catch (_) {
      return null;
    }
  }
}

class EnterpriseRoleLifecycleService {
  static const String _boxName = 'tmg_employee_role_lifecycle_v1';
  static final Map<String, EnterpriseEmployeeAssignmentRecord> _memory = {};

  static const List<String> standardDepartments = [
    'Frontline Operations',
    'Branch Operations',
    'Human Resources',
    'Finance & Accounting',
    'Procurement & Supply Chain',
    'Document Control & Records',
    'Compliance & Risk',
    'Internal Audit',
  ];

  static const List<EnterpriseRole> assignableEmployeeRoles = [
    EnterpriseRole.workerCashier,
    EnterpriseRole.supervisor,
    EnterpriseRole.branchManager,
    EnterpriseRole.hrManager,
    EnterpriseRole.accountingManager,
    EnterpriseRole.procurementManager,
    EnterpriseRole.documentController,
    EnterpriseRole.complianceOfficer,
    EnterpriseRole.auditorReadOnly,
  ];

  static String _key(String businessId, String workerId) =>
      '${businessId.trim()}::${workerId.trim()}';

  static void resetForTesting() {
    _memory.clear();
  }

  static Future<void> hydrateFromDisk() async {
    final box = await _openBox();
    if (box == null) return;
    _memory.clear();
    for (final key in box.keys) {
      final raw = box.get(key);
      if (raw == null || raw.trim().isEmpty) continue;
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final rec = EnterpriseEmployeeAssignmentRecord.fromJson(decoded);
        if (rec != null) {
          _memory[key.toString()] = rec;
        }
      } catch (_) {}
    }
  }

  static Future<Box<String>?> _openBox() async {
    try {
      if (Hive.isBoxOpen(_boxName)) return Hive.box<String>(_boxName);
      return await Hive.openBox<String>(_boxName);
    } catch (_) {
      return null;
    }
  }

  static String defaultDepartmentForRole(EnterpriseRole role) {
    return switch (role) {
      EnterpriseRole.hrManager => 'Human Resources',
      EnterpriseRole.accountingManager => 'Finance & Accounting',
      EnterpriseRole.procurementManager => 'Procurement & Supply Chain',
      EnterpriseRole.documentController => 'Document Control & Records',
      EnterpriseRole.complianceOfficer => 'Compliance & Risk',
      EnterpriseRole.auditorReadOnly => 'Internal Audit',
      EnterpriseRole.branchManager => 'Branch Operations',
      EnterpriseRole.supervisor ||
      EnterpriseRole.workerCashier ||
      EnterpriseRole.externalPartner => 'Frontline Operations',
      EnterpriseRole.bossOwner || EnterpriseRole.systemAdmin => 'Executive',
    };
  }

  static String previewWorkplaceAndPermissions(
    String businessId,
    EnterpriseRole role,
  ) {
    final dest = RoleBasedLoginRouter.resolveForLogin(rawRoleCode: role.code);
    final permCount = EnterpriseRbacEngine.grantedPermissionsCount(
      businessId,
      role,
    );
    final modules = EnterpriseModule.values
        .where(
          (m) => EnterpriseRbacEngine.canPerform(
            businessId: businessId,
            role: role,
            module: m,
            action: PermissionAction.view,
          ),
        )
        .map((m) => m.label)
        .toList();
    return 'Workplace: ${dest.workspaceConfig.workspaceTitle} \u2022 $permCount permissions (${modules.join(', ')})';
  }

  static EnterpriseEmployeeAssignmentRecord? recordForWorker({
    required String businessId,
    required String workerId,
  }) {
    final k = _key(businessId, workerId);
    if (_memory.containsKey(k)) {
      return _memory[k];
    }
    if (Hive.isBoxOpen(_boxName)) {
      final raw = Hive.box<String>(_boxName).get(k);
      if (raw != null && raw.trim().isNotEmpty) {
        try {
          final parsed = EnterpriseEmployeeAssignmentRecord.fromJson(
            Map<String, dynamic>.from(jsonDecode(raw) as Map),
          );
          if (parsed != null) {
            _memory[k] = parsed;
            return parsed;
          }
        } catch (_) {}
      }
    }
    return null;
  }

  static Future<EnterpriseEmployeeAssignmentRecord?>
  assignEmployeeRoleAndDepartment({
    required TmgStore store,
    required String targetBusinessId,
    required String branchId,
    required String workerId,
    required String workerName,
    required String department,
    required EnterpriseRole role,
  }) async {
    final cleanBiz = targetBusinessId.trim();
    if (!store.isOwnerRole || store.activeBusiness.id.trim() != cleanBiz) {
      await AuditLogService.record(
        businessId: cleanBiz,
        actorName: store.loggedInUserName.trim(),
        actorRole: (store.currentUserRole ?? 'UNKNOWN').trim(),
        action: 'UNAUTHORIZED_ROLE_ASSIGNMENT_BLOCKED',
        details:
            'Blocked ${store.currentUserRole} from assigning ${role.code} to $workerName',
      );
      return null;
    }

    if (role == EnterpriseRole.bossOwner ||
        role == EnterpriseRole.systemAdmin) {
      return null;
    }

    final now = DateTime.now().toUtc();
    final record = EnterpriseEmployeeAssignmentRecord(
      recordId: 'ASG-${now.microsecondsSinceEpoch}',
      businessId: cleanBiz,
      workerId: workerId.trim(),
      workerName: workerName.trim(),
      branchId: branchId.trim(),
      department: department.trim().isEmpty
          ? defaultDepartmentForRole(role)
          : department.trim(),
      enterpriseRole: role,
      status: 'ACTIVE',
      assignedBy: store.loggedInUserName.trim().isEmpty
          ? 'Business Owner'
          : store.loggedInUserName.trim(),
      assignedAtUtc: now,
    );

    final k = _key(cleanBiz, workerId);
    _memory[k] = record;
    final box = await _openBox();
    await box?.put(k, jsonEncode(record.toJson()));

    await AuditLogService.record(
      businessId: cleanBiz,
      actorName: record.assignedBy,
      actorRole: 'BOSS',
      action: 'EMPLOYEE_ROLE_DEPARTMENT_ASSIGNED',
      details:
          'Assigned ${record.workerName} (${record.workerId}) to ${record.department} as ${role.label} (${role.code})',
    );

    return record;
  }

  static Future<bool> revokeEmployeeAssignmentAndSession({
    required TmgStore store,
    required String targetBusinessId,
    required String branchId,
    required String workerId,
    required String workerName,
  }) async {
    final cleanBiz = targetBusinessId.trim();
    if (!store.isOwnerRole || store.activeBusiness.id.trim() != cleanBiz) {
      await AuditLogService.record(
        businessId: cleanBiz,
        actorName: store.loggedInUserName.trim(),
        actorRole: (store.currentUserRole ?? 'UNKNOWN').trim(),
        action: 'UNAUTHORIZED_ROLE_REVOCATION_BLOCKED',
        details:
            'Blocked ${store.currentUserRole} from revoking access for $workerName',
      );
      return false;
    }

    final now = DateTime.now().toUtc();
    final existing = recordForWorker(businessId: cleanBiz, workerId: workerId);
    final revokedRecord = EnterpriseEmployeeAssignmentRecord(
      recordId: existing?.recordId ?? 'ASG-${now.microsecondsSinceEpoch}',
      businessId: cleanBiz,
      workerId: workerId.trim(),
      workerName: workerName.trim(),
      branchId: branchId.trim(),
      department: existing?.department ?? 'Frontline Operations',
      enterpriseRole: existing?.enterpriseRole ?? EnterpriseRole.workerCashier,
      status: 'REVOKED',
      assignedBy: existing?.assignedBy ?? store.loggedInUserName.trim(),
      assignedAtUtc: existing?.assignedAtUtc ?? now,
      revokedAtUtc: now,
    );

    final k = _key(cleanBiz, workerId);
    _memory[k] = revokedRecord;
    final box = await _openBox();
    await box?.put(k, jsonEncode(revokedRecord.toJson()));

    // Invalidate any cached server-signed authority envelope & bump revision floor
    await EnterpriseMembershipService.applyServerRevocationEvent(
      businessId: cleanBiz,
      targetUserId: workerId.trim(),
      newAuthorityRevision: 0,
      revokedByUserId: store.loggedInUserName.trim().isEmpty
          ? 'Business Owner'
          : store.loggedInUserName.trim(),
      revokedByRoleCode: 'BOSS',
      reason: 'Employee access revoked by Business Owner',
    );

    // Bump session generation & terminate active local session if targeted worker is signed in
    store.sessionGeneration++;
    if (store.activeWorkerId == workerId.trim()) {
      store.logout();
    }

    // Remove local PIN access immediately
    store.removeWorkerByBoss(branchId: branchId, workerId: workerId);
    return true;
  }
}
