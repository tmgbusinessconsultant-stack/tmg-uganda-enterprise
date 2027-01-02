import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  test('Phase 20 & 21 Governance: Property Rentals over-payment/vacant/billing gates & Pharmacy duplicate-dispensing prevention', () async {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Pearl Tower & Care Clinic',
      bossName: 'Dr.Tariq Al-Jaber',
      bossPin: '8492',
      phone: '+97470454450',
      type: BusinessType.pharmacy,
      planName: 'Enterprise Plan',
      feeUGX: 0,
      currencyCode: 'QAR',
      branchName: 'Doha Branch',
      openTime: '08:00',
      closeTime: '22:00',
      managerPin: '6193',
    );
    final bizId = store.activeBusiness.id;
    expect(
      store.addRentalUnit(
        propertyName: 'Pearl Heights',
        unitNumber: 'A-101',
        monthlyRentUGX: 4500.0,
        tenantName: '',
      ),
      isNull,
    );
    expect(
      store.addRentalUnit(
        propertyName: 'Pearl Heights',
        unitNumber: 'A-101',
        monthlyRentUGX: 4500.0,
      ),
      contains('already exists'),
    );
    final vacantUnit = store.rentalUnits.first;
    expect(
      store.recordRentPayment(
        unitId: vacantUnit.id,
        periodLabel: '2026-12',
        amountUGX: 4500.0,
      ),
      contains('Assign an active tenant'),
    );
    expect(
      store.addRentalUnit(
        propertyName: 'Pearl Heights',
        unitNumber: 'B-202',
        monthlyRentUGX: 4500.0,
        tenantName: 'Mariam Al-Khater',
        tenantPhone: '+97433009911',
      ),
      isNull,
    );
    final occUnit = store.rentalUnits.firstWhere(
      (u) => u.unitNumber == 'B-202',
    );
    expect(
      store.recordRentPayment(
        unitId: occUnit.id,
        periodLabel: '2026-12',
        amountUGX: 5000.0,
      ),
      contains('exceeds unit arrears'),
    );
    expect(
      store.recordRentPayment(
        unitId: occUnit.id,
        periodLabel: '2026-12',
        amountUGX: 4500.0,
      ),
      isNull,
    );
    expect(occUnit.arrearsUGX, 0.0);
    store.currentUserRole = 'WORKER';
    expect(
      store.recordRentPayment(
        unitId: occUnit.id,
        periodLabel: '2027-01',
        amountUGX: 0,
        addNewMonthBill: true,
      ),
      contains('authorization required'),
    );
    store.currentUserRole = 'BOSS';
    expect(
      store.recordRentPayment(
        unitId: occUnit.id,
        periodLabel: '2027-01',
        amountUGX: 0,
        addNewMonthBill: true,
      ),
      isNull,
    );
    expect(occUnit.arrearsUGX, 4500.0);
    expect(
      store.addPharmacyPrescription(
        patientName: 'Omar Al-Naimi',
        allergiesOrNotes: 'Penicillin allergy',
        doctorName: 'Dr. Layla Mahmoud',
        medicinesSummary: 'Azithromycin 500mg x 3 tabs',
        totalFeeUGX: 85.0,
      ),
      isNull,
    );
    final rx = store.prescriptions.first;
    expect(store.dispensePrescription(rx.id), isNull);
    expect(rx.isDispensed, isTrue);
    expect(
      store.dispensePrescription(rx.id),
      contains('already been dispensed'),
    );
    var logs = await AuditLogService.recentLogs(businessId: bizId);
    for (
      var i = 0;
      i < 20 &&
          !(logs.any((l) => l.action == 'RENT_PAYMENT_RECORDED') &&
              logs.any((l) => l.action == 'PHARMACY_RX_DISPENSED'));
      i++
    ) {
      await Future.delayed(const Duration(milliseconds: 100));
      logs = await AuditLogService.recentLogs(businessId: bizId);
    }
    expect(logs.any((l) => l.action == 'RENTAL_UNIT_ADDED'), isTrue);
    expect(logs.any((l) => l.action == 'RENT_PAYMENT_RECORDED'), isTrue);
    expect(logs.any((l) => l.action == 'RENT_MONTH_BILLED'), isTrue);
    expect(logs.any((l) => l.action == 'PHARMACY_RX_CREATED'), isTrue);
    expect(logs.any((l) => l.action == 'PHARMACY_RX_DISPENSED'), isTrue);
  });
}
