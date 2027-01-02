import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/water_billing_models.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_water_w3a_');
    Hive.init(dir.path);
  });
  group('Phase W3-A: Water Customer Document Vault & Overdue Aging Engine', () {
    test('1. Document Vault adds, blocks duplicates, removes attachments & logs audit trail', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branch = store.activeBusiness.branches.first;
      expect(
        store.registerWaterCustomer(
          branchId: branch.id,
          fullName: 'Aisha Nakato',
          phone: '+256772888999',
          meterNumber: 'MTR-W3-DOC',
        ),
        isNull,
      );
      final cust = store.waterCustomersForActiveCompany().first;
      expect(
        store.addWaterCustomerDocument(
          customerId: cust.id,
          documentLabel: 'National_ID_Aisha.pdf',
        ),
        isNull,
      );
      expect(
        store.addWaterCustomerDocument(
          customerId: cust.id,
          documentLabel: 'Installation_Agreement.jpg',
        ),
        isNull,
      );
      expect(
        store.addWaterCustomerDocument(
          customerId: cust.id,
          documentLabel: 'national_id_aisha.pdf',
        ),
        contains('already attached'),
      );
      expect(
        store.waterCustomersForActiveCompany().first.attachmentIds.length,
        2,
      );
      expect(
        store.removeWaterCustomerDocument(
          customerId: cust.id,
          documentLabel: 'National_ID_Aisha.pdf',
        ),
        isNull,
      );
      expect(store.waterCustomersForActiveCompany().first.attachmentIds, [
        'Installation_Agreement.jpg',
      ]);
      final logs = await AuditLogService.all();
      final actions = logs.map((e) => e.action).toSet();
      expect(actions.contains('WATER_CUSTOMER_DOC_ADDED'), isTrue);
      expect(actions.contains('WATER_CUSTOMER_DOC_REMOVED'), isTrue);
    });
    test('2. Overdue Aging buckets (notYetDue, 1-30d, 31-60d, 60+d) & markOverdueWaterBills work cleanly', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.allWaterBills.clear();
      final asOf = DateTime(2026, 11, 24);
      // Bill 1: Not yet due (due in 5 days) -> 10,000
      store.allWaterBills.add(
        WaterBillModel(
          id: 'wb_1',
          billNumber: 'WBILL-001',
          companyId: store.activeBusinessId,
          branchId: 'br_001',
          customerId: 'c1',
          customerName: 'C1',
          meterNumber: 'M1',
          billingPeriod: '2026-11',
          previousReading: 0,
          currentReading: 25,
          consumption: 25,
          tariffPerUnit: 400,
          currencyCode: 'UGX',
          tariffVersion: 1,
          currentCharge: 10000,
          totalAmount: 10000,
          dueDate: asOf.add(const Duration(days: 5)),
        ),
      );
      // Bill 2: 15 days overdue -> 20,000
      store.allWaterBills.add(
        WaterBillModel(
          id: 'wb_2',
          billNumber: 'WBILL-002',
          companyId: store.activeBusinessId,
          branchId: 'br_001',
          customerId: 'c2',
          customerName: 'C2',
          meterNumber: 'M2',
          billingPeriod: '2026-10',
          previousReading: 0,
          currentReading: 50,
          consumption: 50,
          tariffPerUnit: 400,
          currencyCode: 'UGX',
          tariffVersion: 1,
          currentCharge: 20000,
          totalAmount: 20000,
          dueDate: asOf.subtract(const Duration(days: 15)),
        ),
      );
      // Bill 3: 45 days overdue -> 30,000
      store.allWaterBills.add(
        WaterBillModel(
          id: 'wb_3',
          billNumber: 'WBILL-003',
          companyId: store.activeBusinessId,
          branchId: 'br_001',
          customerId: 'c3',
          customerName: 'C3',
          meterNumber: 'M3',
          billingPeriod: '2026-09',
          previousReading: 0,
          currentReading: 75,
          consumption: 75,
          tariffPerUnit: 400,
          currencyCode: 'UGX',
          tariffVersion: 1,
          currentCharge: 30000,
          totalAmount: 30000,
          dueDate: asOf.subtract(const Duration(days: 45)),
        ),
      );
      // Bill 4: 75 days overdue -> 40,000
      store.allWaterBills.add(
        WaterBillModel(
          id: 'wb_4',
          billNumber: 'WBILL-004',
          companyId: store.activeBusinessId,
          branchId: 'br_001',
          customerId: 'c4',
          customerName: 'C4',
          meterNumber: 'M4',
          billingPeriod: '2026-08',
          previousReading: 0,
          currentReading: 100,
          consumption: 100,
          tariffPerUnit: 400,
          currencyCode: 'UGX',
          tariffVersion: 1,
          currentCharge: 40000,
          totalAmount: 40000,
          dueDate: asOf.subtract(const Duration(days: 75)),
        ),
      );
      final marked = store.markOverdueWaterBills(asOf: asOf);
      expect(marked, 3);
      final aging = store.waterOverdueAgingForActiveCompany(asOf: asOf);
      expect(aging.notYetDue, 10000.0);
      expect(aging.days1To30, 20000.0);
      expect(aging.days31To60, 30000.0);
      expect(aging.days60Plus, 40000.0);
      expect(aging.totalOverdue, 90000.0);
      expect(aging.overdueBillCount, 3);
    });
  });
}
