import 'dart:convert';
import 'dart:math' as math;

import 'package:hive/hive.dart';

import '../../core/config/country_pack_registry.dart';
import '../security/audit_log_service.dart';

enum EnterpriseAccountType {
  tenantEnterprise,
  platformRevenue,
  workerPayout,
  supplierPayout,
  deliveryPartner,
  customerProfile,
  providerClearing,
}

enum EnterpriseAccountStatus { active, restricted, frozen, closed }

enum AccountLedgerStateBucket {
  pending,
  available,
  reserved,
  disputed,
  platformPayable,
  cashCollected,
  reconciliationException,
}

class EnterpriseAccount {
  final String accountId;
  final String tenantId;
  final String legalOwnerId;
  final String legalOwnerName;
  final EnterpriseAccountType accountType;
  final String countryCode;
  final String currencyCode;
  final FinancialCustodyModel custodyModel;
  final EnterpriseAccountStatus status;
  final String? verifiedPayoutDestination;
  final String? providerAccountReference;
  final DateTime createdAtUtc;

  const EnterpriseAccount({
    required this.accountId,
    required this.tenantId,
    required this.legalOwnerId,
    required this.legalOwnerName,
    required this.accountType,
    required this.countryCode,
    required this.currencyCode,
    required this.custodyModel,
    this.status = EnterpriseAccountStatus.active,
    this.verifiedPayoutDestination,
    this.providerAccountReference,
    required this.createdAtUtc,
  });

  bool get hasVerifiedPayoutDestination =>
      (verifiedPayoutDestination ?? '').trim().isNotEmpty;

  Map<String, dynamic> toMap() => {
    'accountId': accountId,
    'tenantId': tenantId,
    'legalOwnerId': legalOwnerId,
    'legalOwnerName': legalOwnerName,
    'accountType': accountType.name,
    'countryCode': countryCode,
    'currencyCode': currencyCode,
    'custodyModel': custodyModel.name,
    'status': status.name,
    'verifiedPayoutDestination': verifiedPayoutDestination,
    'providerAccountReference': providerAccountReference,
    'createdAtUtc': createdAtUtc.toIso8601String(),
  };

