import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/rental_model.dart';
import 'package:tmg_app/services/analytics/rental_kpi_engine.dart';

void main() {
  test('rental kpis', () {
    final k = RentalKpiEngine.compute([
      RentalUnitModel(
        id: '1',
        propertyName: 'P',
        unitNumber: '1',
        monthlyRentUGX: 100,
        tenantName: 'A',
        totalBilledUGX: 100,
        totalPaidUGX: 80,
      ),
      RentalUnitModel(
        id: '2',
        propertyName: 'P',
        unitNumber: '2',
        monthlyRentUGX: 100,
      ),
    ]);
    expect(k.occupancy, 0.5);
    expect(k.collectionRate, 0.8);
    expect(k.economicOccupancy, 0.4);
    expect(k.arrears, 20);
  });
}
