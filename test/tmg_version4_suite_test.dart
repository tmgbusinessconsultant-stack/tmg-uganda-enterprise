import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group(
    'TMG Business Suite v4.0 \u2014 Pharmacy, School & Restaurant Modules',
    () {
      test('1. Pharmacy Prescriptions & Dispensing Flow', () {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.addPharmacyPrescription(
          patientName: 'Amina Nabukenya',
          patientPhone: '+256772555999',
          doctorName: 'Dr. Ssemogerere',
          medicinesSummary: 'Amoxicillin 500mg + Paracetamol',
          dosageInstructions: '1x3 for 5 days',
          allergiesOrNotes: 'No penicillin allergy',
          totalFeeUGX: 25000,
        );
        expect(store.prescriptions.length, 1);
        expect(store.prescriptions.first.isDispensed, isFalse);
        store.dispensePrescription(store.prescriptions.first.id);
        expect(store.prescriptions.first.isDispensed, isTrue);
      });
      test('2. School Student Admissions & Term Fees Balance Math', () {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.addSchoolStudent(
          studentName: 'Brian Wasswa',
          className: 'P.6',
          guardianPhone: '+256701777888',
          termFeesBilledUGX: 650000,
          initialPaidUGX: 400000,
        );
        expect(store.schoolStudents.length, 1);
        expect(store.totalSchoolFeesBalanceUGX, 250000);
        final err = store.recordSchoolFeePayment(
          studentId: store.schoolStudents.first.id,
          paymentUGX: 250000,
        );
        expect(err, isNull);
        expect(store.totalSchoolFeesBalanceUGX, 0);
        expect(store.totalSchoolFeesCollectedUGX, 650000);
      });
      test('3. Restaurant & Cafe Kitchen Ticket Status Progression', () {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.createRestaurantOrder(
          orderType: 'Dine In',
          tableOrCustomer: 'Table 7',
          itemsSummary: '2x Whole Tilapia + Posho + Passion Juice',
          totalUGX: 54000,
        );
        expect(store.restaurantOrders.length, 1);
        final order = store.restaurantOrders.first;
        expect(order.status, 'Pending');
        store.advanceRestaurantOrderStatus(order.id);
        expect(order.status, 'Preparing');
        store.advanceRestaurantOrderStatus(order.id);
        expect(order.status, 'Ready');
        store.advanceRestaurantOrderStatus(order.id);
        expect(order.status, 'Served');
      });
    },
  );
}
