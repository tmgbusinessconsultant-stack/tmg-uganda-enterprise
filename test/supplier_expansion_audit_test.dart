import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/operations/supplier_audit_export_sheet.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_supplier_expansion_');
    Hive.init(dir.path);
  });
  group('Phase 4: Expansion Ready - Multi-Branch, Multi-Currency, Multi-Supplier & Audit Export', () {
    test('1. Multi-branch coordinates, multi-currency (QAR/UGX/KES), multi-supplier & Boss PIN reset work cleanly', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.activeBusiness.branches.add(
        BranchModel(
          id: 'br_westlands',
          name: 'Westlands Branch',
          openTime: '08:00',
          closeTime: '22:00',
          workers: [],
          latitude: -1.2648,
          longitude: 36.8049,
        ),
      );
      // Add multiple suppliers across currencies
      for (final currency in ['QAR', 'UGX', 'KES']) {
        await store.updateCompanyCurrency(currency);
        store.addSupplier(
          name: 'Supplier $currency',
          phone: '+25470011122$currency'.replaceAll(RegExp(r'[^0-9+]'), '1'),
          initialPin: '749261',
        );
        final sup = store.suppliers.firstWhere(
          (s) => s.name == 'Supplier $currency',
        );
        expect(sup.toMap().containsKey('pin'), isFalse); // Never plaintext PIN
        store.createSupplierOrder(
          supplierId: sup.id,
          branchId: 'br_westlands',
          items: const [
            OrderItem(name: 'Bulk Flour 50kg', qty: 4, expectedPrice: 50),
          ],
        );
        final order = store.supplierOrders.firstWhere(
          (o) => o.supplierId == sup.id,
        );
        expect(order.currencyCode, currency);
        expect(order.branchName, 'Westlands Branch');
      }
      // Boss Reset Supplier PIN forces mustChangePin = true
      final targetSup = store.suppliers.first;
      expect(
        store.resetSupplierPinByBoss(
          supplierId: targetSup.id,
          newInitialPin: '859371',
        ),
        isNull,
      );
      final refreshed = store.suppliers.firstWhere((s) => s.id == targetSup.id);
      expect(refreshed.mustChangePin, isTrue);
    });
    test('2. Boss Audit Log filters by Supplier, Event Type & Date and exports valid CSV', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.addSupplier(
        name: 'Mombasa Port Traders',
        phone: '+254711000999',
        initialPin: '739164',
      );
      final sup = store.suppliers.first;
      store.loginAsSupplier(phoneOrCode: sup.supplierCode, plainPin: '739164');
      store.logout();
      final loginOnly = SupplierAuditExportSheet.filterEntries(
        entries: store.supplierAuditLogs,
        supplierIdFilter: sup.id,
        eventTypeFilter: 'LOGIN',
      );
      expect(loginOnly.length, 1);
      final csv = SupplierAuditExportSheet.buildCsv(
        entries: store.supplierAuditLogs,
        supplierIdFilter: sup.id,
      );
      expect(
        csv,
        contains(
          'Timestamp,SupplierID,SupplierName,OrderID,EventType,Details,DeviceID',
        ),
      );
      expect(csv, contains('Mombasa Port Traders'));
      expect(csv, contains('LOGIN'));
      expect(csv, contains('LOGOUT'));
    });
  });
}
