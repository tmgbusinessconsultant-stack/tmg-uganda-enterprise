import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/customer_marketplace_models.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_p5_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('MKT-001/002/003 E2E: Independent customer accounts, isolated customer cart (never mutating POS cart), authoritative pricing, idempotent checkout, cross-customer isolation & refund stock restoration', () {
    final store = TmgStore();
    final biz = store.activeBusiness;
    final branchId = biz.branches.first.id;
    final mkt = store.customerMarketplace;

    store.allCatalogItems.removeWhere((i) => i.businessId == biz.id);
    store.cart.clear();

    final publishedLaptop = CatalogItemModel(
      id: 'sku_mkt_laptop',
      businessId: biz.id,
      branchId: branchId,
      name: 'ProBook 14 Workstation',
      category: 'Electronics',
      sellingPriceUGX: 850,
      costPriceUGX: 620,
      trackStock: true,
      stockQty: 3,
      isPublishedToMarketplace: true,
    );
    final unpublishedInternalItem = CatalogItemModel(
      id: 'sku_internal_only',
      businessId: biz.id,
      branchId: branchId,
      name: 'Internal Staff Uniform',
      category: 'Internal',
      sellingPriceUGX: 25,
      trackStock: true,
      stockQty: 10,
      isPublishedToMarketplace: false,
    );
    store.allCatalogItems.addAll([publishedLaptop, unpublishedInternalItem]);

    // 1. Independent registration & authentication for Customer A & Customer B
    final regA = mkt.registerCustomer(
      fullName: 'Grace Nabirye',
      email: 'grace@example.com',
      phone: '+256700555111',
      plainPin: '492817',
      deliveryAddress: 'Kololo Hill Lane 4',
    );
    expect(regA.error, isNull);
    final custA = regA.account!;
    expect(custA.pinHash, isNot('492817'));
    expect(
      mkt.authenticateCustomer(email: 'grace@example.com', plainPin: '492817'),
      isNotNull,
    );
    expect(
      mkt.authenticateCustomer(email: 'grace@example.com', plainPin: '000000'),
      isNull,
    );

    final regB = mkt.registerCustomer(
      fullName: 'Daniel Okello',
      email: 'daniel@example.com',
      phone: '+256700555222',
      plainPin: '837461',
    );
    final custB = regB.account!;

    // 2. Public discovery returns only published items
    final listings = mkt.discoverPublicListings(
      businesses: [biz],
      catalogItems: store.allCatalogItems,
    );
    expect(listings.map((e) => e.id), ['sku_mkt_laptop']);

    // 3. Customer cart is strictly isolated from POS cashier store.cart
    final addUnpubErr = mkt.addToCustomerCart(
      customerId: custA.customerId,
      business: biz,
      item: unpublishedInternalItem,
      quantity: 1,
    );
    expect(addUnpubErr, isNotNull);

    final addErr = mkt.addToCustomerCart(
      customerId: custA.customerId,
      business: biz,
      item: publishedLaptop,
      quantity: 2,
    );
    expect(addErr, isNull);
    expect(mkt.cartForCustomer(custA.customerId).length, 1);
    expect(mkt.cartForCustomer(custB.customerId), isEmpty);
    expect(store.cart, isEmpty); // POS cashier cart untouched!

    // 4. Authoritative checkout pricing + idempotency key protection
    final checkout1 = mkt.checkoutCustomerOrder(
      customerId: custA.customerId,
      business: biz,
      catalogItems: store.allCatalogItems,
      deliveryAddress: 'Kololo Hill Lane 4',
      paymentMethod: 'MTN MoMo',
      paymentVerified: true,
      deliveryFee: 15,
      idempotencyKey: 'mkt_idem_order_001',
    );
    expect(checkout1.success, isTrue);
    final order = checkout1.order!;
    expect(order.subtotal, 1700); // 2 * 850 authoritative catalog price
    expect(order.totalAmount, 1715);
    expect(order.status, CustomerOrderStatus.confirmed);
    expect(publishedLaptop.stockQty, 1); // 3 - 2 = 1

    // Retry with same idempotency key returns identical order without deducting remaining 1 unit
    final checkoutRetry = mkt.checkoutCustomerOrder(
      customerId: custA.customerId,
      business: biz,
      catalogItems: store.allCatalogItems,
      deliveryAddress: 'Kololo Hill Lane 4',
      idempotencyKey: 'mkt_idem_order_001',
    );
    expect(checkoutRetry.success, isTrue);
    expect(checkoutRetry.order!.orderId, order.orderId);
    expect(publishedLaptop.stockQty, 1);

    // 5. Cross-customer isolation: Customer B cannot see or cancel Customer A's order
    expect(mkt.ordersForCustomer(custB.customerId), isEmpty);
    final crossCancelErr = mkt.cancelOrRefundCustomerOrder(
      orderId: order.orderId,
      requestingCustomerId: custB.customerId,
      catalogItems: store.allCatalogItems,
      reason: 'Unauthorized attempt',
    );
    expect(crossCancelErr, contains('Unauthorized'));

    // 6. Authorized refund by Customer A restores stock (1 + 2 = 3) and marks order refunded
    final refundErr = mkt.cancelOrRefundCustomerOrder(
      orderId: order.orderId,
      requestingCustomerId: custA.customerId,
      catalogItems: store.allCatalogItems,
      reason: 'Changed delivery schedule',
    );
    expect(refundErr, isNull);
    expect(publishedLaptop.stockQty, 3);
    expect(
      mkt.ordersForCustomer(custA.customerId).first.status,
      CustomerOrderStatus.refunded,
    );
  });
}
