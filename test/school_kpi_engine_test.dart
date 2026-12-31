import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';
import 'package:tmg_app/services/analytics/school_kpi_engine.dart';

void main() {
  test('school kpis', () {
    final k = SchoolKpiEngine.compute([
      SchoolStudentModel(
        id: '1',
        businessId: 'biz_test_sch',
        admissionNumber: 'S1',
        studentName: 'A',
        className: 'P1',
        termFeesBilledUGX: 100,
        termFeesPaidUGX: 100,
      ),
      SchoolStudentModel(
        id: '2',
        businessId: 'biz_test_sch',
        admissionNumber: 'S2',
        studentName: 'B',
        className: 'P1',
        termFeesBilledUGX: 100,
        termFeesPaidUGX: 50,
      ),
    ]);
    expect(k.collectionRate, 0.75);
    expect(k.fullyPaidShare, 0.5);
    expect(k.avgClassSize, 2);
    final now = DateTime(2026, 3, 1);
    final k2 = SchoolKpiEngine.compute([
      SchoolStudentModel(
        id: '3',
        businessId: 'biz_test_sch',
        admissionNumber: 'S3',
        studentName: 'C',
        className: 'P2',
        termFeesBilledUGX: 100,
        termFeesPaidUGX: 60,
        bursaryUGX: 40,
      ),
      SchoolStudentModel(
        id: '4',
        businessId: 'biz_test_sch',
        admissionNumber: 'S4',
        studentName: 'D',
        className: 'P2',
        termFeesBilledUGX: 100,
        studentStatus: 'left',
      ),
      SchoolStudentModel(
        id: '5',
        businessId: 'biz_test_sch',
        admissionNumber: 'S5',
        studentName: 'E',
        className: 'P2',
        termFeesBilledUGX: 100,
        termFeesPaidUGX: 30,
        charges: [
          SchoolFeeCharge(
            term: 'T1',
            label: 'Fees',
            amount: 100,
            chargedAt: DateTime(2025, 12, 1),
          ),
        ],
      ),
    ], now: now);
    expect(k2.students, 2);
    expect(k2.collectionRate, closeTo(90 / 160, 1e-9));
    expect(k2.staleArrears, 70);
    expect(k2.defaulters, 1);
    expect(k2.inactiveArrears, 100);
    expect(k2.bursaryShare, closeTo(40 / 200, 1e-9));
    expect(k2.largestClass, 2);
    expect(k.zeroPaid, 0);
  });
}
