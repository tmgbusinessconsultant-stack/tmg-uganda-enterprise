import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_supplier_portal_e2e_');
    Hive.init(dir.path);
  });

  group(
    'Phase 3: Supplier Portal v1 End-to-End Flow & Structured Audit Log',
    () {
      test('1. Full End-to-End Flow: Boss Creates -> Supplier Accepts -> Preparing -> On The Way -> GPS -> Delivered -> Boss Confirms Once', () {
        final store = TmgStore();
        store.addSupplier(
          name: 'Al Khor Beverages',
          phone: '+97455001122',
          initialPin: '739182',
        );
        final sup = store.suppliers.first;
        final branch = store.activeBusiness.branches.first;

        // 1. Boss creates order
        final createErr = store.createSupplierOrder(
          supplierId: sup.id,
          branchId: branch.id,
          items: const [
            OrderItem(
              name: 'Mineral Water 24x500ml',
              qty: 30,
              expectedPrice: 12,
            ),
          ],
          paymentMethod: 'Credit',
        );
        expect(createErr, isNull);
        final order = store.supplierOrders.first;

        // 2. Supplier logs in & changes initial PIN on first login
        final loginRes = store.loginAsSupplier(
          phoneOrCode: sup.supplierCode,
          plainPin: '739182',
        );
        expect(loginRes.success, isTrue);
        expect(loginRes.requiresPinChange, isTrue);
        expect(
          store.changeCurrentSupplierPin(
            currentPlainPin: '739182',
            newPlainPin: '849201',
          ),
          isNull,
        );

        // 3. Supplier progresses: Accept -> Preparing -> On The Way -> Share GPS -> Delivered
        expect(
          store.updateSupplierOrderStatus(
            orderId: order.id,
            newStatus: SupplierOrderStatus.accepted,
          ),
          isNull,
        );
        expect(
          store.updateSupplierOrderStatus(
            orderId: order.id,
            newStatus: SupplierOrderStatus.preparing,
          ),
          isNull,
        );
        expect(
          store.updateSupplierOrderStatus(
            orderId: order.id,
            newStatus: SupplierOrderStatus.onTheWay,
          ),
          isNull,
        );
        expect(
          store.shareSupplierOrderLocation(
            orderId: order.id,
            lat: 25.2854,
            lng: 51.5310,
          ),
          isNull,
        );
        expect(
          store.updateSupplierOrderStatus(
            orderId: order.id,
            newStatus: SupplierOrderStatus.delivered,
            newSupplierPhotos: const ['pod_receipt.jpg'],
          ),
          isNull,
        );
        expect(
          store.supplierOrders.first.supplierPhotoUrls,
          contains('pod_receipt.jpg'),
        );
        expect(
          store.supplierOrders.first.lastLat,
          isNull,
        ); // Location cleared automatically on Delivered
        // 4. Supplier logs out -> Boss logs in & confirms received once only
        store.logout();
        store.currentUserRole = 'BOSS';
        final expensesBefore = store.expenses.length;
        expect(store.confirmSupplierOrderReceived(orderId: order.id), isNull);
        expect(
          store.confirmSupplierOrderReceived(orderId: order.id),
          contains('already been confirmed'),
        );
        final item = store.catalogItems.firstWhere(
          (c) => c.name == 'Mineral Water 24x500ml',
        );
        expect(item.stockQty, 30);
        expect(store.expenses.length, expensesBefore + 1);
        expect(store.suppliers.first.balanceOwedUGX, 360);
        // 5. Verify Audit Log captured LOGIN, PIN_CHANGED, STATUS_CHANGE, GPS_SHARED, LOGOUT, ORDER_CONFIRMED
        final events = store.supplierAuditLogs.map((e) => e.eventType).toSet();
        expect(events.contains('LOGIN'), isTrue);
        expect(events.contains('PIN_CHANGED'), isTrue);
        expect(events.contains('STATUS_CHANGE'), isTrue);
        expect(events.contains('GPS_SHARED'), isTrue);
        expect(events.contains('LOGOUT'), isTrue);
        expect(events.contains('ORDER_CONFIRMED'), isTrue);
      });
      test('2. Supplier cannot skip status (Pending -> Delivered) or update unassigned order', () {
        final store = TmgStore();
        store.addSupplier(
          name: 'Supplier One',
          phone: '+97455110001',
          initialPin: '719382',
        );
        store.addSupplier(
          name: 'Supplier Two',
          phone: '+97455110002',
          initialPin: '829471',
        );
        final sup1 = store.suppliers.firstWhere(
          (s) => s.name == 'Supplier One',
        );
        final sup2 = store.suppliers.firstWhere(
          (s) => s.name == 'Supplier Two',
        );
        final branch = store.activeBusiness.branches.first;
        store.createSupplierOrder(
          supplierId: sup1.id,
          branchId: branch.id,
          items: const [
            OrderItem(name: 'Flour 10kg', qty: 10, expectedPrice: 25),
          ],
        );
        store.createSupplierOrder(
          supplierId: sup2.id,
          branchId: branch.id,
          items: const [
            OrderItem(name: 'Rice 10kg', qty: 10, expectedPrice: 40),
          ],
        );
        final order1 = store.supplierOrders.firstWhere(
          (o) => o.supplierId == sup1.id,
        );
        final order2 = store.supplierOrders.firstWhere(
          (o) => o.supplierId == sup2.id,
        );
        store.loginAsSupplier(
          phoneOrCode: sup1.supplierCode,
          plainPin: '719382',
        );
        // Cannot skip Pending -> Delivered without Accept -> Preparing -> On The Way
        final skipErr = store.updateSupplierOrderStatus(
          orderId: order1.id,
          newStatus: SupplierOrderStatus.delivered,
        );
        expect(skipErr, contains('Invalid status transition'));
        // Cannot update Supplier Two's order
        final unassignedErr = store.updateSupplierOrderStatus(
          orderId: order2.id,
          newStatus: SupplierOrderStatus.accepted,
        );
        expect(unassignedErr, contains('Unauthorized'));
      });
    },
  );
}
