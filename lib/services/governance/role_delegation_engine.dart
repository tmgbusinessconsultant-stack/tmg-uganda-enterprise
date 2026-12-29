import '../../core/utils/currency_service.dart';
import '../../core/utils/id_generator.dart';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';

enum EnterprisePermission {
  salesCreate('Sales.Create'),
  salesEdit('Sales.Edit'),
  salesDelete('Sales.Delete'),
  inventoryView('Inventory.View'),
  inventoryAdjust('Inventory.Adjust'),
  inventoryTransfer('Inventory.Transfer'),
  procurementCreatePo('Procurement.CreatePO'),
  procurementApprovePo('Procurement.ApprovePO'),
  procurementCancelPo('Procurement.CancelPO');

  final String code;
  const EnterprisePermission(this.code);
}

enum EnterpriseAuthorityTier {
  supervisor('Supervisor', 1000000),
  manager('Manager', 10000000),
  director('Director', 100000000),
  ceo('CEO / Owner', double.infinity);

  final String label;
  final double maxApprovalLimit;
  const EnterpriseAuthorityTier(this.label, this.maxApprovalLimit);

  Set<EnterprisePermission> get defaultPermissions {
    switch (this) {
      case EnterpriseAuthorityTier.supervisor:
        return {
          EnterprisePermission.salesCreate,
          EnterprisePermission.salesEdit,
          EnterprisePermission.inventoryView,
          EnterprisePermission.inventoryAdjust,
          EnterprisePermission.procurementCreatePo,
        };
      case EnterpriseAuthorityTier.manager:
        return {
          EnterprisePermission.salesCreate,
          EnterprisePermission.salesEdit,
          EnterprisePermission.inventoryView,
          EnterprisePermission.inventoryAdjust,
          EnterprisePermission.inventoryTransfer,
          EnterprisePermission.procurementCreatePo,
          EnterprisePermission.procurementApprovePo,
        };
      case EnterpriseAuthorityTier.director:
      case EnterpriseAuthorityTier.ceo:
        return EnterprisePermission.values.toSet();
    }
  }
}

class RoleDelegationGrant {
  final String id;
  final String businessId;
  final String delegatorName;
  final EnterpriseAuthorityTier delegatorTier;
  final String delegateeName;
  final EnterpriseAuthorityTier grantedTier;
  final Set<EnterprisePermission> grantedPermissions;
  final String reason;
  final DateTime validFrom;
  final DateTime validTo;
  bool revoked;

  RoleDelegationGrant({
    required this.id,
    required this.businessId,
    required this.delegatorName,
    required this.delegatorTier,
    required this.delegateeName,
    required this.grantedTier,
    required this.grantedPermissions,
    required this.reason,
    required this.validFrom,
    required this.validTo,
    this.revoked = false,
  });

  bool isActiveAt(DateTime now) =>
      !revoked && !now.isBefore(validFrom) && now.isBefore(validTo);
}

class AuthorityCheckOutcome {
  final bool authorized;
  final bool requiresDualApproval;
  final String effectiveActor;
  final String? delegatorSource;
  final EnterpriseAuthorityTier effectiveTier;
  final String explanation;

  const AuthorityCheckOutcome({
    required this.authorized,
    required this.requiresDualApproval,
    required this.effectiveActor,
    this.delegatorSource,
    required this.effectiveTier,
    required this.explanation,
  });
}

class RoleDelegationEngine {
  static final List<RoleDelegationGrant> _grants = [];

  static List<RoleDelegationGrant> grantsForBusiness(String businessId) =>
      _grants.where((g) => g.businessId == businessId).toList()
        ..sort((a, b) => b.validFrom.compareTo(a.validFrom));

  static void clearForTest() => _grants.clear();

