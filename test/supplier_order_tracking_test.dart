import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_supplier_orders_');
    Hive.init(dir.path);
  });

  group('Phase 1 & Phase 2: Supplier Orders, Photo-Only Rule, Auto-Sync & Manual Location', () {
    test('1. Photo-Only Validator allows JPG/PNG (max 5) and rejects MP4/MOV videos', () {
      expect(SupplierOrderPhotoValidator.validateFileNameAndSize(fileName: 'shelf.jpg'), isNull);
      expect(SupplierOrderPhotoValidator.validateFileNameAndSize(fileName: 'receipt.PNG'), isNull);
      expect(
        SupplierOrderPhotoValidator.validateFileNameAndSize(fileName: 'delivery_clip.mp4'),
        contains('Only photo allowed'),
      );
      expect(
        SupplierOrderPhotoValidator.validateFileNameAndSize(fileName: 'extra.jpg', existingCount: 5),
        contains('Maximum 5 photos'),
      );
    });

    test('2. End-to-End Order Lifecycle: Create (inherits Company Currency) -> On The Way -> Manual Location -> Confirm Received (Stock + Expense + Supplier Balance)', () async {
      final store = TmgStore();
      await store.updateCompanyCurrency('QAR');

      store.addSupplier(name: 'Doha Wholesale Foods', phone: '+97470454450', category: 'Groceries');
      final sup = store.suppliers.first;
      final branch = store.activeBusiness.branches.first;

      final createErr = store.createSupplierOrder(
        supplierId: sup.id,
        branchId: branch.id,
        items: const [
          OrderItem(name: 'Organic Coffee Beans 1kg', qty: 20, unit: 'bags', expectedPrice: 45),
        ],
        bossPhotoUrls: const ['empty_shelf.jpg'],
        note: 'Morning delivery',
        paymentMethod: 'Credit',
      );
      expect(createErr, isNull);
      final order = store.supplierOrders.first;
      expect(order.currencyCode, 'QAR');
      expect(order.totalAmount, 900);
      expect(order.status, SupplierOrderStatus.pending);

      // Supplier accepts & starts delivery + shares manual location
      store.updateSupplierOrderStatus(orderId: order.id, newStatus: SupplierOrderStatus.accepted);
      store.updateSupplierOrderStatus(orderId: order.id, newStatus: SupplierOrderStatus.onTheWay);
      final locErr = store.shareSupplierOrderLocation(orderId: order.id, lat: 25.2854, lng: 51.5310);
      expect(locErr, isNull);
      expect(store.supplierOrders.first.lastLat, 25.2854);
      expect(store.supplierOrders.first.lastLocationAt, isNotNull);

      // Boss confirms received -> Stock +20, Expense created, Supplier Balance updated, Location stopped
      final confirmErr = store.confirmSupplierOrderReceived(
        orderId: order.id,
        receiptNote: 'All 20 bags intact',
      );
      expect(confirmErr, isNull);

      final doneOrder = store.supplierOrders.first;
      expect(doneOrder.status, SupplierOrderStatus.delivered);
      expect(doneOrder.inventorySynced, isTrue);
      expect(doneOrder.isTrackingAllowed, isFalse);
      expect(doneOrder.lastLat, isNull);

      final addedItem = store.catalogItems.firstWhere((c) => c.name == 'Organic Coffee Beans 1kg');
      expect(addedItem.stockQty, 20);
      expect(store.expenses.any((e) => e.description.contains(order.id) && e.amountUGX == 900), isTrue);
      expect(store.suppliers.first.balanceOwedUGX, 900);
    });
  });
}
