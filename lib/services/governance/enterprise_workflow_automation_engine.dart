import '../../features/ai_center/domain/document_permissions.dart';
import '../../features/ai_center/services/enterprise_document_center_service.dart';
import '../security/audit_log_service.dart';
import 'approval_workflow_engine.dart';
import 'enterprise_task_approval_engine.dart';

enum WorkflowTriggerType {
  lowStockAlert('LOW_STOCK', 'Low Stock Alert → Auto Restock Task'),
  leaveSubmitted(
    'LEAVE_SUBMITTED',
    'New Leave Request → Manager Approval Task',
  ),
  poAboveThreshold('PO_THRESHOLD', 'PO Above Threshold → Director Approval'),
  documentRevised('DOC_REVISED', 'Document Revision → Approver Review Task'),
  branchCreated(
    'BRANCH_CREATED',
    'New Branch Created → Generate Compliance Pack',
  );

  final String code;
  final String label;
  const WorkflowTriggerType(this.code, this.label);
}

class WorkflowExecutionRecord {
  final String id;
  final String businessId;
  final WorkflowTriggerType trigger;
  final String summary;
  final DateTime executedAtUtc;

  const WorkflowExecutionRecord({
    required this.id,
    required this.businessId,
    required this.trigger,
    required this.summary,
    required this.executedAtUtc,
  });
}

/// Phase 10.6 / v3.76.0: Cross-Module Enterprise Workflow Automation Engine
class EnterpriseWorkflowAutomationEngine {
  static final Map<WorkflowTriggerType, bool> _enabledRules = {
    for (final t in WorkflowTriggerType.values) t: true,
  };
  static final List<WorkflowExecutionRecord> _executions =
      <WorkflowExecutionRecord>[];

  static bool isRuleEnabled(WorkflowTriggerType trigger) =>
      _enabledRules[trigger] ?? true;

  static void setRuleEnabled(WorkflowTriggerType trigger, bool enabled) {
    _enabledRules[trigger] = enabled;
  }

  static List<WorkflowExecutionRecord> executionsFor(String businessId) =>
      _executions.where((e) => e.businessId == businessId.trim()).toList();

  static Future<WorkflowExecutionRecord?> triggerLowStock({
    required String businessId,
    String branchId = 'MAIN',
    required String itemName,
    required int remainingQty,
    required String triggeredBy,
  }) async {
    if (!isRuleEnabled(WorkflowTriggerType.lowStockAlert)) return null;
    final task = await EnterpriseTaskApprovalEngine.assignTask(
      businessId: businessId,
      branchId: branchId,
      title: 'Restock Alert: $itemName ($remainingQty left)',
      assigneeName: 'Procurement Officer',
      assigneeRole: 'WORKER',
      priority: 'HIGH',
      dueAtUtc: DateTime.now().toUtc().add(const Duration(hours: 6)),
      assignedBy: 'Workflow Automation',
      actor: EnterpriseGovernanceActor.systemAutomation(
        businessId: businessId,
        branchId: branchId,
        workflowId: 'low_stock_alert',
        initiatingActorName: triggeredBy,
      ),
    );
    return _recordExecution(
      businessId: businessId,
      trigger: WorkflowTriggerType.lowStockAlert,
      summary: 'Created restock task "${task.title}" (${task.id})',
      actor: triggeredBy,
    );
  }

  static Future<WorkflowExecutionRecord?> triggerPoThreshold({
    required String businessId,
    String branchId = 'MAIN',
    required String supplierName,
    required double amount,
    required String currencyCode,
    required String requestedBy,
  }) async {
    if (!isRuleEnabled(WorkflowTriggerType.poAboveThreshold)) return null;
    final now = DateTime.now();
    final req = GovernanceApprovalRequest(
      id: 'APR-WF-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      branchId: branchId.trim(),
      domain: ApprovalDomain.purchaseOrder,
      title: 'PO Approval: $supplierName',
      amount: amount,
      currencyCode: currencyCode,
      requestedBy: requestedBy,
      requiredRole: 'BOSS',
    );
    final existing = ApprovalWorkflowEngine.requestsForBusiness(businessId)
        .whereType<GovernanceApprovalRequest>()
        .toList();
    ApprovalWorkflowEngine.hydrateFromDisk([req, ...existing]);
    return _recordExecution(
      businessId: businessId,
      trigger: WorkflowTriggerType.poAboveThreshold,
      summary:
          'Queued Director approval ${req.id} for $supplierName ($currencyCode ${amount.toStringAsFixed(0)})',
      actor: requestedBy,
    );
  }

  static Future<WorkflowExecutionRecord?> triggerDocumentRevisionReview({
    required String businessId,
    required String documentTitle,
    required String versionLabel,
    required String editorName,
  }) async {
    if (!isRuleEnabled(WorkflowTriggerType.documentRevised)) return null;
    final task = await EnterpriseTaskApprovalEngine.assignTask(
      businessId: businessId,
      title:
          'Approve & E-Sign Revised Document: $documentTitle ($versionLabel)',
      assigneeName: 'Executive Approver',
      assigneeRole: 'BOSS',
      priority: 'HIGH',
      dueAtUtc: DateTime.now().toUtc().add(const Duration(hours: 12)),
      assignedBy: editorName,
      actor: EnterpriseGovernanceActor.systemAutomation(
        businessId: businessId,
        workflowId: 'document_revised_review',
        initiatingActorName: editorName,
      ),
    );
    return _recordExecution(
      businessId: businessId,
      trigger: WorkflowTriggerType.documentRevised,
      summary: 'Assigned review & e-sign task "${task.title}"',
      actor: editorName,
    );
  }

  static Future<WorkflowExecutionRecord?> triggerNewBranchCompliancePack({
    required String businessId,
    required String branchId,
    required String branchName,
    required String bossName,
  }) async {
    if (!isRuleEnabled(WorkflowTriggerType.branchCreated)) return null;
    final user = TmgUserContext.verified(
      userId: 'sys_${businessId}_compliance_pack',
      userName: bossName,
      roleCode: 'SUPERVISOR',
      businessId: businessId,
      branchId: branchId,
    );
    for (final tpl in EnterpriseDocumentCenterService.complianceTemplates) {
      await EnterpriseDocumentCenterService.createFromTemplate(
        user: user,
        template: tpl,
        customTitle: '$branchName — ${tpl.title}',
      );
    }
    return _recordExecution(
      businessId: businessId,
      trigger: WorkflowTriggerType.branchCreated,
      summary:
          'Generated ${EnterpriseDocumentCenterService.complianceTemplates.length} compliance documents for $branchName',
      actor: bossName,
    );
  }

  static Future<WorkflowExecutionRecord> _recordExecution({
    required String businessId,
    required WorkflowTriggerType trigger,
    required String summary,
    required String actor,
  }) async {
    final now = DateTime.now().toUtc();
    final rec = WorkflowExecutionRecord(
      id: 'WF-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      trigger: trigger,
      summary: summary,
      executedAtUtc: now,
    );
    _executions.insert(0, rec);
    await AuditLogService.record(
      businessId: businessId,
      actorName: actor,
      actorRole: 'SYSTEM',
      action: 'WORKFLOW_AUTOMATION_${trigger.code}',
      details: summary,
    );
    return rec;
  }

  static void resetForTesting() {
    for (final t in WorkflowTriggerType.values) {
      _enabledRules[t] = true;
    }
    _executions.clear();
  }
}
