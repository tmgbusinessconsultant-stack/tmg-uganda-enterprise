import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/features/supplier/supplier_order_detail_screen.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_delivery_d1_');
    Hive.init(dir.path);
  });
  testWidgets(
    'Step D1: Drop-off GPS pin persists & renders Navigate to Shop Drop-Off for Supplier',
    (tester) async {
      final store = TmgStore();
      store.addSupplier(
        name: 'Doha Steel & Pipes',
        phone: '+97470454451',
        initialPin: '739164',
      );
      final sup = store.suppliers.last;
      final br = store.activeBusiness.branches.first;
      final err = store.createSupplierOrder(
        supplierId: sup.id,
        branchId: br.id,
        items: const [
          OrderItem(name: '1-Inch Gate Valve', qty: 10, expectedPrice: 15),
        ],
        dropOffLat: 25.2854,
        dropOffLng: 51.5310,
        dropOffLabel: 'West Bay Main Warehouse',
      );
      expect(err, isNull);
      final order = store.allSupplierOrders.last;
      expect(order.dropOffLat, 25.2854);
      expect(order.dropOffLng, 51.5310);
      final roundTrip = SupplierOrder.fromMap(order.toMap());
      expect(roundTrip.dropOffLat, 25.2854);
      expect(roundTrip.dropOffLng, 51.5310);
      store.allSuppliers[store.allSuppliers.length - 1] = sup.copyWith(
        mustChangePin: false,
      );
      store.loginAsSupplier(phoneOrCode: sup.supplierCode, plainPin: '739164');
      await tester.pumpWidget(
        MaterialApp(
          home: SupplierOrderDetailScreen(store: store, orderId: order.id),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('DESTINATION SHOP DROP-OFF PIN'), findsOneWidget);
      expect(find.text('Navigate to Shop Drop-Off'), findsOneWidget);
    },
  );
}
