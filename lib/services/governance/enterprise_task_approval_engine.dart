import 'dart:convert';

import 'package:hive/hive.dart';

import '../../core/capabilities/trusted_execution_policy.dart';
import '../../core/capabilities/trusted_execution_resolver.dart';
import '../../features/ai_center/domain/document_permissions.dart';
import '../firebase/firebase_auth_guard.dart';
import '../../services/offline/tmg_store.dart';
import '../security/audit_log_service.dart';
import 'approval_workflow_engine.dart';

enum EnterpriseTaskStatus {
  open('OPEN'),
  inProgress('IN_PROGRESS'),
  escalated('ESCALATED'),
  completed('COMPLETED');

  final String code;
  const EnterpriseTaskStatus(this.code);

  static EnterpriseTaskStatus fromCode(String raw) {
    return EnterpriseTaskStatus.values.firstWhere(
      (e) => e.code == raw || e.name == raw,
      orElse: () => EnterpriseTaskStatus.open,
    );
  }
}

class EnterpriseGovernanceActor {
  final String userId;
  final String name;
  final String role;
  final String businessId;
  final String branchId;
  final TmgAuthorizationLease? authorizationLease;
  final String? authenticatedUid;

  const EnterpriseGovernanceActor({
    required this.userId,
    required this.name,
    required this.role,
    required this.businessId,
    this.branchId = 'MAIN',
    this.authorizationLease,
    this.authenticatedUid,
  });

  factory EnterpriseGovernanceActor.verified({
    required String userId,
    required String name,
    required String role,
    required String businessId,
    String branchId = 'MAIN',
    String? authenticatedUid,
  }) {
    final cleanUser = userId.trim();
    final cleanBiz = businessId.trim();
    final cleanRole = role.trim().toUpperCase();
    final cleanBranch = branchId.trim().isEmpty ? 'MAIN' : branchId.trim();
    return EnterpriseGovernanceActor(
      userId: cleanUser,
      name: name.trim(),
      role: cleanRole,
      businessId: cleanBiz,
      branchId: cleanBranch,
      authenticatedUid: authenticatedUid,
      authorizationLease:
          (cleanUser.isNotEmpty && cleanBiz.isNotEmpty && cleanRole.isNotEmpty)
          ? TmgAuthorizationLease.issue(
              userId: cleanUser,
              businessId: cleanBiz,
              branchId: cleanBranch,
              roleCode: cleanRole,
            )
          : null,
    );
  }

  factory EnterpriseGovernanceActor.fromStore(TmgStore store) {
    final ctx = TmgUserContext.fromStore(store);
    return EnterpriseGovernanceActor(
      userId: ctx.userId,
      name: ctx.userName,
      role: ctx.roleCode,
      businessId: ctx.businessId,
      branchId: ctx.branchId ?? 'MAIN',
      authorizationLease: ctx.authorizationLease,
      authenticatedUid: ctx.authenticatedUid,
    );
  }

  bool get isVerified {
    final ctx = TmgUserContext(
      userId: userId,
      userName: name,
      roleCode: normalizedRole,
      businessId: businessId,
      branchId: branchId,
      authenticatedUid: authenticatedUid,
      authorizationLease: authorizationLease,
    );
    return ctx.hasVerifiedIdentity;
  }

  String get normalizedRole => role.trim().toUpperCase();

  bool get isAutomationPrincipal => normalizedRole == 'SYSTEM_AUTOMATION';

  /// Strictly scoped automation principal: may assign automated workflow tasks
  /// within its bound tenant, but NEVER holds BOSS/ADMIN privileges or approval rights.
  factory EnterpriseGovernanceActor.systemAutomation({
    required String businessId,
    required String workflowId,
    required String initiatingActorName,
    String branchId = 'MAIN',
  }) {
    final cleanBiz = businessId.trim();
    final cleanWf = workflowId.trim().isEmpty
        ? 'workflow_auto'
        : workflowId.trim();
    final cleanBranch = branchId.trim().isEmpty ? 'MAIN' : branchId.trim();
    final cleanInitiator = initiatingActorName.trim().isEmpty
        ? 'Automation Engine'
        : initiatingActorName.trim();
    final lease = TmgAuthorizationLease.issue(
      userId: 'sys_${cleanBiz}_$cleanWf',
      businessId: cleanBiz,
      branchId: cleanBranch,
      roleCode: 'SYSTEM_AUTOMATION',
      ttl: const Duration(minutes: 15),
    );
    return EnterpriseGovernanceActor(
      userId: 'sys_${cleanBiz}_$cleanWf',
      name: cleanInitiator,
      role: 'SYSTEM_AUTOMATION',
      businessId: cleanBiz,
      branchId: cleanBranch,
      authorizationLease: lease,
    );
  }

