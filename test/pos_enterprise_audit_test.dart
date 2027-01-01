import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/retail/pos_receipts_customers_sheet.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/pos/pos_receipt_security_service.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync(
      'tmg_pos_enterprise_audit_',
    );
    Hive.init(dir.path);
  });

  TmgStore createSeededStore() {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Doha Hypermarket WLL',
      bossName: 'Director Amina',
      bossPin: '8492',
      phone: '+9745550101',
      type: store.activeBusiness.businessType,
      planName: 'Starter',
      feeUGX: 0,
      initialPaidUGX: 0,
      branchName: 'West Bay Branch',
      openTime: '08:00',
      closeTime: '22:00',
      managerPin: '4829',
      currencyCode: 'QAR',
      countryCode: 'QA',
    );
    final biz = store.businesses.last;
    store.businesses.removeWhere((b) => b.id != biz.id);
    final branch = biz.branches.first;
    branch.workers.clear();
    branch.workers.addAll([
      WorkerModel(
        id: 'cashier_br1',
        name: 'Amina Cashier',
        branchId: branch.id,
        pin: '4829',
        role: 'CASHIER',
      ),
      WorkerModel(
        id: 'sup_br1',
        name: 'Sarah Supervisor',
        branchId: branch.id,
        pin: '8264',
        role: 'SUPERVISOR',
      ),
    ]);
    store.addCatalogItem(
      CatalogItemModel(
        id: 'sku_pos_audit_01',
        businessId: biz.id,
        branchId: branch.id,
        name: 'Audit Test Product',
        category: 'General',
        costPriceUGX: 5000,
        sellingPriceUGX: 10000,
        stockQty: 50,
        reorderLevel: 5,
        trackStock: true,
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

    test(
      '2. Tamper-evident SHA-256 signature detects altered receipt totals',
      () {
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
            ReceiptLineItem(
              itemId: 'i1',
              name: 'Olive Oil 1L',
              quantity: 5,
              unitPriceUGX: 100.0,
            ),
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
      },
    );

    testWidgets(
      '3. WorkerTerminalScreen enforces 4-digit PIN lock on launch and rejects wrong PIN',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        final store = createSeededStore();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkerTerminalScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();

        // Must start locked even after loginAsWorker
        await tester.drag(find.byType(ListView).first, const Offset(0, -250));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pos_unlock_button')), findsOneWidget);
        expect(find.textContaining('CURRENT POS CART'), findsNothing);

        // Wrong PIN stays locked
        await tester.enterText(
          find.widgetWithText(TextField, 'Worker 4-Digit PIN'),
          '0000',
        );
        await tester.tap(find.byKey(const Key('pos_unlock_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pos_unlock_button')), findsOneWidget);

        // Valid PIN unlocks terminal
        await tester.enterText(
          find.widgetWithText(TextField, 'Worker 4-Digit PIN'),
          '4829',
        );
        await tester.tap(find.byKey(const Key('pos_unlock_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pos_unlock_button')), findsNothing);
        expect(find.textContaining('CURRENT POS CART'), findsOneWidget);
      },
    );

    testWidgets(
      '4. WorkerTerminalScreen VAT % input & Tax Inclusive/Exclusive toggle compute live payable total',
      (tester) async {
        final store = createSeededStore();
        final branchId = store.activeBusiness.branches.first.id;
        final item = store.itemsForBranch(branchId).first;
        store.addToCart(item, 1);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkerTerminalScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();

        // Unlock POS
        await tester.enterText(
          find.widgetWithText(TextField, 'Worker 4-Digit PIN'),
          '4829',
        );
        await tester.tap(find.byKey(const Key('pos_unlock_button')));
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
      },
    );

    testWidgets(
      '5. PosReceiptsAndCustomersSheet Void Receipt UI requires reason + Supervisor PIN and voids receipt',
      (tester) async {
        final store = createSeededStore();
        final branch = store.activeBusiness.branches.first;
        final item = store.itemsForBranch(branch.id).first;
        final now = DateTime.now().toUtc();
        final sig = PosReceiptSecurityService.computeReceiptSignature(
          receiptNumber: 'TMG-202701-0009',
          businessId: store.activeBusiness.id,
          branchId: branch.id,
          currencyCode: 'QAR',
          subtotal: 10000.0,
          discount: 0.0,
          taxAmount: 1800.0,
          finalTotal: 11800.0,
          createdAt: now,
        );
        final receipt = PosReceiptModel(
          id: 'rec_void_ui_01',
          receiptNumber: 'TMG-202701-0009',
          businessId: store.activeBusiness.id,
          businessName: store.activeBusiness.businessName,
          branchId: branch.id,
          branchName: branch.name,
          cashierName: 'Amina Cashier',
          cashierUserId: branch.workers.first.id,
          cashierEmployeeId: branch.workers.first.id,
          items: const [
            ReceiptLineItem(
              itemId: 'sku_pos_audit_01',
              name: 'Audit Test Product',
              quantity: 1,
              unitPriceUGX: 10000.0,
            ),
          ],
          subtotalUGX: 10000.0,
          taxAmount: 1800.0,
          taxRatePercent: 18.0,
          finalTotalUGX: 11800.0,
          currencyCode: 'QAR',
          receiptSignature: sig,
          createdAt: now,
        );
        store.allReceipts.add(receipt);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PosReceiptsAndCustomersSheet(
                store: store,
                branchId: branch.id,
              ),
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
        await tester.enterText(
          find.widgetWithText(TextField, 'Void Reason *'),
          'Duplicate ring-up',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Supervisor / Owner PIN *'),
          '1111',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Confirm Void'));
        await tester.pumpAndSettle();
        expect(
          store.receiptsForBranch(branch.id).first.status,
          ReceiptStatus.completed,
        );

        // Enter valid Supervisor PIN -> voids receipt
        await tester.enterText(
          find.widgetWithText(TextField, 'Supervisor / Owner PIN *'),
          '8264',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Confirm Void'));
        await tester.pumpAndSettle();

        final updated = store.receiptsForBranch(branch.id).first;
        expect(updated.status, ReceiptStatus.voided);
        expect(store.itemsForBranch(branch.id).first.stockQty, item.stockQty);
      },
    );
  });
}
