import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  group(
    'Audit 04 P0 & P1: Sector Model Tenant Isolation & Currency Neutrality',
    () {
      test('1. Rejects blank tenant businessId on Pharmacy, School & Restaurant creation', () {
        expect(
          () => PharmacyPrescriptionModel(
            id: 'rx_blank',
            businessId: '   ',
            patientName: 'Patient',
            medicinesSummary: 'Med',
            totalFeeUGX: 100,
          ),
          throwsArgumentError,
        );

        expect(
          () => SchoolStudentModel(
            id: 'std_blank',
            businessId: '',
            admissionNumber: 'ADM-1',
            studentName: 'Student',
            className: 'Grade 1',
            termFeesBilledUGX: 500,
          ),
          throwsArgumentError,
        );

        expect(
          () => RestaurantOrderModel(
            id: 'ord_blank',
            businessId: ' ',
            orderNumber: 'ORD-1',
            tableOrCustomer: 'T1',
            itemsSummary: 'Meal',
            totalUGX: 50,
          ),
          throwsArgumentError,
        );
      });

      test('2. Never defaults missing deserialized businessId to biz_001; supports controlled legacy migration', () {
        final legacyRxMap = {
          'id': 'rx_legacy',
          'patientName': 'Amina',
          'medicinesSummary': 'Amox',
          'totalFeeUGX': 250,
        };

        expect(
          () => PharmacyPrescriptionModel.fromMap(legacyRxMap),
          throwsFormatException,
        );

        final migrated = PharmacyPrescriptionModel.fromMap(
          legacyRxMap,
          fallbackBusinessId: 'biz_rightful_owner',
          fallbackCurrencyCode: 'QAR',
        );
        expect(migrated.businessId, 'biz_rightful_owner');
        expect(migrated.currencyCode, 'QAR');
        expect(migrated.totalFeeAmount, 250);
      });

      test('3. Preserves international ISO currency codes consistently across serialization round-trips', () {
        final rx = PharmacyPrescriptionModel(
          id: 'rx_qar',
          businessId: 'biz_doha_01',
          patientName: 'Khalid',
          medicinesSummary: 'Vitamin D',
          totalFeeUGX: 120,
          currencyCode: 'qar',
        );
        final rxRestored = PharmacyPrescriptionModel.fromMap(rx.toMap());
        expect(rxRestored.currencyCode, 'QAR');
        expect(rxRestored.businessId, 'biz_doha_01');

        final student = SchoolStudentModel(
          id: 'std_aed',
          businessId: 'biz_dubai_01',
          admissionNumber: 'DXB-101',
          studentName: 'Layla',
          className: 'Year 4',
          termFeesBilledUGX: 4500,
          currencyCode: 'AED',
        );
        final studentRestored = SchoolStudentModel.fromMap(student.toMap());
        expect(studentRestored.currencyCode, 'AED');
        expect(studentRestored.termFeesBilledAmount, 4500);

        final order = RestaurantOrderModel(
          id: 'ord_kes',
          businessId: 'biz_nairobi_01',
          orderNumber: 'NRB-9',
          tableOrCustomer: 'Table 2',
          itemsSummary: 'Nyama Choma',
          totalUGX: 3200,
          currencyCode: 'KES',
        );
        final orderRestored = RestaurantOrderModel.fromMap(order.toMap());
        expect(orderRestored.currencyCode, 'KES');
        expect(orderRestored.orderBaseAmount, 3200);
      });
    },
  );
}