  static Future<RoleDelegationGrant> createDelegation({
    required TmgStore store,
    required String delegatorName,
    required EnterpriseAuthorityTier delegatorTier,
    required String delegateeName,
    required EnterpriseAuthorityTier grantedTier,
    required String reason,
    DateTime? validFrom,
    required DateTime validTo,
    Set<EnterprisePermission>? customPermissions,
  }) async {
    final biz = store.activeBusiness;
    final start = validFrom ?? DateTime.now();
    final grant = RoleDelegationGrant(
      id: IdGenerator.next('DLG'),
      businessId: biz.id,
      delegatorName: delegatorName.trim(),
      delegatorTier: delegatorTier,
      delegateeName: delegateeName.trim(),
      grantedTier: grantedTier,
      grantedPermissions: customPermissions ?? grantedTier.defaultPermissions,
      reason: reason.trim(),
      validFrom: start,
      validTo: validTo,
    );
    _grants.insert(0, grant);

    await AuditLogService.record(
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: delegatorName,
      businessId: biz.id,
      action: 'ROLE_DELEGATION_GRANTED (${grant.id})',
      details:
          'Original: $delegatorName -> Delegated: $delegateeName (${grantedTier.label}) • Reason: ${grant.reason}',
    );
    return grant;
  }

  static Future<void> revokeDelegation({
    required TmgStore store,
    required String grantId,
  }) async {
    final idx = _grants.indexWhere((g) => g.id == grantId);
    if (idx == -1) return;
    _grants[idx].revoked = true;
    await AuditLogService.record(
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isNotEmpty
          ? store.loggedInUserName
          : _grants[idx].delegatorName,
      businessId: _grants[idx].businessId,
      action: 'ROLE_DELEGATION_REVOKED ($grantId)',
      details: 'Revoked acting authority for ${_grants[idx].delegateeName}.',
    );
  }

  static AuthorityCheckOutcome evaluateAuthority({
    required TmgStore store,
    required String actorName,
    required EnterpriseAuthorityTier baseTier,
    required EnterprisePermission requiredPermission,
    double amount = 0,
    double dualApprovalThreshold = 50000000,
    DateTime? atTime,
  }) {
    final now = atTime ?? DateTime.now();
    final biz = store.activeBusiness;

    final activeDelegation = _grants
        .where(
          (g) =>
              g.businessId == biz.id &&
              g.delegateeName.toLowerCase() == actorName.trim().toLowerCase() &&
              g.isActiveAt(now),
        )
        .firstOrNull;

    final effectiveTier =
        activeDelegation != null &&
            activeDelegation.grantedTier.index > baseTier.index
        ? activeDelegation.grantedTier
        : baseTier;

    final effectivePermissions = <EnterprisePermission>{
      ...baseTier.defaultPermissions,
      if (activeDelegation != null) ...activeDelegation.grantedPermissions,
    };

    if (!effectivePermissions.contains(requiredPermission)) {
      return AuthorityCheckOutcome(
        authorized: false,
        requiresDualApproval: false,
        effectiveActor: actorName,
        delegatorSource: activeDelegation?.delegatorName,
        effectiveTier: effectiveTier,
        explanation:
            '$actorName (${effectiveTier.label}) lacks permission ${requiredPermission.code}.',
      );
    }

    if (amount > effectiveTier.maxApprovalLimit) {
      return AuthorityCheckOutcome(
        authorized: false,
        requiresDualApproval: false,
        effectiveActor: actorName,
        delegatorSource: activeDelegation?.delegatorName,
        effectiveTier: effectiveTier,
        explanation:
            'Amount ${CurrencyService.format(amount, biz.currencyCode)} exceeds ${effectiveTier.label} limit (${CurrencyService.format(effectiveTier.maxApprovalLimit, biz.currencyCode)}).',
      );
    }

    final needsDual = amount > dualApprovalThreshold;
    final viaText = activeDelegation != null
        ? ' via active delegation from ${activeDelegation.delegatorName}'
        : '';

    return AuthorityCheckOutcome(
      authorized: true,
      requiresDualApproval: needsDual,
      effectiveActor: actorName,
      delegatorSource: activeDelegation?.delegatorName,
      effectiveTier: effectiveTier,
      explanation: needsDual
          ? 'Authorized for ${effectiveTier.label}$viaText — DUAL SIGN-OFF REQUIRED above ${CurrencyService.format(dualApprovalThreshold, biz.currencyCode)}.'
          : 'Authorized for ${effectiveTier.label}$viaText (${requiredPermission.code}).',
    );
  }
}
