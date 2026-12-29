import '../../core/utils/currency_service.dart';
import '../../models/document_governance_models.dart';
import '../../models/enterprise_workspace_models.dart';
import 'enterprise_document_governance_service.dart';
import 'tmg_dynamic_quota_service.dart';

class EnterpriseWorkspaceMatrixService {
  final List<CollaborationSpace> _spaces = [];
  final Map<String, MultiStageApprovalState> _matrixStates = {};
  final Map<String, List<String>> _tenantAppliedPacks = {};

  static const List<ApprovalMatrixRule> defaultApprovalMatrix = [
    ApprovalMatrixRule(
      id: 'rule_standard_under_10k',
      name: 'Standard Department Approval (Up to USD 10,000)',
      minAmountUsd: 0,
      maxAmountUsd: 10000,
      requiredApproverCount: 1,
      requiredApproverTitles: ['Department_Head'],
    ),
    ApprovalMatrixRule(
      id: 'rule_executive_10k_to_100k',
      name: 'Dual Executive Sign-Off (USD 10,000.01 - 100,000)',
      minAmountUsd: 10000.01,
      maxAmountUsd: 100000,
      requiredApproverCount: 2,
      requiredApproverTitles: ['CFO', 'CEO'],
    ),
    ApprovalMatrixRule(
      id: 'rule_board_over_100k',
      name: 'Board & Executive Sign-Off (Over USD 100,000)',
      minAmountUsd: 100000.01,
      maxAmountUsd: null,
      requiredApproverCount: 3,
      requiredApproverTitles: ['CFO', 'CEO', 'Board'],
    ),
  ];

  List<CollaborationSpace> spacesForTenant(String tenantId) =>
      List.unmodifiable(_spaces.where((s) => s.tenantId == tenantId));

  List<String> appliedCompliancePacksForTenant(String tenantId) =>
      List.unmodifiable(_tenantAppliedPacks[tenantId] ?? const []);

  MultiStageApprovalState? matrixStateForWorkflow(String workflowId) =>
      _matrixStates[workflowId];

  GovernanceActionResult<CollaborationSpace> createCollaborationSpace({
    required String tierKey,
    required String tenantId,
    required String name,
    required String department,
    required String createdBy,
    List<String> defaultFolders = const ['General', 'Policies', 'Records'],
    Map<String, SpaceMemberRole> initialMembers = const {},
    EnterpriseDocumentGovernanceService? governance,
  }) {
    final spec = TmgDynamicQuotaService.resolveTier(tierKey);
    if (!spec.workflowsEnabled) {
      return GovernanceActionResult<CollaborationSpace>(
        success: false,
        error: 'Collaboration spaces require Business or Enterprise tier.',
        requiredUpgradeTier: 'business',
      );
    }

    final members = Map<String, SpaceMemberRole>.from(initialMembers);
    members.putIfAbsent(createdBy, () => SpaceMemberRole.spaceAdmin);

    final space = CollaborationSpace(
      id: 'spc_${DateTime.now().microsecondsSinceEpoch}_${_spaces.length}',
      tenantId: tenantId,
      name: name.trim(),
      department: department.trim(),
      defaultFolders: defaultFolders,
      memberRoles: members,
    );
    _spaces.add(space);

    governance?.recordAudit(
      tierKey: tierKey,
      entityId: space.id,
      entityType: 'collaboration_space',
      action: 'CollaborationSpaceCreated',
      performedBy: createdBy,
      metadata: {'tenantId': tenantId, 'department': department, 'name': name},
    );

    return GovernanceActionResult<CollaborationSpace>(
      success: true,
      data: space,
    );
  }

  GovernanceActionResult<CollaborationSpace> assignSpaceMember({
    required String tierKey,
    required String spaceId,
    required String actorId,
    required String targetUserId,
    required SpaceMemberRole role,
    EnterpriseDocumentGovernanceService? governance,
  }) {
    final idx = _spaces.indexWhere((s) => s.id == spaceId);
    if (idx == -1) {
      return const GovernanceActionResult<CollaborationSpace>(
        success: false,
        error: 'Collaboration space not found.',
      );
    }
    final space = _spaces[idx];
    if (space.memberRoles[actorId] != SpaceMemberRole.spaceAdmin) {
      return const GovernanceActionResult<CollaborationSpace>(
        success: false,
        error: 'Only a Space Admin can assign members.',
      );
    }

    final updatedMembers = Map<String, SpaceMemberRole>.from(space.memberRoles);
    updatedMembers[targetUserId] = role;
    final updated = space.copyWith(memberRoles: updatedMembers);
    _spaces[idx] = updated;

    governance?.recordAudit(
      tierKey: tierKey,
      entityId: spaceId,
      entityType: 'collaboration_space',
      action: 'SpaceMemberAssigned',
      performedBy: actorId,
      metadata: {'targetUserId': targetUserId, 'role': role.name},
    );
    return GovernanceActionResult<CollaborationSpace>(
      success: true,
      data: updated,
    );
  }

  static ApprovalMatrixRule resolveMatrixRuleForMoney(
    MoneyAmount candidate, {
    List<ApprovalMatrixRule> rules = defaultApprovalMatrix,
  }) {
    for (final rule in rules) {
      if (rule.matchesMoney(candidate)) return rule;
    }
    return rules.last;
  }

