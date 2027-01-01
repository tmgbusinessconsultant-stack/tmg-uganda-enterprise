import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group(
    'TMG Business Suite v2.0 \u2014 Inter-Branch Stock Transfers & Returns',
    () {
      test('1. Inter-Branch Stock Transfer deducts source & creates/updates destination SKU', () {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS', market: TmgMarket.uganda);
        final srcBranch = store.activeBusiness.branches.first;
        // Add a second branch
        store.addBranch('Entebbe Road Branch', '08:00', '21:00');
        final destBranch = store.activeBusiness.branches.last;
        final sugar = store.itemsForBranch(srcBranch.id).first;
        final initialQty = sugar.stockQty;
        final err = store.transferStockBetweenBranches(
          fromBranchId: srcBranch.id,
          toBranchId: destBranch.id,
          itemId: sugar.id,
          quantity: 20,
          note: 'Morning restock van',
        );
        expect(err, isNull);
        expect(sugar.stockQty, initialQty - 20);
        final destItems = store.itemsForBranch(destBranch.id);
        expect(
          destItems.any((i) => i.name == sugar.name && i.stockQty == 20),
          isTrue,
        );
        expect(store.stockTransfers.length, 1);
      });
      test('2. Receipt Returns handle Restockable vs Damaged items & Credit deductions', () {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS', market: TmgMarket.uganda);
        final branch = store.activeBusiness.branches.first;
        final soap = store.itemsForBranch(branch.id).first;
        final startStock = soap.stockQty;
        // Sell 3 units on Credit
        store.addToCart(soap, 3);
        final receipt = store.checkoutCartWithReceipt(
          branchId: branch.id,
          workerName: 'Sarah',
          paymentMethod: PaymentMethod.values.firstWhere((m) => m.isCredit),
          customerName: 'Nakato General Traders',
          customerPhone: '+256772300101',
        );
        expect(receipt, isNotNull);
        expect(soap.stockQty, startStock - 3);
        // Return 1 Restockable unit -> stock goes up by 1
        final err1 = store.processReceiptReturn(
          receiptId: receipt!.id,
          itemName: soap.name,
          quantityReturned: 1,
          refundAmountUGX: soap.sellingPriceUGX,
          isRestockable: true,
          reason: 'Customer bought extra',
        );
        expect(err1, isNull);
        expect(soap.stockQty, startStock - 2);
        // Return 1 Damaged unit -> stock stays at startStock - 2 (not put back on shelf)
        final err2 = store.processReceiptReturn(
          receiptId: receipt.id,
          itemName: soap.name,
          quantityReturned: 1,
          refundAmountUGX: soap.sellingPriceUGX,
          isRestockable: false,
          reason: 'Damaged wrapper',
        );
        expect(err2, isNull);
        expect(soap.stockQty, startStock - 2);
        expect(store.saleReturns.length, 2);
      });
    },
  );
}
