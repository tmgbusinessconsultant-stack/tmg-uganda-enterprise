import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_supplier_rbac_v2_');
    Hive.init(dir.path);
  });

  group('Phase 2: RBAC, Route Guards & Strict Supplier Isolation', () {
    test('1. Supplier A cannot see Supplier B orders & cannot update Supplier B order', () {
      final store = TmgStore();
      store.addSupplier(
        name: 'Supplier Alpha',
        phone: '+97470001111',
        initialPin: '741963',
      );
      store.addSupplier(
        name: 'Supplier Beta',
        phone: '+97470002222',
        initialPin: '852963',
      );

      final supA = store.suppliers.firstWhere(
        (s) => s.name == 'Supplier Alpha',
      );
      final supB = store.suppliers.firstWhere((s) => s.name == 'Supplier Beta');
      final branch = store.activeBusiness.branches.first;

      store.createSupplierOrder(
        supplierId: supA.id,
        branchId: branch.id,
        items: const [
          OrderItem(name: 'Alpha Rice 25kg', qty: 10, expectedPrice: 80),
        ],
      );
      store.createSupplierOrder(
        supplierId: supB.id,
        branchId: branch.id,
        items: const [
          OrderItem(name: 'Beta Sugar 50kg', qty: 5, expectedPrice: 120),
        ],
      );

      final orderB = store.supplierOrders.firstWhere(
        (o) => o.supplierId == supB.id,
      );

      final loginA = store.loginAsSupplier(
        phoneOrCode: supA.supplierCode,
        plainPin: '741963',
      );
      expect(loginA.success, isTrue);
      expect(store.currentUserRole, 'SUPPLIER');

      final visibleToA = store.supplierOrdersForCurrentSupplier();
      expect(visibleToA.length, 1);
      expect(visibleToA.first.supplierId, supA.id);
      expect(visibleToA.any((o) => o.supplierId == supB.id), isFalse);

      final hijackErr = store.updateSupplierOrderStatus(
        orderId: orderB.id,
        newStatus: SupplierOrderStatus.accepted,
      );
      expect(hijackErr, contains('Unauthorized'));
    });

    test('2. Route Guards block Supplier from Payroll/Expenses/Boss routes, Boss sees all, Logout clears session & cache', () {
      final store = TmgStore();
      store.addSupplier(
        name: 'Nile Logistics',
        phone: '+256772333444',
        initialPin: '963852',
      );
      final sup = store.suppliers.first;
      final branch = store.activeBusiness.branches.first;
      store.createSupplierOrder(
        supplierId: sup.id,
        branchId: branch.id,
        items: const [
          OrderItem(name: 'Cooking Oil 20L', qty: 4, expectedPrice: 95),
        ],
      );

      final login = store.loginAsSupplier(
        phoneOrCode: sup.phone,
        plainPin: '963852',
      );
      expect(login.success, isTrue);

      expect(store.canAccessRoute('/payroll'), isFalse);
      expect(store.canAccessRoute('/expenses'), isFalse);
      expect(store.canAccessRoute('/reports'), isFalse);
      expect(store.canAccessRoute('/boss'), isFalse);
      expect(store.canAccessRoute('/supplier/orders'), isTrue);

      store.logout();
      expect(store.currentUserRole, isNull);
      expect(store.currentSupplierId, isNull);
      expect(store.supplierAuth.activeSession, isNull);
      expect(store.supplierOrdersForCurrentSupplier(), isEmpty);

      store.currentUserRole = 'BOSS';
      expect(store.canAccessRoute('/payroll'), isTrue);
      expect(store.supplierOrders.isNotEmpty, isTrue);
    });
  });
}
