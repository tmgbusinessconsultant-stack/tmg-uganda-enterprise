import '../../core/utils/id_generator.dart';
import '../../core/utils/currency_service.dart';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';

enum ApprovalDomain {
  expense,
  creditSale,
  purchaseOrder,
  discountOverride,
}

enum ApprovalDecisionStatus {
  pending,
  approved,
  rejected,
}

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
}

class ApprovalWorkflowEngine {
  static final List<GovernanceApprovalRequest> _requests = [];

  static List<GovernanceApprovalRequest> requestsForBusiness(String businessId) =>
      _requests.where((r) => r.businessId == businessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  static void clearForTest() => _requests.clear();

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
      requestedBy: store.loggedInUserName.isNotEmpty ? store.loggedInUserName : 'Staff Member',
      requiredRole: requiredRole,
    );
    _requests.insert(0, req);
    store.queueNotificationOutbox(
      channel: 'IN_APP',
      recipient: biz.phone,
      title: 'Approval Required (${req.id}): ${req.title}',
      body: 'Amount: ${CurrencyService.format(amount, biz.currencyCode)} • Required Role: $requiredRole',
    );
    return req;
  }

  static String? decideRequest({
    required TmgStore store,
    required String requestId,
    required bool approve,
    String note = '',
  }) {
    final idx = _requests.indexWhere((r) => r.id == requestId);
    if (idx == -1) return 'Approval request not found.';
    final req = _requests[idx];
    if (req.requiredRole == 'BOSS' && !store.isOwnerRole) {
      return 'Only the Business Owner (BOSS) can approve this request.';
    }
    if (req.requiredRole == 'SUPERVISOR' && !store.isOwnerRole && !store.isSupervisorRole) {
      return 'Supervisor or Owner privileges required.';
    }
    req.status = approve ? ApprovalDecisionStatus.approved : ApprovalDecisionStatus.rejected;
    req.decidedBy = store.loggedInUserName.isNotEmpty
        ? store.loggedInUserName
        : store.activeBusiness.bossName;
    req.decisionNote = note.trim();
    req.decidedAt = DateTime.now();
    AuditLogService.record(
      businessId: store.activeBusiness.id,
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: req.decidedBy!,
      action: approve ? 'GOVERNANCE_APPROVED' : 'GOVERNANCE_REJECTED',
      details: '${req.id} (${req.title}) ${approve ? "approved" : "rejected"} by ${req.decidedBy}.',
    );
    return null;
  }
}

