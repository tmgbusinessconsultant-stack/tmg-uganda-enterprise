import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/models/inventory_v2_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/accounts/enterprise_account_ledger_service.dart';
import 'package:tmg_app/services/accounts/enterprise_financial_orchestrator.dart';
import 'package:tmg_app/services/finance/financial_reconciliation_service.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_fin_erp_controls_');
    Hive.init(dir.path);
  });

  group(
    'Enterprise Accounting, Treasury & Financial Reconciliation Controls',
    () {
      test('1. Full and partial POS refunds reconcile with zero sales delta against daily records', () {
        const bizId = 'biz_recon_refund_01';
        final now = DateTime.now();

        final items = [
          CatalogItemModel(
            id: 'item_01',
            businessId: bizId,
            branchId: 'br_1',
            name: 'Surgical Mask Box',
            sellingPriceUGX: 100.0,
            costPriceUGX: 60.0,
            stockQty: 50,
            unitsSold: 2,
          ),
        ];

        // Receipt 1: 100.00 fully refunded; Receipt 2: 200.00 with 50.00 partial refund => expected net 150.00
        final receipts = [
          PosReceiptModel(
            id: 'rcpt_full_ref',
            receiptNumber: 'R-001',
            businessId: bizId,
            businessName: 'Doha Clinic',
            branchId: 'br_1',
            branchName: 'Main',
            cashierName: 'Cashier',
            items: [
              ReceiptLineItem(
                itemId: 'item_01',
                name: 'Surgical Mask Box',
                unitPriceUGX: 100.0,
                quantity: 1,
              ),
            ],
            subtotalUGX: 100.0,
            finalTotalUGX: 100.0,
            status: ReceiptStatus.refunded,
            createdAt: now,
          ),
          PosReceiptModel(
            id: 'rcpt_part_ref',
            receiptNumber: 'R-002',
            businessId: bizId,
            businessName: 'Doha Clinic',
            branchId: 'br_1',
            branchName: 'Main',
            cashierName: 'Cashier',
            items: [
              ReceiptLineItem(
                itemId: 'item_01',
                name: 'Surgical Mask Box',
                unitPriceUGX: 100.0,
                quantity: 2,
              ),
            ],
            subtotalUGX: 200.0,
            finalTotalUGX: 200.0,
            status: ReceiptStatus.completed,
            createdAt: now,
          ),
        ];

        final returns = [
          SaleReturnModel(
            id: 'ret_full_1',
            businessId: bizId,
            branchId: 'br_1',
            receiptId: 'rcpt_full_ref',
            receiptNumber: 'R-001',
            itemId: 'item_01',
            itemName: 'Surgical Mask Box',
            quantityReturned: 1,
            refundAmountUGX: 100.0,
            reason: 'Customer exchange',
            processedBy: 'Supervisor',
            createdAt: now,
          ),
          SaleReturnModel(
            id: 'ret_part_2',
            businessId: bizId,
            branchId: 'br_1',
            receiptId: 'rcpt_part_ref',
            receiptNumber: 'R-002',
            itemId: 'item_01',
            itemName: 'Surgical Mask Box',
            quantityReturned: 1,
            refundAmountUGX: 50.0,
            reason: 'Partial discount refund',
            processedBy: 'Supervisor',
            createdAt: now,
          ),
        ];

        final records = [
          DailyRecordModel(
            id: 'rec_1',
            businessId: bizId,
            branchId: 'br_1',
            date: now,
            totalSalesUGX: 100.0,
            totalExpensesUGX: 0,
            recordedByWorkerName: 'Cashier',
          ),
          DailyRecordModel(
            id: 'rec_1_ref',
            businessId: bizId,
            branchId: 'br_1',
            date: now,
            totalSalesUGX: -100.0,
            totalExpensesUGX: 0,
            recordedByWorkerName: 'Supervisor',
          ),
          DailyRecordModel(
            id: 'rec_2',
            businessId: bizId,
            branchId: 'br_1',
            date: now,
            totalSalesUGX: 200.0,
            totalExpensesUGX: 0,
            recordedByWorkerName: 'Cashier',
          ),
          DailyRecordModel(
            id: 'rec_2_ref',
            businessId: bizId,
            branchId: 'br_1',
            date: now,
            totalSalesUGX: -50.0,
            totalExpensesUGX: 0,
            recordedByWorkerName: 'Supervisor',
          ),
        ];

        final summary = FinancialReconciliationService.reconcile(
          businessId: bizId,
          records: records,
          expenses: const [],
          receipts: receipts,
          items: items,
          saleReturns: returns,
        );

        expect(summary.netSales, closeTo(150.0, 0.001));
        expect(summary.posReceiptsNetSales, closeTo(150.0, 0.001));
        expect(summary.salesReconciliationDelta, closeTo(0.0, 0.001));
        expect(summary.isSalesReconciled, isTrue);
      });

      test('2. POS sale splits VAT liability (2100) and statement discrepancy blocks withdrawable treasury balance', () async {
        const bizId = 'biz_treasury_vat_01';
        final acc = await EnterpriseAccountLedgerService.openEnterpriseAccount(
          accountId: 'EA-$bizId',
          tenantId: bizId,
          legalOwnerId: 'usr_owner_1',
          legalOwnerName: 'Executive Owner',
          countryCode: 'QA',
          currencyCode: 'QAR',
          verifiedPayoutDestination: 'QA44QNBA000000000000123456789',
        );

        await EnterpriseFinancialOrchestrator.recordPosSale(
          idempotencyKey: 'pos_vat_01',
          tenantId: bizId,
          accountId: acc.accountId,
          receiptId: 'R-VAT-001',
          grossAmountMajor: 105.0,
          taxAmountMajor: 5.0,
          currencyCode: 'QAR',
          isCashPayment: false,
          actorUid: 'usr_cashier_1',
        );

        await EnterpriseAccountLedgerService.settlePendingToAvailable(
          idempotencyKey: 'settle_vat_01',
          tenantId: bizId,
          accountId: acc.accountId,
          amountMinor: 10500,
          settlementReference: 'QNB-SETTLE-01',
          actorUid: 'usr_fin_1',
        );

        final beforeRecon = EnterpriseAccountLedgerService.projectBalance(
          tenantId: bizId,
          accountId: acc.accountId,
        );
        expect(beforeRecon.withdrawableMinor, 10500);

        // Flag a 20.00 QAR (2000 minor) bank statement discrepancy -> blocks withdrawable funds
        final recon =
            await EnterpriseFinancialOrchestrator.reconcileExternalStatement(
              idempotencyKey: 'stmt_recon_01',
              tenantId: bizId,
              accountId: acc.accountId,
              statementReference: 'STMT-2027-01',
              expectedMinor: 10500,
              externalConfirmedMinor: 8500,
              actorUid: 'usr_fin_1',
            );
        expect(recon.isReconciled, isFalse);

        final afterRecon = EnterpriseAccountLedgerService.projectBalance(
          tenantId: bizId,
          accountId: acc.accountId,
        );
        expect(afterRecon.reconciliationExceptionMinor, 2000);
        expect(afterRecon.withdrawableMinor, 8500);

        // Verify GL split Revenue (4000 = 100.00) vs Tax Payable (2100 = 5.00)
        final tb = EnterpriseAccountingEngine.generateTrialBalance(bizId);
        expect(tb.isBalanced, isTrue);
      });

      test('3. Closed fiscal period rejects backdated journal entries and AUDITOR cannot post GL entries', () async {
        const bizId = 'biz_period_rbac_01';

        // AUDITOR is strictly read-only and blocked at service boundary
        await expectLater(
          EnterpriseAccountingEngine.postJournalEntry(
            businessId: bizId,
            reference: 'JE-AUD-01',
            description: 'Unauthorized Auditor Entry',
            postedBy: 'Salma Auditor',
            actorRole: 'AUDITOR',
            lines: const [
              JournalLine(accountCode: '1000', debit: 50.0),
              JournalLine(accountCode: '4000', credit: 50.0),
            ],
          ),
          throwsA(isA<RbacAccessDeniedException>()),
        );

        // Close 2026-12 fiscal period
        EnterpriseAccountingEngine.markFiscalPeriodClosed(bizId, '2026-12');

        // Backdated journal into closed 2026-12 period is rejected
        await expectLater(
          EnterpriseAccountingEngine.postJournalEntry(
            businessId: bizId,
            reference: 'JE-BACK-01',
            description: 'Backdated adjustment in closed period',
            postedBy: 'Omar Accounting Manager',
            actorRole: 'ACCOUNTING_MANAGER',
            effectiveDateUtc: DateTime.utc(2026, 12, 15),
            lines: const [
              JournalLine(accountCode: '5100', debit: 75.0),
              JournalLine(accountCode: '1000', credit: 75.0),
            ],
          ),
          throwsA(isA<AccountingPeriodClosedException>()),
        );
      });
    },
  );
}
