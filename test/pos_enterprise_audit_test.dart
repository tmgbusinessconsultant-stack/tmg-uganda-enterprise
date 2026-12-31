import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/retail/pos_receipts_customers_sheet.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/pos/pos_receipt_security_service.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_pos_enterprise_audit_');
    Hive.init(dir.path);
  });

  TmgStore createSeededStore() {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final biz = store.activeBusiness;
    final branch = biz.branches.first;
    final w0 = branch.workers.first;
    branch.workers[0] = WorkerModel(
      id: w0.id,
      name: 'Amina Cashier',
      branchId: branch.id,
      pin: '4829',
      role: 'CASHIER',
    );
    branch.workers.add(
      WorkerModel(
        id: 'sup_br1',
        name: 'Sarah Supervisor',
        branchId: branch.id,
        pin: '8264',
        role: 'SUPERVISOR',
      ),
    );
    store.loginAsWorker(businessId: biz.id, branchId: branch.id, pin: '4829');
    return store;
  }

  group('POS Enterprise Security, Tax & Signature Audit', () {
    test('1. Tax-exclusive and tax-inclusive calculations match 2-decimal precision', () {
      final exclusive = PosReceiptSecurityService.calculateTaxBreakdown(
        netAfterDiscount: 200.0,
        taxRatePercent: 18.0,
        taxInclusive: false,
      );
      expect(exclusive.taxableBase, 200.0);
      expect(exclusive.taxAmount, 36.0);
      expect(exclusive.grossTotal, 236.0);

      final inclusive = PosReceiptSecurityService.calculateTaxBreakdown(
        netAfterDiscount: 118.0,
        taxRatePercent: 18.0,
        taxInclusive: true,
      );
      expect(inclusive.taxableBase, 100.0);
      expect(inclusive.taxAmount, 18.0);
      expect(inclusive.grossTotal, 118.0);
    });

    test('2. Tamper-evident SHA-256 signature detects altered receipt totals', () {
      final now = DateTime.utc(2026, 12, 5, 10, 0);
      final sig = PosReceiptSecurityService.computeReceiptSignature(
        receiptNumber: 'TMG-202612-0001',
        businessId: 'biz_doha_01',
        branchId: 'br_main',
        currencyCode: 'QAR',
        subtotal: 500.0,
        discount: 50.0,
        taxAmount: 0.0,
        finalTotal: 450.0,
        createdAt: now,
      );
      final authentic = PosReceiptModel(
        id: 'rec_1',
        receiptNumber: 'TMG-202612-0001',
        businessId: 'biz_doha_01',
        businessName: 'Doha Hypermarket WLL',
        branchId: 'br_main',
        branchName: 'West Bay Branch',
        cashierName: 'Amina',
        customerPhone: '+9745550101',
        items: const [
          ReceiptLineItem(itemId: 'i1', name: 'Olive Oil 1L', quantity: 5, unitPriceUGX: 100.0),
        ],
        subtotalUGX: 500.0,
        discountUGX: 50.0,
        finalTotalUGX: 450.0,
        currencyCode: 'QAR',
        receiptSignature: sig,
        createdAt: now,
      );
      expect(authentic.hasValidSignature, isTrue);
      expect(authentic.maskedCustomerPhone, '+974 **** 0101');
      final tampered = PosReceiptModel.fromMap({
        ...authentic.toMap(),
        'finalTotalUGX': 150.0,
      });
      expect(tampered.hasValidSignature, isFalse);
    });

    testWidgets('3. WorkerTerminalScreen enforces 4-digit PIN lock on launch and rejects wrong PIN', (tester) async {
      final store = createSeededStore();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkerTerminalScreen(store: store),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Must start locked even after loginAsWorker
      expect(find.text('Unlock branch POS'), findsOneWidget);
      expect(find.textContaining('CURRENT POS CART'), findsNothing);

      // Wrong PIN stays locked
      await tester.enterText(find.widgetWithText(TextField, 'Worker 4-Digit PIN'), '0000');
      await tester.tap(find.text('Unlock branch POS'));
      await tester.pumpAndSettle();
      expect(find.text('Unlock branch POS'), findsOneWidget);

      // Valid PIN unlocks terminal
      await tester.enterText(find.widgetWithText(TextField, 'Worker 4-Digit PIN'), '4829');
      await tester.tap(find.text('Unlock branch POS'));
      await tester.pumpAndSettle();
      expect(find.text('Unlock branch POS'), findsNothing);
      expect(find.textContaining('CURRENT POS CART'), findsOneWidget);
    });

    testWidgets('4. WorkerTerminalScreen VAT % input & Tax Inclusive/Exclusive toggle compute live payable total', (tester) async {
      final store = createSeededStore();
      final branchId = store.activeBusiness.branches.first.id;
      final item = store.itemsForBranch(branchId).first;
      store.addToCart(item, 1);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkerTerminalScreen(store: store),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Unlock POS
      await tester.enterText(find.widgetWithText(TextField, 'Worker 4-Digit PIN'), '4829');
      await tester.tap(find.text('Unlock branch POS'));
      await tester.pumpAndSettle();

      final vatField = find.byKey(const Key('pos_vat_rate_input'));
      await tester.ensureVisible(vatField);
      await tester.enterText(vatField, '18');
      await tester.pumpAndSettle();

      // Tax-exclusive mode shows VAT 18.0%
      expect(find.textContaining('VAT / Tax (18.0%):'), findsOneWidget);

      // Toggle to Tax Inclusive
      final inclChip = find.byKey(const Key('pos_tax_inclusive_chip'));
      await tester.ensureVisible(inclChip);
      await tester.tap(inclChip);
      await tester.pumpAndSettle();

      expect(find.textContaining('VAT / Tax (18.0% incl.):'), findsOneWidget);
    });

    testWidgets('5. PosReceiptsAndCustomersSheet Void Receipt UI requires reason + Supervisor PIN and voids receipt', (tester) async {
      final store = createSeededStore();
      final branch = store.activeBusiness.branches.first;
      final item = store.itemsForBranch(branch.id).first;
      store.addToCart(item, 1);
      final receipt = store.checkoutCartWithReceipt(
        branchId: branch.id,
        workerName: 'Amina Cashier',
        cashierUserId: branch.workers.first.id,
        cashierEmployeeId: branch.workers.first.id,
        paymentMethod: PaymentMethod.cash,
        taxRatePercent: 18.0,
      )!;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PosReceiptsAndCustomersSheet(store: store, branchId: branch.id),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Void Receipt dialog
      final voidBtn = find.byKey(Key('void_receipt_btn_${receipt.id}'));
      await tester.ensureVisible(voidBtn);
      await tester.tap(voidBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('Void Receipt'), findsWidgets);

      // Enter reason + wrong PIN -> rejected
      await tester.enterText(find.widgetWithText(TextField, 'Void Reason *'), 'Duplicate ring-up');
      await tester.enterText(find.widgetWithText(TextField, 'Supervisor / Owner PIN *'), '1111');
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm Void'));
      await tester.pumpAndSettle();
      expect(store.receiptsForBranch(branch.id).first.status, ReceiptStatus.completed);

      // Enter valid Supervisor PIN -> voids receipt
      await tester.enterText(find.widgetWithText(TextField, 'Supervisor / Owner PIN *'), '8264');
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm Void'));
      await tester.pumpAndSettle();

      final updated = store.receiptsForBranch(branch.id).first;
      expect(updated.status, ReceiptStatus.voided);
      expect(store.itemsForBranch(branch.id).first.stockQty, item.stockQty);
    });
  });
}