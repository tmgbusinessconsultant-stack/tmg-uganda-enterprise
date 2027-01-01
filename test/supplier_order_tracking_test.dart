import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/operations/supplier_orders_view.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/exports/voucher_print_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_supplier_orders_v3_');
    Hive.init(dir.path);
  });

  group('Gate 0 + Step 1 + Step 2 + Step 3: Supplier Orders, Idempotency, PO PDF & GPS', () {
    test('1. Photo-Only Validator allows JPG/PNG (max 5) and rejects MP4/MOV videos', () {
      expect(
        SupplierOrderPhotoValidator.validateFileNameAndSize(
          fileName: 'shelf.jpg',
        ),
        isNull,
      );
      expect(
        SupplierOrderPhotoValidator.validateFileNameAndSize(
          fileName: 'receipt.PNG',
        ),
        isNull,
      );
      expect(
        SupplierOrderPhotoValidator.validateFileNameAndSize(
          fileName: 'delivery_clip.mp4',
        ),
        contains('Only photo allowed'),
      );
      expect(
        SupplierOrderPhotoValidator.validateFileNameAndSize(
          fileName: 'extra.jpg',
          existingCount: 5,
        ),
        contains('Maximum 5 photos'),
      );
    });

    test('2. End-to-End Lifecycle + Confirm Received Idempotency + Offline PO PDF & WhatsApp Text', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      await store.updateCompanyCurrency('QAR');

      store.addSupplier(
        name: 'Doha Wholesale Foods',
        phone: '+97470454450',
        category: 'Groceries',
      );
      final sup = store.suppliers.first;
      final branch = store.activeBusiness.branches.first;

      final createErr = store.createSupplierOrder(
        supplierId: sup.id,
        branchId: branch.id,
        items: const [
          OrderItem(
            name: 'Organic Coffee Beans 1kg',
            qty: 20,
            unit: 'bags',
            expectedPrice: 45,
          ),
        ],
        bossPhotoUrls: const ['empty_shelf.jpg'],
        note: 'Morning delivery',
        paymentMethod: 'Credit',
      );
      expect(createErr, isNull);
      final order = store.supplierOrders.first;
      expect(order.currencyCode, 'QAR');
      expect(order.totalAmount, 900);

      final pdfBytes = await VoucherPrintService.buildPurchaseOrderPdfBytes(
        business: store.activeBusiness,
        order: order,
        supplierPhone: sup.phone,
      );
      expect(pdfBytes.isNotEmpty, isTrue);

      final waText = VoucherPrintService.buildPurchaseOrderWhatsappText(
        order: order,
      );
      expect(waText, contains(order.id));
      expect(waText, contains('QAR 900'));

      final noPhoneResult =
          await VoucherPrintService.sendPurchaseOrderViaWhatsapp(
            order: order,
            supplierPhone: '',
          );
      expect(noPhoneResult, isFalse);

      // Full valid status progression: Accepted -> Preparing -> On The Way -> Manual/GPS Location -> Confirm Received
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

      final expenseBefore = store.expenses.length;
      final firstConfirm = store.confirmSupplierOrderReceived(
        orderId: order.id,
        receiptNote: 'All 20 bags intact',
      );
      expect(firstConfirm, isNull);

      // Gate 0A Idempotency Proof
      final secondConfirm = store.confirmSupplierOrderReceived(
        orderId: order.id,
      );
      expect(secondConfirm, contains('already been confirmed'));

      final addedItem = store.catalogItems.firstWhere(
        (c) => c.name == 'Organic Coffee Beans 1kg',
      );
      expect(addedItem.stockQty, 20);
      expect(store.expenses.length, expenseBefore + 1);
      expect(store.suppliers.first.balanceOwedUGX, 900);
      expect(store.supplierOrders.first.isTrackingAllowed, isFalse);
      expect(store.supplierOrders.first.lastLat, isNull);
    });

    test('3. Step 3 Haversine Distance & Location Privacy Guard (Blocked When Not ON_THE_WAY)', () {
      final km = SupplierOrdersViewStateHelper.haversineKm(
        25.2854,
        51.5310,
        25.2912,
        51.5220,
      );
      expect(km, closeTo(1.11, 0.08));

      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.addSupplier(name: 'Test Express Supplier');
      final sup = store.suppliers.first;
      final branch = store.activeBusiness.branches.first;
      store.createSupplierOrder(
        supplierId: sup.id,
        branchId: branch.id,
        items: const [OrderItem(name: 'Sugar 1kg', qty: 5, expectedPrice: 10)],
      );
      final order = store.supplierOrders.first;

      // Location blocked while PENDING
      final blockedErr = store.shareSupplierOrderLocation(
        orderId: order.id,
        lat: 25.2854,
        lng: 51.5310,
      );
      expect(blockedErr, contains('ON_THE_WAY'));

      // Skipping status Pending -> Delivered is blocked
      final skipErr = store.updateSupplierOrderStatus(
        orderId: order.id,
        newStatus: SupplierOrderStatus.delivered,
      );
      expect(skipErr, contains('Invalid status transition'));

      // Allowed once ACCEPTED -> PREPARING -> ON_THE_WAY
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

      // Automatically clears on CANCELLED / DISPUTED / DELIVERED
      expect(
        store.updateSupplierOrderStatus(
          orderId: order.id,
          newStatus: SupplierOrderStatus.cancelled,
        ),
        isNull,
      );
      expect(store.supplierOrders.first.lastLat, isNull);
      expect(store.supplierOrders.first.isTrackingAllowed, isFalse);
    });
  });
}
