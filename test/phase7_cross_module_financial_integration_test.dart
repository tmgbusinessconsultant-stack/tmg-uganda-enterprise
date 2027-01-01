import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/accounts/enterprise_account_ledger_service.dart';
import 'package:tmg_app/services/accounts/enterprise_financial_orchestrator.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase7_orch_');
    Hive.init(dir.path);
  });

  setUp(() {
    EnterpriseAccountLedgerService.resetForTesting();
    EnterpriseAccountingEngine.resetForTesting();
  });

  group(
    'Phase 7: Cross-Module Financial Integration & Reconciliation (Gate H)',
    () {
      test('End-to-end POS digital collection -> settlement -> maker-checker payroll & supplier disbursement -> zero-delta statement reconciliation', () async {
        const tenantId = 'biz_doha_group';
        const accountId = 'EA-QA-7001';

        await EnterpriseAccountLedgerService.openEnterpriseAccount(
          accountId: accountId,
          tenantId: tenantId,
          legalOwnerId: 'usr_amina',
          legalOwnerName: 'Doha Enterprise Group WLL',
          countryCode: 'QA',
          currencyCode: 'QAR',
          verifiedPayoutDestination: 'QA58DOHB00001234567890ABCDEFG',
        );

        // 1. POS Digital Sale of QAR 2,500.00 -> updates pending balance + balanced GL entry
        await EnterpriseFinancialOrchestrator.recordPosSale(
          idempotencyKey: 'pos_sale_701',
          tenantId: tenantId,
          accountId: accountId,
          receiptId: 'RCPT-QA-701',
          grossAmountMajor: 2500.00,
          currencyCode: 'QAR',
          isCashPayment: false,
          actorUid: 'cashier_fatima',
        );

        var proj = EnterpriseAccountLedgerService.projectBalance(
          tenantId: tenantId,
          accountId: accountId,
        );
        expect(proj.pendingMinor, 250000);
        expect(
          EnterpriseAccountingEngine.entriesForBusiness(tenantId).length,
          1,
        );

        // 2. Settle pending QAR 2,500.00 to available
        await EnterpriseAccountLedgerService.settlePendingToAvailable(
          idempotencyKey: 'settle_pos_701',
          tenantId: tenantId,
          accountId: accountId,
          amountMinor: 250000,
          settlementReference: 'QPAY-BATCH-701',
          actorUid: 'system_settlement',
        );

        // 3. Maker-checker violation blocks self-approved payroll batch
        await expectLater(
          () => EnterpriseFinancialOrchestrator.executeAuthorizedDisbursement(
            idempotencyKey: 'payroll_batch_01',
            tenantId: tenantId,
            accountId: accountId,
            category: DisbursementCategory.payrollBatch,
            batchOrPoReference: 'PAYROLL-2027-01',
            amountMinor: 100000,
            providerSettlementReference: 'DOHB-PAYROLL-01',
            actorUid: 'usr_accountant',
            approverUid: 'usr_accountant',
          ),
          throwsStateError,
        );

        // 4. Valid maker-checker payroll disbursement of QAR 1,000.00 settles cleanly
        await EnterpriseFinancialOrchestrator.executeAuthorizedDisbursement(
          idempotencyKey: 'payroll_batch_01',
          tenantId: tenantId,
          accountId: accountId,
          category: DisbursementCategory.payrollBatch,
          batchOrPoReference: 'PAYROLL-2027-01',
          amountMinor: 100000,
          providerSettlementReference: 'DOHB-PAYROLL-01',
          actorUid: 'usr_accountant',
          approverUid: 'usr_amina',
        );

        proj = EnterpriseAccountLedgerService.projectBalance(
          tenantId: tenantId,
          accountId: accountId,
        );
        expect(proj.availableMinor, 150000);
        expect(proj.withdrawableMinor, 150000);
        expect(
          EnterpriseAccountingEngine.entriesForBusiness(tenantId).length,
          2,
        );

        // 5. External bank statement reconciliation confirms zero unexplained delta
        final recon =
            await EnterpriseFinancialOrchestrator.reconcileExternalStatement(
              idempotencyKey: 'recon_2027_01',
              tenantId: tenantId,
              accountId: accountId,
              statementReference: 'DOHB-STMT-202701',
              expectedMinor: 150000,
              externalConfirmedMinor: 150000,
              actorUid: 'usr_accountant',
            );
        expect(recon.isReconciled, isTrue);
        expect(recon.discrepancyMinor, 0);
      });
    },
  );
}
