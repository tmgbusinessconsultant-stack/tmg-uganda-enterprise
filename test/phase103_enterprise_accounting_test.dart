import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_accounting_ledger_card.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase103_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (e) {
      // Ignore close error on Windows
    }
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (e) {
      // Ignore temp folder lock on Windows
    }
  });

  setUp(() {
    EnterpriseAccountingEngine.resetForTesting();
  });
  group('Phase 10.3 (v3.73.0): Double-Entry Accounting & Financial Statements', () {
    test(
      '1. Enforces double-entry balance and rejects unbalanced journal entries',
      () async {
        const bizId = 'biz_phase103_guard';
        expect(
          () => EnterpriseAccountingEngine.postJournalEntry(
            businessId: bizId,
            reference: 'BAD-1',
            description: 'Unbalanced entry',
            postedBy: 'Accountant',
            lines: const [
              JournalLine(accountCode: '1000', debit: 1000),
              JournalLine(accountCode: '4000', credit: 900),
            ],
          ),
          throwsA(isA()),
        );
      },
    );
    test('2. Generates balanced Trial Balance, P&L, Balance Sheet, Cash Flow & closes Fiscal Period', () async {
      const bizId = 'biz_phase103_statements';
      // 1. Owner capital injection
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'CAP-01',
        description: 'Initial Owner Capital',
        postedBy: 'Director Tariq',
        lines: const [
          JournalLine(accountCode: '1000', debit: 50000),
          JournalLine(accountCode: '3000', credit: 50000),
        ],
      );
      // 2. Cash revenue
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'SAL-01',
        description: 'Doha Flagship Sales',
        postedBy: 'Cashier',
        lines: const [
          JournalLine(accountCode: '1000', debit: 12000),
          JournalLine(accountCode: '4000', credit: 12000),
        ],
      );
      // 3. Operating expense
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'EXP-01',
        description: 'Store Rent & Utilities',
        postedBy: 'Accountant',
        lines: const [
          JournalLine(accountCode: '5100', debit: 4000),
          JournalLine(accountCode: '1000', credit: 4000),
        ],
      );
      final tb = EnterpriseAccountingEngine.generateTrialBalance(bizId);
      expect(tb.isBalanced, isTrue);
      expect(tb.totalDebits, 62000);
      expect(tb.totalCredits, 62000);
      final pnl = EnterpriseAccountingEngine.generateIncomeStatement(bizId);
      expect(pnl.totalRevenue, 12000);
      expect(pnl.totalExpenses, 4000);
      expect(pnl.netIncome, 8000);
      final bs = EnterpriseAccountingEngine.generateBalanceSheet(bizId);
      expect(bs.isBalanced, isTrue);
      expect(bs.totalAssets, 58000);
      expect(bs.totalEquity, 58000);
      final cf = EnterpriseAccountingEngine.generateCashFlowStatement(bizId);
      expect(cf.cashInflows, 62000);
      expect(cf.cashOutflows, 4000);
      expect(cf.netCashFlow, 58000);
      // Close fiscal period -> transfers 8,000 Net Income to 3100 Retained Earnings
      final closing = await EnterpriseAccountingEngine.closeFiscalPeriod(
        businessId: bizId,
        fiscalLabel: 'FY2026',
        closedBy: 'Director Tariq',
      );
      expect(closing, isNotNull);
      expect(closing!.isClosingEntry, isTrue);
      final pnlAfterClose = EnterpriseAccountingEngine.generateIncomeStatement(
        bizId,
      );
      expect(pnlAfterClose.netIncome, 0);
      final bsAfterClose = EnterpriseAccountingEngine.generateBalanceSheet(
        bizId,
      );
      expect(bsAfterClose.isBalanced, isTrue);
      expect(bsAfterClose.totalEquity, 58000);
    });
    testWidgets(
      '3. EnterpriseAccountingLedgerCard renders Trial Balance, P&L, BS & Post Journal button',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseAccountingLedgerCard(
                  businessId: 'biz_phase103_ui',
                  bossName: 'Boss Tariq',
                  currencyCode: 'QAR',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('enterprise_accounting_ledger_card')),
          findsOneWidget,
        );
        expect(find.text('GL BALANCED'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('post_sample_gl_sale_btn')),
          findsOneWidget,
        );
      },
    );
  });
}
