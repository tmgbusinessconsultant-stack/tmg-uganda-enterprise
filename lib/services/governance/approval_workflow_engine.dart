import '../../core/utils/currency_service.dart';
import '../../core/utils/id_generator.dart';
import '../offline/tmg_store.dart';
import '../persistence/enterprise_persistence_service.dart';
import '../../features/ai_center/domain/document_permissions.dart';
import '../security/audit_log_service.dart';

enum ApprovalDomain { expense, creditSale, purchaseOrder, discountOverride }

enum ApprovalDecisionStatus { pending, approved, rejected }

class ApprovalPolicyEvaluation {
  final bool requiresApproval;
  final String requiredRole;
  final String reason;
  const ApprovalPolicyEvaluation({
    required this.requiresApproval,
    required this.requiredRole,
    required this.reason,
  });
}

class GovernanceApprovalRequest {
  final String id;
  final String businessId;
  final String branchId;
  final ApprovalDomain domain;
  final String title;
  final double amount;
  final String currencyCode;
  final String requestedBy;
  final String requiredRole;
  ApprovalDecisionStatus status;
  String? decidedBy;
  String? decisionNote;
  final DateTime createdAt;
  DateTime? decidedAt;
  GovernanceApprovalRequest({
    required this.id,
    required this.businessId,
    required this.branchId,
    required this.domain,
    required this.title,
    required this.amount,
    required this.currencyCode,
    required this.requestedBy,
    required this.requiredRole,
    this.status = ApprovalDecisionStatus.pending,
    this.decidedBy,
    this.decisionNote,
    DateTime? createdAt,
    this.decidedAt,
  }) : createdAt = createdAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'domain': domain.name,
    'title': title,
    'amount': amount,
    'currencyCode': currencyCode,
    'requestedBy': requestedBy,
    'requiredRole': requiredRole,
    'status': status.name,
    'decidedBy': decidedBy,
    'decisionNote': decisionNote,
    'createdAt': createdAt.toIso8601String(),
    'decidedAt': decidedAt?.toIso8601String(),
  };
  factory GovernanceApprovalRequest.fromMap(Map<String, dynamic> m) =>
      GovernanceApprovalRequest(
        id: m['id'] as String,
        businessId: m['businessId'] as String,
        branchId: m['branchId'] as String,
        domain: ApprovalDomain.values.firstWhere(
          (e) => e.name == m['domain'],
          orElse: () => ApprovalDomain.expense,
        ),
        title: (m['title'] as String?) ?? 'Approval Request',
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'USD',
        requestedBy: (m['requestedBy'] as String?) ?? 'Staff',
        requiredRole: (m['requiredRole'] as String?) ?? 'BOSS',
        status: ApprovalDecisionStatus.values.firstWhere(
          (e) => e.name == m['status'],
          orElse: () => ApprovalDecisionStatus.pending,
        ),
        decidedBy: m['decidedBy'] as String?,
        decisionNote: m['decisionNote'] as String?,
        createdAt: m['createdAt'] != null
            ? DateTime.tryParse(m['createdAt'] as String)
            : null,
        decidedAt: m['decidedAt'] != null
            ? DateTime.tryParse(m['decidedAt'] as String)
            : null,
      );
}

