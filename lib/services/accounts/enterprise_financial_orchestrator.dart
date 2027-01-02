import '../../core/config/country_pack_registry.dart';
import '../accounting/enterprise_accounting_engine.dart';
import 'enterprise_account_ledger_service.dart';

enum DisbursementCategory {
  payrollBatch,
  supplierPoPayment,
  deliveryPartnerPayout,
}

class StatementReconciliationReport {
  final String tenantId;
  final String accountId;
  final String statementReference;
  final String currencyCode;
  final int expectedMinor;
  final int externalConfirmedMinor;
  final int discrepancyMinor;
  final bool isReconciled;

  const StatementReconciliationReport({
    required this.tenantId,
    required this.accountId,
    required this.statementReference,
    required this.currencyCode,
    required this.expectedMinor,
    required this.externalConfirmedMinor,
    required this.discrepancyMinor,
    required this.isReconciled,
  });
}

/// Phase 7: Connects POS, Marketplace, Payroll, Procurement, Delivery/COD,
/// and External Bank/Provider Reconciliation to EnterpriseAccountLedgerService
/// and EnterpriseAccountingEngine with strict minor-unit precision & idempotency.
class EnterpriseFinancialOrchestrator {
  /// 1. POS Sale -> Enterprise Account (cashCollected vs pending digital) + Balanced GL Entry
  static Future<void> recordPosSale({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required String receiptId,
    required double grossAmountMajor,
    double taxAmountMajor = 0.0,
    required String currencyCode,
    required bool isCashPayment,
    required String actorUid,
  }) async {
    final currency = CountryPackRegistry.currencyFor(currencyCode);
    final amountMinor = currency.toMinorUnits(grossAmountMajor);
    if (amountMinor <= 0) {
      throw ArgumentError('POS sale amount must be positive.');
    }

    if (isCashPayment) {
      await EnterpriseAccountLedgerService.recordCodCashCollected(
        idempotencyKey: '${idempotencyKey}_pos_cash',
        tenantId: tenantId,
        accountId: accountId,
        amountMinor: amountMinor,
        orderReference: receiptId,
        actorUid: actorUid,
      );
    } else {
      await EnterpriseAccountLedgerService.recordPendingCollection(
        idempotencyKey: '${idempotencyKey}_pos_digital',
        tenantId: tenantId,
        accountId: accountId,
        amountMinor: amountMinor,
        referenceId: receiptId,
        actorUid: actorUid,
      );
    }

    final taxMinor = taxAmountMajor > 0
        ? currency.toMinorUnits(taxAmountMajor).clamp(0, amountMinor)
        : 0;
    final netRevenueMinor = amountMinor - taxMinor;
    final majorForGl = currency.fromMinorUnits(amountMinor);
    final netRevenueMajor = currency.fromMinorUnits(netRevenueMinor);
    final taxMajor = currency.fromMinorUnits(taxMinor);
    await EnterpriseAccountingEngine.postJournalEntry(
      businessId: tenantId,
      reference: receiptId,
      description: isCashPayment
          ? 'POS Cash Sale ($receiptId)'
          : 'POS Digital Payment ($receiptId)',
      postedBy: actorUid,
      idempotencyKey: '${idempotencyKey}_gl',
      lines: [
        JournalLine(
          accountCode: isCashPayment ? '1000' : '1100',
          debit: majorForGl,
          memo: isCashPayment ? 'POS Cash Drawer' : 'Digital Clearing',
        ),
        if (netRevenueMinor > 0)
          JournalLine(
            accountCode: '4000',
            credit: netRevenueMajor,
            memo: 'POS Net Sales Revenue',
          ),
        if (taxMinor > 0)
          JournalLine(
            accountCode: '2100',
            credit: taxMajor,
            memo: 'Sales Tax / VAT Payable',
          ),
      ],
    );
  }

  /// 2. Authorized Payroll / Supplier / Delivery Disbursement -> Reserve -> Settle -> GL Entry
  static Future<void> executeAuthorizedDisbursement({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required DisbursementCategory category,
    required String batchOrPoReference,
    required int amountMinor,
    required String providerSettlementReference,
    required String actorUid,
    required String approverUid,
  }) async {
    if (actorUid.trim().isEmpty || approverUid.trim().isEmpty) {
      throw ArgumentError(
        'Verified actorUid and approverUid are required for disbursements.',
      );
    }
    if (actorUid.trim() == approverUid.trim()) {
      throw StateError(
        'Maker-checker violation: preparer cannot self-approve disbursement.',
      );
    }

    final acc = EnterpriseAccountLedgerService.accountById(accountId);
    if (acc == null || acc.tenantId != tenantId.trim()) {
      throw StateError('Enterprise account not found or tenant mismatch.');
    }
    final currency = CountryPackRegistry.currencyFor(acc.currencyCode);

    await EnterpriseAccountLedgerService.placeReservation(
      idempotencyKey: '${idempotencyKey}_reserve',
      tenantId: tenantId,
      accountId: accountId,
      amountMinor: amountMinor,
      referenceId: batchOrPoReference,
      actorUid: actorUid,
      approverUid: approverUid,
    );

    await EnterpriseAccountLedgerService.executeReservedPayout(
      idempotencyKey: '${idempotencyKey}_settle',
      tenantId: tenantId,
      accountId: accountId,
      amountMinor: amountMinor,
      providerSettlementReference: providerSettlementReference,
      actorUid: actorUid,
      approverUid: approverUid,
    );

    final majorForGl = currency.fromMinorUnits(amountMinor);
    final debitAcct = switch (category) {
      DisbursementCategory.payrollBatch => '5000',
      DisbursementCategory.supplierPoPayment => '2000',
      DisbursementCategory.deliveryPartnerPayout => '5000',
    };

    await EnterpriseAccountingEngine.postJournalEntry(
      businessId: tenantId,
      reference: batchOrPoReference,
      description: '${category.name} settled via $providerSettlementReference',
      postedBy: approverUid,
      idempotencyKey: '${idempotencyKey}_gl',
      lines: [
        JournalLine(
          accountCode: debitAcct,
          debit: majorForGl,
          memo: '${category.name} obligation settled',
        ),
        JournalLine(
          accountCode: '1000',
          credit: majorForGl,
          memo: 'Enterprise Account payout ($providerSettlementReference)',
        ),
      ],
    );
  }

  /// 3. External Bank / Provider Statement Reconciliation (Gate H)
  static Future<StatementReconciliationReport> reconcileExternalStatement({
    required String idempotencyKey,
    required String tenantId,
    required String accountId,
    required String statementReference,
    required int expectedMinor,
    required int externalConfirmedMinor,
    required String actorUid,
  }) async {
    final proj = EnterpriseAccountLedgerService.projectBalance(
      tenantId: tenantId,
      accountId: accountId,
    );
    final discrepancy = externalConfirmedMinor - expectedMinor;
    if (discrepancy != 0) {
      await EnterpriseAccountLedgerService.recordReconciliationException(
        idempotencyKey: '${idempotencyKey}_recon_hold',
        tenantId: tenantId,
        accountId: accountId,
        discrepancyMinor: discrepancy.abs(),
        statementReference: 'RECON-EXCEPTION:$statementReference',
        actorUid: actorUid,
      );
    }
    return StatementReconciliationReport(
      tenantId: tenantId,
      accountId: accountId,
      statementReference: statementReference.trim(),
      currencyCode: proj.currencyCode,
      expectedMinor: expectedMinor,
      externalConfirmedMinor: externalConfirmedMinor,
      discrepancyMinor: discrepancy,
      isReconciled: discrepancy == 0,
    );
  }
}
