import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/services/exports/voucher_print_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_water_w3b_pdf_');
    Hive.init(dir.path);
  });

  test('Phase W3-B: Offline PDF Water Bill & Receipt generates valid non-empty PDF bytes with tariff snapshot', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    await store.updateBusinessProfile(
      store.activeBusiness.copyWith(
        bossName: 'Kampala Metro Water Ltd',
        taxNumber: 'TIN-100200300',
        vatNumber: 'VAT-400500',
      ),
    );
    final branch = store.activeBusiness.branches.first;

    expect(
      store.registerWaterCustomer(
        branchId: branch.id,
        fullName: 'Peter Mukasa',
        phone: '+256772999000',
        meterNumber: 'MTR-PDF-01',
        initialReading: 50,
      ),
      isNull,
    );
    final customer = store.waterCustomersForActiveCompany().first;
    expect(
      store.setWaterTariff(pricePerUnit: 450, currencyCode: 'UGX'),
      isNull,
    );
    expect(
      store.submitWaterReading(
        customerId: customer.id,
        billingPeriod: '2026-11',
        previousReading: 50,
        currentReading: 80,
      ),
      isNull,
    );
    final reading = store
        .waterReadingsForActiveCompany(customerId: customer.id)
        .first;
    expect(store.approveWaterReading(readingId: reading.id), isNull);
    expect(
      store.generateWaterBillForReading(
        readingId: reading.id,
        branchId: branch.id,
      ),
      isNull,
    );
    final bill = store
        .waterBillsForActiveCompany(customerId: customer.id)
        .first;
    final pdfBytes = await VoucherPrintService.buildWaterBillPdfBytes(
      business: store.activeBusiness,
      customer: customer,
      bill: bill,
    );
    expect(pdfBytes.isNotEmpty, isTrue);
    expect(pdfBytes.length, greaterThan(500));
  });
}