  static ApprovalMatrixRule resolveMatrixRule(
    double amountUsd, {
    String currencyCode = 'USD',
    List<ApprovalMatrixRule> rules = defaultApprovalMatrix,
  }) {
    return resolveMatrixRuleForMoney(
      MoneyAmount(amount: amountUsd, currencyCode: currencyCode),
      rules: rules,
    );
  }

  MultiStageApprovalState initializeWorkflowMatrixForMoney({
    required String workflowId,
    required MoneyAmount candidate,
    List<ApprovalMatrixRule> rules = defaultApprovalMatrix,
  }) {
    final rule = resolveMatrixRuleForMoney(candidate, rules: rules);
    final state = MultiStageApprovalState(
      workflowId: workflowId,
      amount: candidate.amount,
      currencyCode: candidate.currencyCode,
      matchedRule: rule,
    );
    _matrixStates[workflowId] = state;
    return state;
  }

  MultiStageApprovalState initializeWorkflowMatrix({
    required String workflowId,
    required double amountUsd,
    String currencyCode = 'USD',
    List<ApprovalMatrixRule> rules = defaultApprovalMatrix,
  }) {
    return initializeWorkflowMatrixForMoney(
      workflowId: workflowId,
      candidate: MoneyAmount(amount: amountUsd, currencyCode: currencyCode),
      rules: rules,
    );
  }

  GovernanceActionResult<MultiStageApprovalState> recordMatrixApprovalSignOff({
    required String tierKey,
    required String workflowId,
    required String actorId,
    required String actorTitle,
    required EnterpriseDocumentGovernanceService governance,
  }) {
    final current = _matrixStates[workflowId];
    if (current == null) {
      return const GovernanceActionResult<MultiStageApprovalState>(
        success: false,
        error: 'No approval matrix initialized for this workflow.',
      );
    }
    if (current.approvedByActors.contains(actorId)) {
      return const GovernanceActionResult<MultiStageApprovalState>(
        success: false,
        error: 'Duplicate sign-off: actor has already approved this workflow stage.',
      );
    }
    final nextActors = [...current.approvedByActors, actorId];
    final nextTitles = [...current.approvedByTitles, actorTitle];
    final nextState = MultiStageApprovalState(
      workflowId: workflowId,
      amountUsd: current.amountUsd,
      matchedRule: current.matchedRule,
      approvedByActors: nextActors,
      approvedByTitles: nextTitles,
    );
    _matrixStates[workflowId] = nextState;
    governance.recordAudit(
      tierKey: tierKey,
      entityId: workflowId,
      entityType: 'workflow',
      action: 'MatrixStageApproved',
      performedBy: actorId,
      metadata: {
        'actorTitle': actorTitle,
        'completedCount': nextActors.length,
        'requiredCount': current.matchedRule.requiredApproverCount,
        'isSatisfied': nextState.isSatisfied,
      },
    );
    if (nextState.isSatisfied) {
      final wfRes = governance.transitionWorkflow(
        tierKey: tierKey,
        workflowId: workflowId,
        nextStatus: 'approved',
        actorId: actorId,
        actorRole: WorkflowRole.approver,
        comments:
            'Multi-stage approval matrix satisfied (${nextTitles.join(' + ')}).',
      );
      if (!wfRes.success) {
        return GovernanceActionResult<MultiStageApprovalState>(
          success: false,
          data: nextState,
          error: wfRes.error,
        );
      }
    }
    return GovernanceActionResult<MultiStageApprovalState>(
      success: true,
      data: nextState,
    );
  }

  GovernanceActionResult<CollaborationSpace> provisionCompliancePack({
    required String tierKey,
    required String tenantId,
    required ComplianceStandardPack pack,
    required String provisionedBy,
    required EnterpriseDocumentGovernanceService governance,
  }) {
    final spec = TmgDynamicQuotaService.resolveTier(tierKey);
    if (!spec.retentionPoliciesEnabled || !spec.workflowsEnabled) {
      return GovernanceActionResult<CollaborationSpace>(
        success: false,
        error: 'Compliance packs require Business or Enterprise tier.',
        requiredUpgradeTier: 'business',
      );
    }
    final spaceRes = createCollaborationSpace(
      tierKey: tierKey,
      tenantId: tenantId,
      name: '${pack.code} Compliance Workspace',
      department: 'Compliance',
      createdBy: provisionedBy,
      defaultFolders: pack.requiredFolders,
      governance: governance,
    );
    if (!spaceRes.success || spaceRes.data == null) {
      return spaceRes;
    }
    final applied = _tenantAppliedPacks.putIfAbsent(tenantId, () => []);
    if (!applied.contains(pack.code)) {
      applied.add(pack.code);
    }
    governance.recordAudit(
      tierKey: tierKey,
      entityId: tenantId,
      entityType: 'compliance_pack',
      action: 'CompliancePackProvisioned',
      performedBy: provisionedBy,
      metadata: {
        'packCode': pack.code,
        'displayName': pack.displayName,
        'defaultRetentionYears': pack.defaultRetentionYears,
        'spaceId': spaceRes.data!.id,
      },
    );
    return spaceRes;
  }
}