  bool get canAssignTasks => const {
    'BOSS',
    'OWNER',
    'ADMIN',
    'MANAGER',
    'SUPERVISOR',
    'SYSTEM_AUTOMATION',
  }.contains(normalizedRole);

  bool get canApproveRequests =>
      !isAutomationPrincipal &&
      const {'BOSS', 'OWNER', 'ADMIN', 'MANAGER'}.contains(normalizedRole);
}

class EnterpriseTaskItem {
  final String id;
  final String businessId;
  final String branchId;
  final String title;
  final String assigneeName;
  final String assigneeRole; // WORKER | SUPERVISOR | BOSS
  final String priority; // HIGH | MEDIUM | LOW
  final DateTime dueAtUtc;
  EnterpriseTaskStatus status;
  int escalationLevel;
  String? escalatedToRole;
  final DateTime createdAtUtc;
  DateTime? completedAtUtc;

  EnterpriseTaskItem({
    required this.id,
    required this.businessId,
    this.branchId = 'MAIN',
    required this.title,
    required this.assigneeName,
    this.assigneeRole = 'WORKER',
    this.priority = 'MEDIUM',
    required this.dueAtUtc,
    this.status = EnterpriseTaskStatus.open,
    this.escalationLevel = 0,
    this.escalatedToRole,
    DateTime? createdAtUtc,
    this.completedAtUtc,
  }) : createdAtUtc = (createdAtUtc ?? DateTime.now()).toUtc();

  bool isOverdue([DateTime? nowOverride]) {
    if (status == EnterpriseTaskStatus.completed) return false;
    final now = (nowOverride ?? DateTime.now()).toUtc();
    return now.isAfter(dueAtUtc);
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'title': title,
    'assigneeName': assigneeName,
    'assigneeRole': assigneeRole,
    'priority': priority,
    'dueAtUtc': dueAtUtc.toIso8601String(),
    'status': status.code,
    'escalationLevel': escalationLevel,
    'escalatedToRole': escalatedToRole,
    'createdAtUtc': createdAtUtc.toIso8601String(),
    'completedAtUtc': completedAtUtc?.toIso8601String(),
  };

