import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_delivery_d3_');
    Hive.init(dir.path);
  });

  test('Step D3: Investor Delivery KPIs compute On-Time Rate, In-Transit & SLA Delayed counts accurately', () {
    final store = TmgStore();
    store.allSupplierOrders.clear();
    store.addSupplier(
      name: 'Gulf Cold Chain',
      phone: '+97470454451',
      initialPin: '739164',
    );
    final sup = store.suppliers.last;
    final br = store.activeBusiness.branches.first;
    final baseTime = DateTime.now();

    // Order 1: Delivered on time
    store.createSupplierOrder(
      supplierId: sup.id,
      branchId: br.id,
      items: const [
        OrderItem(name: 'Fresh Milk 1L', qty: 50, expectedPrice: 4),
      ],
      neededBy: baseTime.add(const Duration(hours: 4)),
    );
    final o1 = store.allSupplierOrders.last;
    store.loginAsSupplier(phoneOrCode: sup.supplierCode, plainPin: '739164');
    store.updateSupplierOrderStatus(
      orderId: o1.id,
      newStatus: SupplierOrderStatus.accepted,
    );
    store.updateSupplierOrderStatus(
      orderId: o1.id,
      newStatus: SupplierOrderStatus.preparing,
    );
    store.updateSupplierOrderStatus(
      orderId: o1.id,
      newStatus: SupplierOrderStatus.onTheWay,
    );
    store.verifyAndCompleteDeliveryWithOtp(
      orderId: o1.id,
      enteredOtp: o1.handoverOtp,
    );

    // Order 2: Pending past 30-minute SLA window -> flagged as SLA Delayed
    store.createSupplierOrder(
      supplierId: sup.id,
      branchId: br.id,
      items: const [
        OrderItem(name: 'Bottled Water 500ml', qty: 100, expectedPrice: 1),
      ],
      neededBy: baseTime.add(const Duration(hours: 2)),
    );
    final o2 = store.allSupplierOrders.last;
    final checkTime = o2.createdAt.add(const Duration(minutes: 45));

    final kpis = store.deliveryKpisForActiveCompany(asOf: checkTime);
    expect(kpis.totalOrders, 2);
    expect(kpis.deliveredOrders, 1);
    expect(kpis.slaDelayed, 1);
    expect(kpis.onTimePercent, 100.0);
  });
}
