import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/services/exports/voucher_print_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_water_w5_');
    Hive.init(dir.path);
  });
  test('Phase W5: Meter QR Scan lookup, Express Submit & Auto-Bill, Spike Anomaly Guard & QR Sticker PDF', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final branch = store.activeBusiness.branches.first;
    expect(
      store.registerWaterCustomer(
        branchId: branch.id,
        fullName: 'Amina Hassan',
        phone: '+97455889900',
        meterNumber: 'MTR-QR-77',
        initialReading: 100.0,
      ),
      isNull,
    );
    final cust = store.waterCustomersForActiveCompany().first;
    expect(
      store.setWaterTariff(pricePerUnit: 3.0, currencyCode: 'QAR'),
      isNull,
    );
    // 1. Scan lookup by TMG-METER QR payload, Meter #, and Customer Code
    expect(
      store.findWaterCustomerByScanCode('TMG-METER:MTR-QR-77')?.id,
      cust.id,
    );
    expect(store.findWaterCustomerByScanCode('mtr-qr-77')?.id, cust.id);
    expect(store.findWaterCustomerByScanCode(cust.customerCode)?.id, cust.id);
    // 2. Express 1-Tap Submit & Auto-Bill
    expect(
      store.submitAndAutoBillWaterReading(
        customerId: cust.id,
        billingPeriod: '2026-11',
        previousReading: 100.0,
        currentReading: 120.0,
        photoId: 'meter_nov_2026.jpg',
      ),
      isNull,
    );
    final bills = store.waterBillsForActiveCompany(customerId: cust.id);
    expect(bills.length, 1);
    expect(bills.first.totalAmount, 60.0);
    // 3. Spike anomaly guard (> 3x average 20 m3)
    expect(
      store.isWaterReadingSpike(customerId: cust.id, consumption: 25.0),
      isFalse,
    );
    expect(
      store.isWaterReadingSpike(customerId: cust.id, consumption: 85.0),
      isTrue,
    );
    // 4. Printable QR Sticker PDF generation
    final qrPdfBytes = await VoucherPrintService.buildWaterMeterQrTagPdfBytes(
      business: store.activeBusiness,
      customer: cust,
    );
    expect(qrPdfBytes.isNotEmpty, isTrue);
  });
}
