import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_delivery_d2_');
    Hive.init(dir.path);
  });

  test('Step D2: Driver assignment, 4-digit Handover OTP enforcement & idempotent confirmation', () {
    final store = TmgStore();
    store.addSupplier(
      name: 'Qatar Express Logistics',
      phone: '+97470454451',
      initialPin: '739164',
    );
    final sup = store.suppliers.last;
    final br = store.activeBusiness.branches.first;

    expect(
      store.createSupplierOrder(
        supplierId: sup.id,
        branchId: br.id,
        items: const [
          OrderItem(name: 'Brass Meter Coupling', qty: 20, expectedPrice: 10),
        ],
      ),
      isNull,
    );

    final order = store.allSupplierOrders.last;
    expect(order.handoverOtp.length, 4);

    store.loginAsSupplier(phoneOrCode: sup.supplierCode, plainPin: '739164');
    expect(
      store.updateSupplierOrderStatus(
        orderId: order.id,
        newStatus: SupplierOrderStatus.accepted,
      ),
      isNull,
    );
    expect(
      store.assignOrderDriver(
        orderId: order.id,
        driverName: 'Tariq Hassan',
        driverPhone: '+97455001122',
        vehiclePlate: 'QA-44910',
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

    // Wrong OTP must be rejected
    expect(
      store.verifyAndCompleteDeliveryWithOtp(
        orderId: order.id,
        enteredOtp: '0000',
      ),
      contains('Invalid 4-digit'),
    );

    // Exact 4-digit OTP succeeds
    expect(
      store.verifyAndCompleteDeliveryWithOtp(
        orderId: order.id,
        enteredOtp: order.handoverOtp,
      ),
      isNull,
    );
    expect(store.allSupplierOrders.last.status, SupplierOrderStatus.delivered);
    expect(store.allSupplierOrders.last.driverName, 'Tariq Hassan');
    expect(store.allSupplierOrders.last.vehiclePlate, 'QA-44910');
  });
}
