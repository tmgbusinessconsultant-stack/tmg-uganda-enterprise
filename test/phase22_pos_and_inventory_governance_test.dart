import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
void main() {
  test(
    'Phase 22 & 23 Governance: POS return quantity/amount caps, PIN refund approval, stock transfer role gate & audit trail',
    () async {
      final store = TmgStore();
      store.registerNewClient(
        businessName: 'Lusail Hypermarket',
        bossName: 'Hamad Al-Dosari',
        bossPin: '8492',
        phone: '+97470454450',
        type: BusinessType.retail,
        planName: 'Enterprise Plan',
        feeUGX: 0,
        currencyCode: 'QAR',
        branchName: 'Branch A',
        openTime: '08:00',
        closeTime: '23:00',
      managerPin: '6193'
      );
      final biz = store.activeBusiness;
      final branchA = biz.branches.first.id;
      const branchB = 'br_branch_b';
      store.businesses[0] = biz.copyWith(
        branches: [...biz.branches, BranchModel(id: branchB, name: 'Branch B', openTime: '08:00', closeTime: '23:00', workers: const [])],
      );
      final item = CatalogItemModel(
        id: 'itm_pos_1',
        businessId: biz.id,
        branchId: branchA,
        name: 'Wireless Barcode Scanner',
        category: 'Hardware',
        costPriceUGX: 120.0,
        sellingPriceUGX: 200.0,
        currencyCode: 'QAR',
        trackStock: true,
        stockQty: 10,
        industryAttributes: const {'warrantyMonths': 12},
      );
      store.addCatalogItem(item);
      store.currentUserRole = 'WORKER';
      expect(store.transferStockBetweenBranches(fromBranchId: branchA, toBranchId: branchB, itemId: item.id, quantity: 3), contains('authorization required'));
      store.currentUserRole = 'BOSS';
      expect(store.transferStockBetweenBranches(fromBranchId: branchA, toBranchId: branchB, itemId: item.id, quantity: 3, note: 'Branch B restock'), isNull);
      expect(store.itemsForBranch(branchA).first.stockQty, 7);
      final branchBItem = store.itemsForBranch(branchB).first;
      expect(branchBItem.stockQty, 3);
      expect(branchBItem.industryAttributes['warrantyMonths'], 12);
      store.addToCart(store.itemsForBranch(branchA).first, 2);
      final receipt = store.checkoutCartWithReceipt(branchId: branchA, workerName: 'Hamad Al-Dosari', paymentMethod: PaymentMethod.cash);
      expect(receipt, isNotNull);
      expect(store.itemsForBranch(branchA).first.stockQty, 5);
      expect(store.processReceiptReturn(receiptId: receipt!.id, itemName: 'Wireless Barcode Scanner', quantityReturned: 3, refundAmountUGX: 200.0, isRestockable: true), contains('exceeds remaining returnable units'));
      store.currentUserRole = 'WORKER';
      expect(store.processReceiptReturn(receiptId: receipt.id, itemName: 'Wireless Barcode Scanner', quantityReturned: 1, refundAmountUGX: 200.0, isRestockable: true, supervisorPin: '0000'), contains('PIN approval is required'));
      expect(store.processReceiptReturn(receiptId: receipt.id, itemName: 'Wireless Barcode Scanner', quantityReturned: 1, refundAmountUGX: 200.0, isRestockable: true, supervisorPin: '8492', reason: 'Customer exchange'), isNull);
      expect(store.itemsForBranch(branchA).first.stockQty, 6);
      expect(store.processReceiptReturn(receiptId: receipt.id, itemName: 'Wireless Barcode Scanner', quantityReturned: 1, refundAmountUGX: 250.0, isRestockable: true, supervisorPin: '8492'), contains('exceeds remaining refundable balance'));
      var logs = await AuditLogService.recentLogs(businessId: biz.id);
      for (var i = 0; i < 20 && !(logs.any((l) => l.action == 'STOCK_TRANSFER_COMPLETED') && logs.any((l) => l.action == 'POS_RECEIPT_REFUNDED')); i++) {
        await Future.delayed(const Duration(milliseconds: 100));
        logs = await AuditLogService.recentLogs(businessId: biz.id);
      }
      expect(logs.any((l) => l.action == 'STOCK_TRANSFER_COMPLETED'), isTrue);
      expect(logs.any((l) => l.action == 'POS_RECEIPT_REFUNDED'), isTrue);
    },
  );
}