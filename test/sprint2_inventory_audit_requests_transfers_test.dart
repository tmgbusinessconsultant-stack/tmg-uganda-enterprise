import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_sprint2_inv_');
    Hive.init(dir.path);
  });

  test('AC-004, AC-005, AC-006 & EC-002 to EC-005: Auditable Stock Adjustments, Worker Requests, Duplicate Barcodes & Atomic Transfers', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final biz = store.activeBusiness;
    store.loginAsBoss(phoneOrName: biz.phone, pin: '1234');

    // EC-003: Duplicate Barcode blocked
    final dupErr = store.addCatalogItem(
      CatalogItemModel(
        id: 'itm_dup_test',
        branchId: 'br_demo_1',
        name: 'Duplicate Barcode Milk',
        category: 'Dairy & Fresh',
        barcode: '6001001',
        costPriceUGX: 1500,
        sellingPriceUGX: 2200,
        stockQty: 5,
      ),
    );
    expect(dupErr, isNotNull);
    expect(dupErr!.contains('Duplicate barcode'), isTrue);

    // AC-004 & EC-002: Stock Adjustment requires valid reason & records immutable audit entry
    final milk = store.catalogItems.firstWhere((i) => i.id == 'demo_i4');
    final startQty = milk.stockQty;

    final invalidReasonErr = store.adjustStockWithAudit(
      itemId: milk.id,
      deltaQty: 5,
      reason: '',
    );
    expect(invalidReasonErr, isNotNull);

    final okAdjErr = store.adjustStockWithAudit(
      itemId: milk.id,
      deltaQty: 15,
      reason: 'New Delivery',
      note: 'Morning truck',
    );
    expect(okAdjErr, isNull);
    expect(milk.stockQty, startQty + 15);
    expect(store.stockAuditLogs.first.reason, 'New Delivery');
    expect(store.stockAuditLogs.first.beforeQty, startQty);
    expect(store.stockAuditLogs.first.afterQty, startQty + 15);

    // AC-005: Worker submits stock request & Owner converts to restock
    store.loginAsWorker(businessId: biz.id, branchId: 'br_demo_1', pin: '4829');
    final reqErr = store.submitWorkerStockRequest(
      itemId: milk.id,
      requestedQty: 20,
      notes: 'Running low',
    );
    expect(reqErr, isNull);
    expect(store.pendingStockRequestsForActiveBusiness.length, 1);

    store.loginAsBoss(phoneOrName: biz.phone, pin: '1234');
    final reqId = store.pendingStockRequestsForActiveBusiness.first.id;
    final revErr = store.reviewWorkerStockRequest(
      requestId: reqId,
      decision: 'CONVERTED_TO_RESTOCK',
    );
    expect(revErr, isNull);
    expect(milk.stockQty, startQty + 35);
    expect(store.pendingStockRequestsForActiveBusiness, isEmpty);

    // EC-005 & AC-006: Branch Transfer blocks excess quantity & executes valid transfer atomically
    final tooMuchErr = store.transferStockBetweenBranches(
      fromBranchId: 'br_demo_1',
      toBranchId: 'br_demo_2',
      itemId: milk.id,
      quantity: 99999,
    );
    expect(tooMuchErr, isNotNull);

    final beforeTransferQty = milk.stockQty;
    final transferErr = store.transferStockBetweenBranches(
      fromBranchId: 'br_demo_1',
      toBranchId: 'br_demo_2',
      itemId: milk.id,
      quantity: 5,
    );
    expect(transferErr, isNull);
    expect(milk.stockQty, beforeTransferQty - 5);
    final destItem = store.allCatalogItems.firstWhere(
      (i) => i.branchId == 'br_demo_2' && i.name == milk.name,
    );
    expect(destItem.stockQty, 5);
  });
}
