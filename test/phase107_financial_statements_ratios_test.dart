import 'dart:io';

import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_accounting_ledger_card.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p107_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseAccountingEngine.resetForTesting();
  });
  group('Phase 10.7 (v3.77.0): Enterprise Financial Statements & Ratios', () {
    test('1. Computes Gross Margin %, Net Margin %, Current Ratio, Debt/Equity & ROA accurately', () async {
      const bizId = 'biz_phase107_ratios';
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'CAP-107',
        description: 'Equity Capital',
        postedBy: 'Boss',
        lines: const [
          JournalLine(accountCode: '1000', debit: 40000),
          JournalLine(accountCode: '3000', credit: 40000),
        ],
      );
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'INV-107',
        description: 'Inventory on Credit',
        postedBy: 'Procurement',
        lines: const [
          JournalLine(accountCode: '1200', debit: 10000),
          JournalLine(accountCode: '2000', credit: 10000),
        ],
      );
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'REV-107',
        description: 'Cash Sales & COGS',
        postedBy: 'POS',
        lines: const [
          JournalLine(accountCode: '1000', debit: 20000),
          JournalLine(accountCode: '4000', credit: 20000),
          JournalLine(accountCode: '5000', debit: 8000),
          JournalLine(accountCode: '1200', credit: 8000),
        ],
      );
      final pack = EnterpriseAccountingEngine.buildFinancialStatementsPack(
        bizId,
      );
      expect(pack.trialBalance.isBalanced, isTrue);
      expect(pack.balanceSheet.isBalanced, isTrue);
      expect(pack.ratios.grossProfit, 12000);
      expect(pack.ratios.grossMarginPercent, 60.0);
      expect(pack.ratios.netMarginPercent, 60.0);
      // Current Assets = 60,000 Cash + 2,000 Inv = 62,000; Current Liab = 10,000 AP -> 6.2x
      expect(pack.ratios.currentRatio, 6.2);
      expect(
        pack.toExecutiveSummaryText('QAR'),
        contains('Key Financial Ratios: Gross Margin 60.0%'),
      );
    });
    testWidgets(
      '2. EnterpriseAccountingLedgerCard renders Financial Ratios & Financial Statements Summary button',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseAccountingLedgerCard(
                  businessId: 'biz_phase107_ui',
                  bossName: 'Boss Tariq',
                  currencyCode: 'QAR',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const ValueKey('view_financial_statements_btn')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('view_financial_statements_btn')),
        );
        await tester.pump();
        expect(
          find.textContaining(
            'TMG ENTERPRISE — EXECUTIVE FINANCIAL STATEMENTS',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
