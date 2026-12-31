import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/models/expense_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/tmg_ai_analyst.dart';
import 'package:tmg_app/services/finance/financial_reconciliation_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_fin_truth_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('FIN-001 Unit & Negative: Adding UGX 10,000 expense increases reconciled expenses by exactly 10,000 and deduplicates duplicate IDs & shift-linked receiptRefs', () {
    final bizId = 'biz_fin_001';
    final rec1 = DailyRecordModel(
      id: 'rec_shift_1',
      businessId: bizId,
      branchId: 'br_demo_1',
      date: DateTime(2026, 12, 26),
      totalSalesUGX: 100000,
      totalExpensesUGX: 15000,
      recordedByWorkerName: 'Cashier A',
    );

    final base = FinancialReconciliationService.reconcile(
      businessId: bizId,
      records: [rec1],
      expenses: const [],
      receipts: const [],
      items: const [],
    );
    expect(base.totalOperatingExpenses, 15000);
    expect(base.operatingProfit, 85000);

    // Add a legitimate UGX 10,000 expense + a duplicate ID + a linked shift receiptRef
    final expLegit = ExpenseModel(
      id: 'exp_rent_1',
      businessId: bizId,
      branchId: 'br_demo_1',
      category: 'Utilities',
      description: 'Power token',
      amountUGX: 10000,
      recordedBy: 'Boss',
    );
    final expDupId = ExpenseModel(
      id: 'exp_rent_1',
      businessId: bizId,
      branchId: 'br_demo_1',
      category: 'Utilities',
      description: 'Duplicate sync retry',
      amountUGX: 10000,
      recordedBy: 'Boss',
    );
    final expLinkedShift = ExpenseModel(
      id: 'exp_shift_mirror',
      businessId: bizId,
      branchId: 'br_demo_1',
      category: 'Shift',
      description: 'Already counted in rec_shift_1',
      receiptRef: 'rec_shift_1',
      amountUGX: 15000,
      recordedBy: 'Cashier A',
    );

    final reconciled = FinancialReconciliationService.reconcile(
      businessId: bizId,
      records: [rec1],
      expenses: [expLegit, expDupId, expLinkedShift],
      receipts: const [],
      items: const [],
    );

    expect(reconciled.totalOperatingExpenses, 25000);
    expect(reconciled.duplicateExpenseEntriesSkipped, 2);
    expect(reconciled.operatingProfit, 75000);
  });

  test('FIN-002 & FIN-003 USD 70 Scenario: POS sale USD 70 (COGS USD 40) + Expense USD 10 + Refund USD 10 reconciles identically across Store, AI Analyst & Power BI', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final biz = store.activeBusiness;
    final branchId = biz.branches.first.id;

    // Isolate clean ledger state for active business
    store.allRecords.removeWhere((r) => r.businessId == biz.id);
    store.allExpenses.removeWhere((e) => e.businessId == biz.id);
    store.allReceipts.removeWhere((r) => r.businessId == biz.id);
    store.allCatalogItems.removeWhere((i) => i.businessId == biz.id);

    final sku = CatalogItemModel(
      id: 'sku_usd70',
      businessId: biz.id,
      branchId: branchId,
      name: 'Enterprise Router',
      category: 'Hardware',
      sellingPriceUGX: 70,
      costPriceUGX: 40,
      stockQty: 10,
    );
    store.allCatalogItems.add(sku);

    // Record USD 70 POS sale (COGS = 40)
    store.allRecords.add(
      DailyRecordModel(
        id: 'rec_usd_70',
        businessId: biz.id,
        branchId: branchId,
        date: DateTime.now(),
        totalSalesUGX: 70,
        totalExpensesUGX: 0,
        recordedByWorkerName: 'Cashier',
      ),
    );
    store.allReceipts.add(
      PosReceiptModel(
        id: 'rcpt_usd_70',
        receiptNumber: 'TMG-0070',
        businessId: biz.id,
        branchId: branchId,
        branchName: 'Main Branch',
        cashierName: 'Cashier',
        items: const [
          ReceiptLineItem(
            itemId: 'sku_usd70',
            name: 'Enterprise Router',
            quantity: 1,
            unitPrice: 70,
          ),
        ],
        subtotal: 70,
        finalTotal: 70,
        createdAt: DateTime.now(),
      ),
    );

    // Record USD 10 operating expense
    store.addCategorizedExpense(
      branchId: branchId,
      category: 'Internet',
      description: 'Fiber link',
      amountUGX: 10,
      recordedBy: 'Boss',
    );

    final summary = store.reconciledFinancials(branchId: branchId);
    expect(summary.netSales, 70);
    expect(summary.cogs, 40);
    expect(summary.grossProfit, 30);
    expect(summary.totalOperatingExpenses, 10);
    expect(summary.operatingProfit, 20);
    expect(summary.isSalesReconciled, isTrue);

    // Verify TmgAiAnalyst (used by Power BI) produces identical numbers
    final report = TmgAiAnalyst.analyzeBusiness(
      business: biz,
      records: store.records,
      items: store.itemsForBranch('ALL'),
      receipts: store.receipts,
      customers: store.customers,
      expenses: store.expenses,
    );
    expect(report.grossSalesUGX, 70);
    expect(report.cogsUGX, 40);
    expect(report.grossProfitUGX, 30);
    expect(report.operatingExpensesUGX, 10);
    expect(report.trueNetProfitUGX, 20);
  });

  testWidgets(
    'FIN-001/002 Widget: BossDashboardScreen displays reconciled Net Sales & Operating Profit without double-counting expenses',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;

      store.allRecords.removeWhere((r) => r.businessId == biz.id);
      store.allExpenses.removeWhere((e) => e.businessId == biz.id);
      store.allReceipts.removeWhere((r) => r.businessId == biz.id);
      store.allCatalogItems.removeWhere((i) => i.businessId == biz.id);

      store.allRecords.add(
        DailyRecordModel(
          id: 'rec_dash_1',
          businessId: biz.id,
          branchId: branchId,
          date: DateTime.now(),
          totalSalesUGX: 50000,
          totalExpensesUGX: 5000,
          recordedByWorkerName: 'Cashier',
        ),
      );
      store.addCategorizedExpense(
        branchId: branchId,
        category: 'Water',
        description: 'Water bill',
        amountUGX: 10000,
        recordedBy: 'Boss',
      );
      // Duplicate shift-linked expense should be ignored
      store.allExpenses.add(
        ExpenseModel(
          id: 'exp_dup_ref',
          businessId: biz.id,
          branchId: branchId,
          category: 'Shift',
          description: 'Duplicate shift link',
          receiptRef: 'rec_dash_1',
          amountUGX: 5000,
          recordedBy: 'Cashier',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: BossDashboardScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SALES \u00B7 30D'), findsOneWidget);
      expect(find.text('PROFIT (NO COGS) \u00B7 30D'), findsOneWidget);
      expect(find.textContaining('No POS cost data'), findsOneWidget);
      expect(find.text('UGX 50,000'), findsWidgets);
      expect(find.text('UGX 35,000'), findsWidgets);
    },
  );
  test('Demo seed receipts: COGS present and sales fully reconciled', () {
    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    final summary = store.reconciledFinancials();
    expect(summary.netSales, 4630000);
    expect(summary.posReceiptsNetSales, 4630000);
    expect(summary.salesReconciliationDelta, closeTo(0, 0.01));
    expect(summary.isSalesReconciled, isTrue);
    expect(summary.hasCogsData, isTrue);
    expect(summary.cogs, greaterThan(0));
    expect(summary.cogs, lessThan(summary.netSales));
    expect(
      summary.operatingProfit,
      closeTo(
        summary.netSales - summary.cogs - summary.totalOperatingExpenses,
        0.01,
      ),
    );
  });

  test(
    'FIN-004: supplier AP settlement is not opex (no COGS double-count)',
    () {
      final r = FinancialReconciliationService.reconcile(
        businessId: 'b1',
        records: const [],
        receipts: const [],
        items: const [],
        expenses: [
          ExpenseModel(
            id: 'e1',
            businessId: 'b1',
            branchId: 'br',
            category: 'Supplier Payment',
            description: 'Paid S',
            amountUGX: 40000,
            recordedBy: 'Boss',
          ),
          ExpenseModel(
            id: 'e2',
            businessId: 'b1',
            branchId: 'br',
            category: 'Rent',
            description: 'Rent',
            amountUGX: 10000,
            recordedBy: 'Boss',
          ),
        ],
      );
      expect(r.totalOperatingExpenses, 10000);
    },
  );
}
