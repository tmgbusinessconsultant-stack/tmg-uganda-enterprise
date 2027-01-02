import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/features/water/water_collector_sheet_screen.dart';
import 'package:tmg_app/models/water_billing_models.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_water_w4b_');
    Hive.init(dir.path);
  });
  testWidgets(
    'Phase W4-B: WaterCollectorSheetScreen displays open route bills & updates reconciliation totals',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branch = store.activeBusiness.branches.first;
      expect(
        store.registerWaterCustomer(
          branchId: branch.id,
          fullName: 'Beatrice Namazzi',
          phone: '+256772555111',
          meterNumber: 'MTR-COL-01',
          initialReading: 10,
        ),
        isNull,
      );
      final cust = store.waterCustomersForActiveCompany().first;
      store.setWaterTariff(pricePerUnit: 500, currencyCode: 'UGX');
      store.submitWaterReading(
        customerId: cust.id,
        billingPeriod: '2026-11',
        previousReading: 10,
        currentReading: 40,
      );
      final reading = store
          .waterReadingsForActiveCompany(customerId: cust.id)
          .first;
      store.approveWaterReading(readingId: reading.id);
      store.generateWaterBillForReading(
        readingId: reading.id,
        branchId: branch.id,
      );
      final bill = store.waterBillsForActiveCompany(customerId: cust.id).first;
      expect(bill.totalAmount, 15000.0);
      await tester.pumpWidget(
        MaterialApp(home: WaterCollectorSheetScreen(store: store)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Beatrice Namazzi'), findsOneWidget);
      expect(find.text('Collect'), findsOneWidget);
      expect(
        store.recordWaterPayment(
          billId: bill.id,
          amount: 15000,
          method: 'Mobile Money',
          reference: 'MM-777',
        ),
        isNull,
      );
      await tester.pumpAndSettle();
      expect(
        store.waterBillsForActiveCompany(customerId: cust.id).first.status,
        WaterBillStatus.paid,
      );
      expect(find.text('All bills in this route are settled!'), findsOneWidget);
    },
  );
}
