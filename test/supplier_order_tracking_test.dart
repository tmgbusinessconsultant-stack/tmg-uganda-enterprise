import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/exports/voucher_print_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_supplier_orders_v2_');
    Hive.init(dir.path);
  });

  group('Gate 0 + Step 1 + Step 2: Supplier Orders, Idempotency, PO PDF & WhatsApp', () {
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

    test('2. End-to-End Lifecycle + Confirm Received Idempotency + Offline PO PDF & WhatsApp Text', () async {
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

      // Step 2: Offline PO PDF & WhatsApp text formatting
      final pdfBytes = await VoucherPrintService.buildPurchaseOrderPdfBytes(
        business: store.activeBusiness,
        order: order,
        supplierPhone: sup.phone,
      );
      expect(pdfBytes.isNotEmpty, isTrue);

      final waText = VoucherPrintService.buildPurchaseOrderWhatsappText(order: order);
      expect(waText, contains(order.id));
      expect(waText, contains('QAR 900'));

      // Missing phone handled gracefully (returns false, no crash)
      final noPhoneResult = await VoucherPrintService.sendPurchaseOrderViaWhatsapp(
        order: order,
        supplierPhone: '',
      );
      expect(noPhoneResult, isFalse);

      // Supplier accepts -> On The Way -> Manual Location -> Confirm Received
      store.updateSupplierOrderStatus(orderId: order.id, newStatus: SupplierOrderStatus.accepted);
      store.updateSupplierOrderStatus(orderId: order.id, newStatus: SupplierOrderStatus.onTheWay);
      expect(store.shareSupplierOrderLocation(orderId: order.id, lat: 25.2854, lng: 51.5310), isNull);

      final expenseBefore = store.expenses.length;
      final firstConfirm = store.confirmSupplierOrderReceived(orderId: order.id, receiptNote: 'All 20 bags intact');
      expect(firstConfirm, isNull);

      // Gate 0A Idempotency Proof: Second Confirm Received MUST be rejected & never double-sync
      final secondConfirm = store.confirmSupplierOrderReceived(orderId: order.id);
      expect(secondConfirm, contains('already been confirmed'));

      final addedItem = store.catalogItems.firstWhere((c) => c.name == 'Organic Coffee Beans 1kg');
      expect(addedItem.stockQty, 20);
      expect(store.expenses.length, expenseBefore + 1);
      expect(store.suppliers.first.balanceOwedUGX, 900);
      expect(store.supplierOrders.first.isTrackingAllowed, isFalse);
      expect(store.supplierOrders.first.lastLat, isNull);
    });
  });
}
