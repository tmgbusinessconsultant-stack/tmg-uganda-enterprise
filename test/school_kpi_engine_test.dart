import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';
import 'package:tmg_app/services/analytics/school_kpi_engine.dart';

void main() {
  test('school kpis', () {
    final k = SchoolKpiEngine.compute([
      SchoolStudentModel(
        id: '1',
        admissionNumber: 'S1',
        studentName: 'A',
        className: 'P1',
        termFeesBilledUGX: 100,
        termFeesPaidUGX: 100,
      ),
      SchoolStudentModel(
        id: '2',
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
  });
}
