import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/water_customer_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  test('Phase 17 Water Billing Governance', () async {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Lusail & Doha Water Utility',
      bossName: 'Eng. Nasser Al-Thani',
      bossPin: '8492',
      phone: '+97470454450',
      type: BusinessType.water,
      planName: 'Enterprise Plan',
      feeUGX: 0,
      currencyCode: 'QAR',
      branchName: 'Zone A Station',
      openTime: '07:00',
      closeTime: '19:00',
      managerPin: '6193',
    );
    final bizId = store.activeBusiness.id;
    final branchId = store.activeBusiness.branches.first.id;
    final cust = WaterCustomerModel(
      id: 'wc_001',
      companyId: bizId,
      branchId: branchId,
      customerCode: 'WTR-001',
      fullName: 'Al-Rayyan Residence Block 4',
      phone: '+97433001122',
      meterNumber: 'MTR-99812',
      zoneName: 'Zone A',
      initialReading: 120.0,
    );
    store.allWaterCustomers.add(cust);
    store.currentUserRole = 'WORKER';
    expect(
      store.setWaterTariff(pricePerUnit: 5.5, currencyCode: 'QAR'),
      contains('authorization required'),
    );
    store.currentUserRole = 'BOSS';
    expect(
      store.setWaterTariff(pricePerUnit: 5.5, currencyCode: 'QAR'),
      isNull,
    );
    store.currentUserRole = 'WORKER';
    expect(
      store.submitWaterReading(
        customerId: cust.id,
        billingPeriod: '2026-12',
        previousReading: 120.0,
        currentReading: 115.0,
      ),
      contains('less than previous reading'),
    );
    expect(
      store.submitWaterReading(
        customerId: cust.id,
        billingPeriod: '2026-12',
        previousReading: 120.0,
        currentReading: 140.0,
      ),
      isNull,
    );
    final reading = store.waterReadingsForActiveCompany().first;
    expect(
      store.generateWaterBillForReading(
        readingId: reading.id,
        branchId: branchId,
      ),
      contains('must be approved'),
    );
    expect(
      store.approveWaterReading(readingId: reading.id),
      contains('approval required'),
    );
    store.currentUserRole = 'BOSS';
    expect(store.approveWaterReading(readingId: reading.id), isNull);
    expect(
      store.generateWaterBillForReading(
        readingId: reading.id,
        branchId: branchId,
      ),
      isNull,
    );
    final bill = store.waterBillsForActiveCompany().first;
    expect(bill.balanceDue, 110.0);
    expect(
      store.recordWaterPayment(
        billId: bill.id,
        amount: 150.0,
        method: 'Card / Bank Transfer',
      ),
      contains('exceeds balance due'),
    );
    expect(
      store.recordWaterPayment(
        billId: bill.id,
        amount: 110.0,
        method: 'Card / Bank Transfer',
        reference: 'TXN-QAR-771',
      ),
      isNull,
    );
    expect(store.waterBillsForActiveCompany().first.balanceDue, 0.0);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final logs = await AuditLogService.recentLogs(businessId: bizId);
    expect(logs.any((l) => l.action == 'WATER_READING_APPROVED'), isTrue);
    expect(logs.any((l) => l.action == 'WATER_BILL_GENERATED'), isTrue);
    expect(logs.any((l) => l.action == 'WATER_PAYMENT_RECORDED'), isTrue);
  });
}