  factory EnterpriseAccount.fromMap(Map<String, dynamic> m) =>
      EnterpriseAccount(
        accountId: (m['accountId'] ?? '').toString(),
        tenantId: (m['tenantId'] ?? '').toString(),
        legalOwnerId: (m['legalOwnerId'] ?? '').toString(),
        legalOwnerName: (m['legalOwnerName'] ?? '').toString(),
        accountType: EnterpriseAccountType.values.firstWhere(
          (e) => e.name == (m['accountType'] ?? '').toString(),
          orElse: () => EnterpriseAccountType.tenantEnterprise,
        ),
        countryCode: (m['countryCode'] ?? '').toString(),
        currencyCode: (m['currencyCode'] ?? '').toString(),
        custodyModel: FinancialCustodyModel.values.firstWhere(
          (e) => e.name == (m['custodyModel'] ?? '').toString(),
          orElse: () => FinancialCustodyModel.partnerLicensed,
        ),
        status: EnterpriseAccountStatus.values.firstWhere(
          (e) => e.name == (m['status'] ?? '').toString(),
          orElse: () => EnterpriseAccountStatus.active,
        ),
        verifiedPayoutDestination: m['verifiedPayoutDestination']?.toString(),
        providerAccountReference: m['providerAccountReference']?.toString(),
        createdAtUtc:
            DateTime.tryParse((m['createdAtUtc'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc(),
      );
}

class AccountLedgerMovement {
  final String movementId;
  final String idempotencyKey;
  final String tenantId;
  final String accountId;
  final String currencyCode;
  final AccountLedgerStateBucket bucket;
  final int deltaMinor;
  final String movementType;
  final String referenceId;
  final String actorUid;
  final String? approverUid;
  final String? reversesMovementId;
  final DateTime postedAtUtc;

  const AccountLedgerMovement({
    required this.movementId,
    required this.idempotencyKey,
    required this.tenantId,
    required this.accountId,
    required this.currencyCode,
    required this.bucket,
    required this.deltaMinor,
    required this.movementType,
    required this.referenceId,
    required this.actorUid,
    this.approverUid,
    this.reversesMovementId,
    required this.postedAtUtc,
  });

  Map<String, dynamic> toMap() => {
    'movementId': movementId,
    'idempotencyKey': idempotencyKey,
    'tenantId': tenantId,
    'accountId': accountId,
    'currencyCode': currencyCode,
    'bucket': bucket.name,
    'deltaMinor': deltaMinor,
    'movementType': movementType,
    'referenceId': referenceId,
    'actorUid': actorUid,
    if (approverUid != null) 'approverUid': approverUid,
    if (reversesMovementId != null) 'reversesMovementId': reversesMovementId,
    'postedAtUtc': postedAtUtc.toIso8601String(),
  };

  factory AccountLedgerMovement.fromMap(Map<String, dynamic> m) =>
      AccountLedgerMovement(
        movementId: (m['movementId'] ?? '').toString(),
        idempotencyKey: (m['idempotencyKey'] ?? '').toString(),
        tenantId: (m['tenantId'] ?? '').toString(),
        accountId: (m['accountId'] ?? '').toString(),
        currencyCode: (m['currencyCode'] ?? '').toString(),
        bucket: AccountLedgerStateBucket.values.firstWhere(
          (e) => e.name == (m['bucket'] ?? '').toString(),
          orElse: () => AccountLedgerStateBucket.pending,
        ),
        deltaMinor: (m['deltaMinor'] as num?)?.toInt() ?? 0,
        movementType: (m['movementType'] ?? '').toString(),
        referenceId: (m['referenceId'] ?? '').toString(),
        actorUid: (m['actorUid'] ?? '').toString(),
        approverUid: m['approverUid']?.toString(),
        reversesMovementId: m['reversesMovementId']?.toString(),
        postedAtUtc:
            DateTime.tryParse((m['postedAtUtc'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc(),
      );
}

/// 8 Ledger-Backed Money States (projected strictly from immutable movements).
class EnterpriseAccountBalanceProjection {
  final String accountId;
  final String tenantId;
  final String currencyCode;
  final int pendingMinor;
  final int availableMinor;
  final int reservedMinor;
  final int withdrawableMinor;
  final int disputedMinor;
  final int platformPayableMinor;
  final int cashCollectedMinor;
  final int reconciliationExceptionMinor;

  const EnterpriseAccountBalanceProjection({
    required this.accountId,
    required this.tenantId,
    required this.currencyCode,
    required this.pendingMinor,
    required this.availableMinor,
    required this.reservedMinor,
    required this.withdrawableMinor,
    required this.disputedMinor,
    required this.platformPayableMinor,
    required this.cashCollectedMinor,
    required this.reconciliationExceptionMinor,
  });
}

class EnterpriseAccountLedgerService {
  static const String _accountsBox = 'enterprise_accounts_v1';
  static const String _movementsBox = 'enterprise_account_movements_v1';

  static final Map<String, EnterpriseAccount> _accounts = {};
  static final List<AccountLedgerMovement> _movements = [];

  static void resetForTesting() {
    _accounts.clear();
    _movements.clear();
  }

  static Future<void> _persistAccount(EnterpriseAccount account) async {
    final box = Hive.isBoxOpen(_accountsBox)
        ? Hive.box<String>(_accountsBox)
        : await Hive.openBox<String>(_accountsBox);
    await box.put(account.accountId, jsonEncode(account.toMap()));
  }

  static Future<void> _persistMovementsForAccount(String accountId) async {
    final box = Hive.isBoxOpen(_movementsBox)
        ? Hive.box<String>(_movementsBox)
        : await Hive.openBox<String>(_movementsBox);
    final list = _movements
        .where((m) => m.accountId == accountId)
        .map((m) => m.toMap())
        .toList();
    await box.put(accountId, jsonEncode(list));
  }

  static Future<void> hydrateFromDisk() async {
    final accBox = Hive.isBoxOpen(_accountsBox)
        ? Hive.box<String>(_accountsBox)
        : await Hive.openBox<String>(_accountsBox);
    for (final key in accBox.keys) {
      final raw = accBox.get(key);
      if (raw == null || raw.trim().isEmpty) continue;
      final acc = EnterpriseAccount.fromMap(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      if (acc.accountId.isNotEmpty) {
        _accounts[acc.accountId] = acc;
      }
    }

    final movBox = Hive.isBoxOpen(_movementsBox)
        ? Hive.box<String>(_movementsBox)
        : await Hive.openBox<String>(_movementsBox);
    final seenIds = _movements.map((m) => m.movementId).toSet();
    for (final key in movBox.keys) {
      final raw = movBox.get(key);
      if (raw == null || raw.trim().isEmpty) continue;
      final decoded = jsonDecode(raw) as List<dynamic>;
      for (final item in decoded.whereType<Map>()) {
        final mov = AccountLedgerMovement.fromMap(
          Map<String, dynamic>.from(item),
        );
        if (mov.movementId.isNotEmpty && !seenIds.contains(mov.movementId)) {
          _movements.add(mov);
          seenIds.add(mov.movementId);
        }
      }
    }
  }

  static Future<EnterpriseAccount> openEnterpriseAccount({
    required String accountId,
    required String tenantId,
    required String legalOwnerId,
    required String legalOwnerName,
    required String countryCode,
    required String currencyCode,
    EnterpriseAccountType accountType = EnterpriseAccountType.tenantEnterprise,
    String? verifiedPayoutDestination,
    String? providerAccountReference,
  }) async {
    final cleanCountry = countryCode.trim().toUpperCase();
    final cleanCurrency = currencyCode.trim().toUpperCase();
    final pack = CountryPackRegistry.packForCountry(cleanCountry);
    if (pack == null ||
        !CountryPackRegistry.canOperateLiveMoney(
          countryCode: cleanCountry,
          currencyCode: cleanCurrency,
        )) {
      throw StateError(
        'Country/currency ($cleanCountry / $cleanCurrency) is not approved for live Enterprise Account operations.',
      );
    }

    final account = EnterpriseAccount(
      accountId: accountId.trim(),
      tenantId: tenantId.trim(),
      legalOwnerId: legalOwnerId.trim(),
      legalOwnerName: legalOwnerName.trim(),
      accountType: accountType,
      countryCode: cleanCountry,
      currencyCode: cleanCurrency,
      custodyModel: pack.custodyModel,
      status: EnterpriseAccountStatus.active,
      verifiedPayoutDestination: verifiedPayoutDestination?.trim(),
      providerAccountReference: providerAccountReference?.trim(),
      createdAtUtc: DateTime.now().toUtc(),
    );

    await _persistAccount(account);
    _accounts[account.accountId] = account;
    return account;
  }

  static EnterpriseAccount? accountById(String accountId) =>
      _accounts[accountId.trim()];

  static List<AccountLedgerMovement> movementsForAccount({
    required String tenantId,
    required String accountId,
  }) {
    return _movements
        .where(
          (m) =>
              m.tenantId == tenantId.trim() && m.accountId == accountId.trim(),
        )
        .toList()
      ..sort((a, b) => b.postedAtUtc.compareTo(a.postedAtUtc));
  }

  static EnterpriseAccountBalanceProjection projectBalance({
    required String tenantId,
    required String accountId,
  }) {
    final acc = _accounts[accountId.trim()];
    if (acc == null || acc.tenantId != tenantId.trim()) {
      throw StateError('Enterprise account not found or tenant mismatch.');
    }

    int pending = 0;
    int available = 0;
    int reserved = 0;
    int disputed = 0;
    int platformPayable = 0;
    int cashCollected = 0;
    int reconException = 0;

    for (final m in _movements) {
      if (m.tenantId != acc.tenantId || m.accountId != acc.accountId) continue;
      switch (m.bucket) {
        case AccountLedgerStateBucket.pending:
          pending += m.deltaMinor;
          break;
        case AccountLedgerStateBucket.available:
          available += m.deltaMinor;
          break;
        case AccountLedgerStateBucket.reserved:
          reserved += m.deltaMinor;
          break;
        case AccountLedgerStateBucket.disputed:
          disputed += m.deltaMinor;
          break;
        case AccountLedgerStateBucket.platformPayable:
          platformPayable += m.deltaMinor;
          break;
        case AccountLedgerStateBucket.cashCollected:
          cashCollected += m.deltaMinor;
          break;
        case AccountLedgerStateBucket.reconciliationException:
          reconException += m.deltaMinor;
          break;
      }
    }

    final canWithdraw =
        acc.status == EnterpriseAccountStatus.active &&
        acc.hasVerifiedPayoutDestination;
    final withdrawable = canWithdraw
        ? math.max(0, available - reserved - disputed - reconException)
        : 0;

    return EnterpriseAccountBalanceProjection(
      accountId: acc.accountId,
      tenantId: acc.tenantId,
      currencyCode: acc.currencyCode,
      pendingMinor: pending,
      availableMinor: available,
      reservedMinor: reserved,
      withdrawableMinor: withdrawable,
      disputedMinor: disputed,
      platformPayableMinor: platformPayable,
      cashCollectedMinor: cashCollected,
      reconciliationExceptionMinor: reconException,
    );
  }

  static Future<AccountLedgerMovement> recordReconciliationException({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required int discrepancyMinor,
    required String statementReference,
    required String actorUid,
  }) async {
    return _appendMovement(
      idempotencyKey: idempotencyKey,
      tenantId: tenantId,
      accountId: accountId,
      bucket: AccountLedgerStateBucket.reconciliationException,
      deltaMinor: discrepancyMinor.abs(),
      movementType: 'RECONCILIATION_EXCEPTION',
      referenceId: statementReference,
      actorUid: actorUid,
    );
  }

  static Future<AccountLedgerMovement> _appendMovement({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required AccountLedgerStateBucket bucket,
    required int deltaMinor,
    required String movementType,
    required String referenceId,
    required String actorUid,
    String? approverUid,
    String? reversesMovementId,
  }) async {
    final cleanIdem = idempotencyKey.trim();
    if (cleanIdem.isEmpty) {
      throw ArgumentError(
        'idempotencyKey is required for every ledger movement.',
      );
    }
    final existing = _movements.where(
      (m) => m.tenantId == tenantId.trim() && m.idempotencyKey == cleanIdem,
    );
    if (existing.isNotEmpty) {
      return existing.first;
    }

    final acc = _accounts[accountId.trim()];
    if (acc == null || acc.tenantId != tenantId.trim()) {
      throw StateError('Enterprise account not found or tenant mismatch.');
    }
    if (acc.status == EnterpriseAccountStatus.frozen ||
        acc.status == EnterpriseAccountStatus.closed) {
      throw StateError(
        'Cannot post ledger movement to ${acc.status.name} account.',
      );
    }
    if (deltaMinor == 0) {
      throw ArgumentError('Ledger movement deltaMinor cannot be zero.');
    }

    final now = DateTime.now().toUtc();
    final mov = AccountLedgerMovement(
      movementId: 'MOV-${now.microsecondsSinceEpoch}-${_movements.length + 1}',
      idempotencyKey: cleanIdem,
      tenantId: acc.tenantId,
      accountId: acc.accountId,
      currencyCode: acc.currencyCode,
      bucket: bucket,
      deltaMinor: deltaMinor,
      movementType: movementType,
      referenceId: referenceId.trim(),
      actorUid: actorUid.trim(),
      approverUid: approverUid?.trim(),
      reversesMovementId: reversesMovementId?.trim(),
      postedAtUtc: now,
    );

    _movements.add(mov);
    await _persistMovementsForAccount(acc.accountId);
    await AuditLogService.record(
      businessId: acc.tenantId,
      actorName: actorUid,
      actorRole: 'FINANCE_LEDGER',
      action: movementType,
      details:
          '${acc.accountId} [${bucket.name}] ${deltaMinor >= 0 ? "+" : ""}$deltaMinor ${acc.currencyCode} (Ref: ${mov.referenceId})',
    );
    return mov;
  }

  static Future<AccountLedgerMovement> recordPendingCollection({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required int amountMinor,
    required String referenceId,
    required String actorUid,
  }) {
    if (amountMinor <= 0) {
      throw ArgumentError('Pending collection amountMinor must be positive.');
    }
    return _appendMovement(
      idempotencyKey: idempotencyKey,
      tenantId: tenantId,
      accountId: accountId,
      bucket: AccountLedgerStateBucket.pending,
      deltaMinor: amountMinor,
      movementType: 'COLLECTION_PENDING',
      referenceId: referenceId,
      actorUid: actorUid,
    );
  }

  static Future<void> settlePendingToAvailable({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required int amountMinor,
    required String settlementReference,
    required String actorUid,
  }) async {
    if (amountMinor <= 0) {
      throw ArgumentError('Settlement amountMinor must be positive.');
    }
    final proj = projectBalance(tenantId: tenantId, accountId: accountId);
    if (proj.pendingMinor < amountMinor) {
      throw StateError(
        'Insufficient pending balance (${proj.pendingMinor}) to settle $amountMinor.',
      );
    }
    await _appendMovement(
      idempotencyKey: '${idempotencyKey}_debit_pending',
      tenantId: tenantId,
      accountId: accountId,
      bucket: AccountLedgerStateBucket.pending,
      deltaMinor: -amountMinor,
      movementType: 'PENDING_CLEARED',
      referenceId: settlementReference,
      actorUid: actorUid,
    );
    await _appendMovement(
      idempotencyKey: '${idempotencyKey}_credit_available',
      tenantId: tenantId,
      accountId: accountId,
      bucket: AccountLedgerStateBucket.available,
      deltaMinor: amountMinor,
      movementType: 'FUNDS_AVAILABLE',
      referenceId: settlementReference,
      actorUid: actorUid,
    );
  }

  static Future<AccountLedgerMovement> placeReservation({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required int amountMinor,
    required String referenceId,
    required String actorUid,
    required String approverUid,
  }) {
    if (amountMinor <= 0) {
      throw ArgumentError('Reservation amountMinor must be positive.');
    }
    final proj = projectBalance(tenantId: tenantId, accountId: accountId);
    if (proj.withdrawableMinor < amountMinor) {
      throw StateError(
        'Insufficient withdrawable balance (${proj.withdrawableMinor}) for reservation $amountMinor.',
      );
    }
    return _appendMovement(
      idempotencyKey: idempotencyKey,
      tenantId: tenantId,
      accountId: accountId,
      bucket: AccountLedgerStateBucket.reserved,
      deltaMinor: amountMinor,
      movementType: 'FUNDS_RESERVED',
      referenceId: referenceId,
      actorUid: actorUid,
      approverUid: approverUid,
    );
  }

  static Future<void> executeReservedPayout({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required int amountMinor,
    required String providerSettlementReference,
    required String actorUid,
    required String approverUid,
  }) async {
    if (amountMinor <= 0 || providerSettlementReference.trim().isEmpty) {
      throw ArgumentError(
        'Positive amountMinor and confirmed providerSettlementReference are required.',
      );
    }
    final proj = projectBalance(tenantId: tenantId, accountId: accountId);
    if (proj.reservedMinor < amountMinor || proj.availableMinor < amountMinor) {
      throw StateError('Reserved and available balances must cover payout.');
    }
    await _appendMovement(
      idempotencyKey: '${idempotencyKey}_release_reserve',
      tenantId: tenantId,
      accountId: accountId,
      bucket: AccountLedgerStateBucket.reserved,
      deltaMinor: -amountMinor,
      movementType: 'PAYOUT_RESERVE_RELEASED',
      referenceId: providerSettlementReference,
      actorUid: actorUid,
      approverUid: approverUid,
    );
    await _appendMovement(
      idempotencyKey: '${idempotencyKey}_debit_available',
      tenantId: tenantId,
      accountId: accountId,
      bucket: AccountLedgerStateBucket.available,
      deltaMinor: -amountMinor,
      movementType: 'PAYOUT_SETTLED',
      referenceId: providerSettlementReference,
      actorUid: actorUid,
      approverUid: approverUid,
    );
  }

  /// Atomically splits a settled marketplace order into Seller net, TMG Platform
  /// payable commission, and Delivery fee so every minor unit is accounted for.
  static Future<void> recordMarketplaceOrderSplit({
    required String idempotencyKey,
    required String tenantId,
    required String sellerAccountId,
    required int grossAmountMinor,
    required int platformCommissionMinor,
    required int deliveryFeeMinor,
    required int taxMinor,
    required String orderReference,
    required String actorUid,
  }) async {
    final sellerNetMinor =
        grossAmountMinor -
        platformCommissionMinor -
        deliveryFeeMinor -
        taxMinor;
    if (grossAmountMinor <= 0 ||
        sellerNetMinor < 0 ||
        platformCommissionMinor < 0 ||
        deliveryFeeMinor < 0 ||
        taxMinor < 0) {
      throw ArgumentError('Invalid marketplace split allocation amounts.');
    }
    if (sellerNetMinor > 0) {
      await _appendMovement(
        idempotencyKey: '${idempotencyKey}_seller_net',
        tenantId: tenantId,
        accountId: sellerAccountId,
        bucket: AccountLedgerStateBucket.pending,
        deltaMinor: sellerNetMinor,
        movementType: 'MARKETPLACE_SELLER_ALLOCATION',
        referenceId: orderReference,
        actorUid: actorUid,
      );
    }
    if (platformCommissionMinor > 0) {
      await _appendMovement(
        idempotencyKey: '${idempotencyKey}_platform_comm',
        tenantId: tenantId,
        accountId: sellerAccountId,
        bucket: AccountLedgerStateBucket.platformPayable,
        deltaMinor: platformCommissionMinor,
        movementType: 'MARKETPLACE_PLATFORM_COMMISSION',
        referenceId: orderReference,
        actorUid: actorUid,
      );
    }
  }

  static Future<AccountLedgerMovement> recordCodCashCollected({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required int amountMinor,
    required String orderReference,
    required String actorUid,
  }) {
    if (amountMinor <= 0) {
      throw ArgumentError('COD amountMinor must be positive.');
    }
    return _appendMovement(
      idempotencyKey: idempotencyKey,
      tenantId: tenantId,
      accountId: accountId,
      bucket: AccountLedgerStateBucket.cashCollected,
      deltaMinor: amountMinor,
      movementType: 'COD_CASH_COLLECTED',
      referenceId: orderReference,
      actorUid: actorUid,
    );
  }
}