  factory EnterpriseTaskItem.fromMap(Map<String, dynamic> m) =>
      EnterpriseTaskItem(
        id: (m['id'] ?? '').toString(),
        businessId: (m['businessId'] ?? '').toString(),
        branchId: (m['branchId'] ?? 'MAIN').toString(),
        title: (m['title'] ?? '').toString(),
        assigneeName: (m['assigneeName'] ?? 'Staff').toString(),
        assigneeRole: (m['assigneeRole'] ?? 'WORKER').toString(),
        priority: (m['priority'] ?? 'MEDIUM').toString(),
        dueAtUtc:
            DateTime.tryParse((m['dueAtUtc'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc(),
        status: EnterpriseTaskStatus.fromCode(
          (m['status'] ?? 'OPEN').toString(),
        ),
        escalationLevel: (m['escalationLevel'] as num?)?.toInt() ?? 0,
        escalatedToRole: m['escalatedToRole']?.toString(),
        createdAtUtc:
            DateTime.tryParse((m['createdAtUtc'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc(),
        completedAtUtc: m['completedAtUtc'] != null
            ? DateTime.tryParse(m['completedAtUtc'].toString())?.toUtc()
            : null,
      );
}

class TaskApprovalWorkspaceSummary {
  final int openTasksCount;
  final int escalatedTasksCount;
  final int completedTasksCount;
  final int pendingApprovalsCount;

  const TaskApprovalWorkspaceSummary({
    required this.openTasksCount,
    required this.escalatedTasksCount,
    required this.completedTasksCount,
    required this.pendingApprovalsCount,
  });
}

/// Phase 10.2 + TMG-EP02 P0 Hardening: Enterprise Tasks, SLA Escalations & Approvals
class EnterpriseTaskApprovalEngine {
  static const String _boxName = 'enterprise_tasks_v1';
  static final List<EnterpriseTaskItem> _tasks = <EnterpriseTaskItem>[];

  static List<EnterpriseTaskItem> tasksForBusiness(String businessId) {
    final clean = businessId.trim();
    return _tasks.where((t) => t.businessId == clean).toList()
      ..sort((a, b) => a.dueAtUtc.compareTo(b.dueAtUtc));
  }

  static Future<void> _persist(String businessId) async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      final list = tasksForBusiness(businessId).map((t) => t.toMap()).toList();
      await box.put(businessId.trim(), jsonEncode(list));
    } catch (e) {
      // Safe offline/test fallback
    }
  }

  static Future<EnterpriseTaskItem> assignTask({
    required String businessId,
    String branchId = 'MAIN',
    required String title,
    required String assigneeName,
    String assigneeRole = 'WORKER',
    String priority = 'MEDIUM',
    required DateTime dueAtUtc,
    required String assignedBy,
    EnterpriseGovernanceActor? actor,
  }) async {
    final cleanBiz = businessId.trim();
    if (actor == null || !actor.isVerified) {
      throw StateError(
        'Task assignment denied: Missing or unverified governance actor.',
      );
    }
    final actorName = actor.name.trim();
    final actorRole = actor.normalizedRole;
    if (actor.businessId.trim() != cleanBiz) {
      throw StateError('Task assignment denied: Cross-tenant violation.');
    }
    if (!actor.canAssignTasks) {
      throw StateError(
        'Task assignment denied: Role $actorRole cannot assign enterprise tasks.',
      );
    }
    if (!actor.isAutomationPrincipal &&
        (FirebaseAuthGuard.isFirebaseReady ||
            TrustedExecutionResolver.hasActiveTestOverride)) {
      final trusted = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.taskAssign,
        expectedActorUid: actor.userId,
        businessId: cleanBiz,
        branchId: branchId.trim().isEmpty ? 'MAIN' : branchId.trim(),
      );
      if (!trusted.allowed) {
        throw StateError('Task assignment denied: ${trusted.reason}');
      }
    }

    final now = DateTime.now().toUtc();
    final task = EnterpriseTaskItem(
      id: 'TSK-${now.microsecondsSinceEpoch}',
      businessId: cleanBiz,
      branchId: branchId.trim(),
      title: title.trim(),
      assigneeName: assigneeName.trim(),
      assigneeRole: assigneeRole.trim().toUpperCase(),
      priority: priority.trim().toUpperCase(),
      dueAtUtc: dueAtUtc.toUtc(),
      createdAtUtc: now,
    );
    _tasks.insert(0, task);
    await AuditLogService.record(
      businessId: cleanBiz,
      actorName: '$actorName (${actor.userId})',
      actorRole: actorRole,
      action: 'TASK_ASSIGNED',
      details:
          'Assigned "${task.title}" to ${task.assigneeName} (${task.assigneeRole}) • Due ${task.dueAtUtc.toIso8601String()}',
    );
    await _persist(cleanBiz);
    return task;
  }

  static Future<EnterpriseTaskItem?> completeTask({
    required String businessId,
    required String taskId,
    required String completedBy,
    EnterpriseGovernanceActor? actor,
  }) async {
    final cleanBiz = businessId.trim();
    final idx = _tasks.indexWhere(
      (t) => t.businessId == cleanBiz && t.id == taskId,
    );
    if (idx < 0) return null;
    final task = _tasks[idx];

    if (actor == null || !actor.isVerified) {
      throw StateError(
        'Task completion denied: Missing or unverified governance actor.',
      );
    }
    final actorName = actor.name.trim();
    final actorRole = actor.normalizedRole;
    if (actor.businessId.trim() != cleanBiz) {
      throw StateError('Task completion denied: Cross-tenant violation.');
    }
    final isAssignee =
        task.assigneeName.trim().toLowerCase() == actorName.toLowerCase();
    if (actor.isAutomationPrincipal || (!actor.canAssignTasks && !isAssignee)) {
      throw StateError(
        'Task completion denied: $actorName ($actorRole) is neither assignee nor supervisor.',
      );
    }
    if (FirebaseAuthGuard.isFirebaseReady ||
        TrustedExecutionResolver.hasActiveTestOverride) {
      final trusted = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.taskComplete,
        expectedActorUid: actor.userId,
        businessId: cleanBiz,
        branchId: task.branchId.trim().isEmpty ? 'MAIN' : task.branchId.trim(),
      );
      if (!trusted.allowed) {
        throw StateError('Task completion denied: ${trusted.reason}');
      }
    }

    task.status = EnterpriseTaskStatus.completed;
    task.completedAtUtc = DateTime.now().toUtc();
    await AuditLogService.record(
      businessId: cleanBiz,
      actorName: '$actorName (${actor.userId})',
      actorRole: actorRole,
      action: 'TASK_COMPLETED',
      details: 'Completed task "${task.title}"',
    );
    await _persist(cleanBiz);
    return task;
  }

  /// Evaluates overdue tasks and auto-escalates WORKER -> SUPERVISOR -> BOSS.
  static Future<List<EnterpriseTaskItem>> runSlaEscalationCheck({
    required String businessId,
    DateTime? nowOverride,
  }) async {
    final now = (nowOverride ?? DateTime.now()).toUtc();
    final escalatedNow = <EnterpriseTaskItem>[];

    for (final task in tasksForBusiness(businessId)) {
      if (task.isOverdue(now) &&
          task.status != EnterpriseTaskStatus.escalated) {
        task.status = EnterpriseTaskStatus.escalated;
        task.escalationLevel += 1;
        task.escalatedToRole = task.assigneeRole == 'WORKER'
            ? 'SUPERVISOR'
            : 'BOSS';
        escalatedNow.add(task);

        await AuditLogService.record(
          businessId: businessId,
          actorName: 'SLA Escalation Engine',
          actorRole: 'SYSTEM',
          action: 'TASK_AUTO_ESCALATED',
          details:
              'Task "${task.title}" overdue -> escalated to ${task.escalatedToRole} (Level ${task.escalationLevel})',
        );
      }
    }

    if (escalatedNow.isNotEmpty) {
      await _persist(businessId);
    }
    return escalatedNow;
  }

  static List<GovernanceApprovalRequest> pendingApprovalsForBusiness(
    String businessId,
  ) {
    return ApprovalWorkflowEngine.requestsForBusiness(businessId)
        .whereType<GovernanceApprovalRequest>()
        .where((r) => r.status == ApprovalDecisionStatus.pending)
        .toList();
  }

  static Future<bool> decideApproval({
    required String businessId,
    required String requestId,
    required bool approve,
    required String decidedBy,
    String note = '',
    EnterpriseGovernanceActor? actor,
  }) async {
    final cleanBiz = businessId.trim();
    if (actor == null || !actor.isVerified) {
      return false;
    }
    final actorName = actor.name.trim();
    final actorRole = actor.normalizedRole;
    if (actor.businessId.trim() != cleanBiz) {
      return false;
    }
    if (!actor.canApproveRequests) {
      return false;
    }
    if (FirebaseAuthGuard.isFirebaseReady ||
        TrustedExecutionResolver.hasActiveTestOverride) {
      final trusted = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.governanceApprove,
        expectedActorUid: actor.userId,
        businessId: cleanBiz,
        branchId: 'MAIN',
      );
      if (!trusted.allowed) {
        return false;
      }
    }

    final all = ApprovalWorkflowEngine.requestsForBusiness(cleanBiz)
        .whereType<GovernanceApprovalRequest>();
    for (final req in all) {
      if (req.id == requestId) {
        // Prevent duplicate decisions
        if (req.status != ApprovalDecisionStatus.pending) {
          return false;
        }
        // Prevent self-approval
        if (req.requestedBy.trim().toLowerCase() == actorName.toLowerCase()) {
          return false;
        }
        // Enforce requiredRole if specified (BOSS/OWNER/ADMIN satisfy all executive gates)
        final reqRole = req.requiredRole.trim().toUpperCase();
        if (reqRole.isNotEmpty &&
            reqRole != actorRole &&
            !const {'BOSS', 'OWNER', 'ADMIN'}.contains(actorRole)) {
          return false;
        }

        req.status = approve
            ? ApprovalDecisionStatus.approved
            : ApprovalDecisionStatus.rejected;
        req.decidedBy = actorName;
        req.decisionNote = note;
        req.decidedAt = DateTime.now();
        await AuditLogService.record(
          businessId: cleanBiz,
          actorName: actorName,
          actorRole: actorRole,
          action: approve ? 'APPROVAL_GRANTED' : 'APPROVAL_REJECTED',
          details:
              '${approve ? "Approved" : "Rejected"} ${req.title} (${req.domain.name}) by $actorName ($actorRole)',
        );
        return true;
      }
    }
    return false;
  }

  static TaskApprovalWorkspaceSummary summarize(String businessId) {
    final list = tasksForBusiness(businessId);
    final open = list
        .where(
          (t) =>
              t.status == EnterpriseTaskStatus.open ||
              t.status == EnterpriseTaskStatus.inProgress,
        )
        .length;
    final esc = list
        .where((t) => t.status == EnterpriseTaskStatus.escalated)
        .length;
    final done = list
        .where((t) => t.status == EnterpriseTaskStatus.completed)
        .length;
    final pendingApprovals = pendingApprovalsForBusiness(businessId).length;
    return TaskApprovalWorkspaceSummary(
      openTasksCount: open,
      escalatedTasksCount: esc,
      completedTasksCount: done,
      pendingApprovalsCount: pendingApprovals,
    );
  }

  static void resetForTesting() {
    _tasks.clear();
  }
}