class ApprovalWorkflowEngine {
  static final List _requests = [];
  static List requestsForBusiness(String businessId) =>
      _requests.where((r) => r.businessId == businessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  static void clearForTest() => _requests.clear();
  static void hydrateFromDisk(List items) {
    _requests
      ..clear()
      ..addAll(items);
  }

  static ApprovalPolicyEvaluation evaluatePolicy({
    required TmgStore store,
    required ApprovalDomain domain,
    required double amount,
    double expenseThreshold = 500000,
    double purchaseOrderThreshold = 1000000,
    double discountPercent = 0,
    double maxWorkerDiscountPercent = 10,
  }) {
    final biz = store.activeBusiness;
    if (store.isOwnerRole) {
      return const ApprovalPolicyEvaluation(
        requiresApproval: false,
        requiredRole: 'BOSS',
        reason: 'Owner session pre-authorized.',
      );
    }
    switch (domain) {
      case ApprovalDomain.expense:
        if (amount > expenseThreshold) {
          return ApprovalPolicyEvaluation(
            requiresApproval: true,
            requiredRole: 'BOSS',
            reason:
                'Expense (${CurrencyService.format(amount, biz.currencyCode)}) exceeds manager limit (${CurrencyService.format(expenseThreshold, biz.currencyCode)}).',
          );
        }
        break;
      case ApprovalDomain.creditSale:
        if (amount > store.creditApprovalLimit) {
          return ApprovalPolicyEvaluation(
            requiresApproval: true,
            requiredRole: 'SUPERVISOR',
            reason:
                'Credit sale (${CurrencyService.format(amount, biz.currencyCode)}) exceeds credit limit (${CurrencyService.format(store.creditApprovalLimit, biz.currencyCode)}).',
          );
        }
        break;
      case ApprovalDomain.purchaseOrder:
        if (amount > purchaseOrderThreshold) {
          return ApprovalPolicyEvaluation(
            requiresApproval: true,
            requiredRole: 'BOSS',
            reason:
                'Purchase order (${CurrencyService.format(amount, biz.currencyCode)}) requires Owner sign-off.',
          );
        }
        break;
      case ApprovalDomain.discountOverride:
        if (discountPercent > maxWorkerDiscountPercent) {
          return ApprovalPolicyEvaluation(
            requiresApproval: true,
            requiredRole: 'SUPERVISOR',
            reason:
                'Discount (${discountPercent.toStringAsFixed(0)}%) exceeds worker cap (${maxWorkerDiscountPercent.toStringAsFixed(0)}%).',
          );
        }
        break;
    }
    return const ApprovalPolicyEvaluation(
      requiresApproval: false,
      requiredRole: 'WORKER',
      reason: 'Within standard delegated threshold.',
    );
  }

  static GovernanceApprovalRequest submitApprovalRequest({
    required TmgStore store,
    required String branchId,
    required ApprovalDomain domain,
    required String title,
    required double amount,
    String requiredRole = 'BOSS',
    String? requestedBy,
  }) {
    final biz = store.activeBusiness;
    final req = GovernanceApprovalRequest(
      id: IdGenerator.next('APR'),
      businessId: biz.id,
      branchId: branchId,
      domain: domain,
      title: title.trim(),
      amount: amount,
      currencyCode: biz.currencyCode,
      requestedBy: (requestedBy != null && requestedBy.trim().isNotEmpty)
          ? requestedBy.trim()
          : store.loggedInUserName.isNotEmpty
          ? store.loggedInUserName
          : 'Staff Member',
      requiredRole: requiredRole,
    );
    _requests.insert(0, req);
    EnterprisePersistenceService.saveApprovalRequest(req);
    store.queueNotificationOutbox(
      channel: 'IN_APP',
      recipient: biz.phone,
      title: 'Approval Required (${req.id}): ${req.title}',
      body:
          'Amount: ${CurrencyService.format(amount, biz.currencyCode)} â€¢ Required Role: $requiredRole',
    );
    return req;
  }

  static String? decideRequest({
    required TmgStore store,
    required String requestId,
    required bool approve,
    String note = '',
  }) {
    final actor = TmgUserContext.fromStore(store);
    if (!actor.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor session.';
    }
    final idx = _requests.indexWhere(
      (r) => r.id == requestId && r.businessId == actor.businessId,
    );
    if (idx == -1) return 'Approval request not found.';
    final req = _requests[idx];
    if (req.status != ApprovalDecisionStatus.pending) {
      return 'Approval request has already been decided.';
    }
    if (req.requestedBy.trim().toLowerCase() ==
        actor.userName.trim().toLowerCase()) {
      return 'Self-approval is prohibited by governance policy.';
    }
    if (req.requiredRole == 'BOSS' && !store.isOwnerRole) {
      return 'Only the Business Owner (BOSS) can approve this request.';
    }
    if (req.requiredRole == 'SUPERVISOR' &&
        !store.isOwnerRole &&
        !store.isSupervisorRole) {
      return 'Supervisor or Owner privileges required.';
    }
    req.status = approve
        ? ApprovalDecisionStatus.approved
        : ApprovalDecisionStatus.rejected;
    req.decidedBy = '${actor.userName} (${actor.userId})';
    req.decisionNote = note.trim();
    req.decidedAt = DateTime.now();
    EnterprisePersistenceService.saveApprovalRequest(req);
    AuditLogService.record(
      businessId: actor.businessId,
      actorRole: actor.roleCode,
      actorName: req.decidedBy!,
      action: approve ? 'GOVERNANCE_APPROVED' : 'GOVERNANCE_REJECTED',
      details:
          '${req.id} (${req.title}) ${approve ? "approved" : "rejected"} by ${req.decidedBy}.',
    );
    return null;
  }
}
