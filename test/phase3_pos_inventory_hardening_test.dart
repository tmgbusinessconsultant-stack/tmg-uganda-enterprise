import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/cart_item_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_pos_inv_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('INV-001 Overselling & Concurrent Last-Item Protection: rejects checkout exceeding stockQty without mutating stock, receipts or revenue', () {
    final store = TmgStore();
    final biz = store.activeBusiness;
    final branchId = biz.branches.first.id;

    store.allRecords.removeWhere((r) => r.businessId == biz.id);
    store.allReceipts.removeWhere((r) => r.businessId == biz.id);
    store.allCatalogItems.removeWhere((i) => i.businessId == biz.id);
    store.cart.clear();

    final lastItem = CatalogItemModel(
      id: 'sku_last_1',
      businessId: biz.id,
      branchId: branchId,
      name: 'Solar Inverter 5kVA',
      category: 'Energy',
      sellingPriceUGX: 500,
      costPriceUGX: 350,
      trackStock: true,
      stockQty: 1,
    );
    store.allCatalogItems.add(lastItem);

    // Attempt to sell 2 units when only 1 exists -> rejected atomically
    store.cart.add(CartItemModel(item: lastItem, quantity: 2));
    final overSellReceipt = store.checkoutCartWithReceipt(
      branchId: branchId,
      workerName: 'Cashier 1',
    );
    expect(overSellReceipt, isNull);
    expect(store.lastCheckoutError, contains('Insufficient stock'));
    expect(lastItem.stockQty, 1);
    expect(store.receipts, isEmpty);
    expect(store.reconciledFinancials(branchId: branchId).netSales, 0);

    // First buyer buys the last 1 unit -> succeeds
    store.cart.clear();
    store.addToCart(lastItem, 1);
    final firstReceipt = store.checkoutCartWithReceipt(
      branchId: branchId,
      workerName: 'Cashier 1',
    );
    expect(firstReceipt, isNotNull);
    expect(lastItem.stockQty, 0);
    expect(store.receipts.length, 1);

    // Second concurrent buyer tries to buy 1 unit of now-0 stock -> rejected
    store.cart.clear();
    store.addToCart(lastItem, 1);
    final secondReceipt = store.checkoutCartWithReceipt(
      branchId: branchId,
      workerName: 'Cashier 2',
    );
    expect(secondReceipt, isNull);
    expect(lastItem.stockQty, 0);
    expect(store.receipts.length, 1);
    expect(store.reconciledFinancials(branchId: branchId).netSales, 500);
  });

  test('POS-001 Idempotency Guard: retrying checkoutCartWithReceipt with same idempotencyKey returns original receipt without duplicating stock deduction or revenue', () {
    final store = TmgStore();
    final biz = store.activeBusiness;
    final branchId = biz.branches.first.id;

    store.allRecords.removeWhere((r) => r.businessId == biz.id);
    store.allReceipts.removeWhere((r) => r.businessId == biz.id);
    store.allCatalogItems.removeWhere((i) => i.businessId == biz.id);
    store.cart.clear();

    final router = CatalogItemModel(
      id: 'sku_idem_1',
      businessId: biz.id,
      branchId: branchId,
      name: 'Starlink Terminal',
      category: 'Hardware',
      sellingPriceUGX: 70,
      costPriceUGX: 40,
      trackStock: true,
      stockQty: 5,
    );
    store.allCatalogItems.add(router);

    store.addToCart(router, 1);
    final r1 = store.checkoutCartWithReceipt(
      branchId: branchId,
      workerName: 'Cashier 1',
      idempotencyKey: 'idem_pos_checkout_001',
    );
    expect(r1, isNotNull);
    expect(router.stockQty, 4);
    expect(store.receipts.length, 1);

    // Simulate double-click / network retry with same idempotencyKey
    store.addToCart(router, 1);
    final r2 = store.checkoutCartWithReceipt(
      branchId: branchId,
      workerName: 'Cashier 1',
      idempotencyKey: 'idem_pos_checkout_001',
    );
    expect(r2, isNotNull);
    expect(r2!.receiptNumber, r1!.receiptNumber);
    expect(router.stockQty, 4);
    expect(store.receipts.length, 1);
    expect(store.reconciledFinancials(branchId: branchId).netSales, 70);
  });
}
