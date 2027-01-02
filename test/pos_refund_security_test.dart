import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/retail/pos_receipts_customers_sheet.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  test('REF-001..008 refund security', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS', market: TmgMarket.uganda);
    final branch = store.activeBusiness.branches.first;
    final item = store.itemsForBranch(branch.id).first;
    final start = item.stockQty;
    store.addToCart(item, 2);
    final receipt = store.checkoutCartWithReceipt(
      branchId: branch.id,
      workerName: 'Sarah',
      paymentMethod: PaymentMethod.cash,
    )!;
    final price = item.sellingPriceUGX;

    // REF-002 unknown item
    expect(
      store.processReceiptReturn(
        receiptId: receipt.id,
        itemName: 'Ghost Item',
        quantityReturned: 1,
        refundAmountUGX: 1,
        isRestockable: true,
      ),
      contains('was not on receipt'),
    );
    // REF-003 line cap: 1 unit cannot refund 2 units worth
    expect(
      store.processReceiptReturn(
        receiptId: receipt.id,
        itemName: item.name,
        quantityReturned: 1,
        refundAmountUGX: price * 2,
        isRestockable: true,
      ),
      contains('exceeds remaining refundable balance'),
    );
    // REF-001/004 forged approver, no PIN, worker: rejected, no mutation
    store.currentUserRole = 'WORKER';
    expect(
      store.processReceiptReturn(
        receiptId: receipt.id,
        itemName: item.name,
        quantityReturned: 2,
        refundAmountUGX: price * 2,
        isRestockable: true,
        approvedBy: 'Boss',
      ),
      contains('PIN approval is required'),
    );
    expect(store.saleReturns, isEmpty);
    expect(item.stockQty, start - 2);
    // REF-005/006/007/008 valid + idempotent replay
    store.currentUserRole = 'BOSS';
    expect(
      store.processReceiptReturn(
        receiptId: receipt.id,
        itemName: item.name,
        quantityReturned: 1,
        refundAmountUGX: price,
        isRestockable: true,
        operationId: 'op-1',
      ),
      isNull,
    );
    expect(item.stockQty, start - 1);
    expect(
      store.processReceiptReturn(
        receiptId: receipt.id,
        itemName: item.name,
        quantityReturned: 1,
        refundAmountUGX: price,
        isRestockable: true,
        operationId: 'op-1',
      ),
      isNull,
    );
    expect(store.saleReturns.length, 1);
    expect(item.stockQty, start - 1);
    final ret = store.saleReturns.single;
    expect(ret.itemId, item.id);
    expect(ret.currencyCode, receipt.currencyCode);
    expect(
      ret.refundTenders.fold<double>(
        0,
        (s, t) => s + (t['amount'] as num).toDouble(),
      ),
      closeTo(price, 0.01),
    );
  });

  testWidgets('refund UI reachable and processes return', (tester) async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS', market: TmgMarket.uganda);
    final branch = store.activeBusiness.branches.first;
    final item = store.itemsForBranch(branch.id).first;
    store.addToCart(item, 1);
    final receipt = store.checkoutCartWithReceipt(
      branchId: branch.id,
      workerName: 'Sarah',
      paymentMethod: PaymentMethod.cash,
    )!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PosReceiptsAndCustomersSheet(store: store, branchId: branch.id),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final btn = find.byKey(Key('return_receipt_btn_${receipt.id}'));
    expect(btn, findsOneWidget);
    await tester.tap(btn);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('confirm_return_btn')), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm_return_btn')));
    await tester.pumpAndSettle();
    expect(store.saleReturns.length, 1);
  });
}
