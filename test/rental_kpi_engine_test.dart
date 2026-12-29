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
    expect(k.vacancyLoss, 100);
    expect(k.arrearsMonths, closeTo(0.2, 1e-9));
    final k2 = RentalKpiEngine.compute(
      [
        RentalUnitModel(
          id: '1',
          propertyName: 'P',
          unitNumber: '1',
          monthlyRentUGX: 100,
          tenantName: 'A',
          totalBilledUGX: 1000,
          totalPaidUGX: 900,
        ),
      ],
      payments: [
        RentPaymentModel(
          id: 'p1',
          unitId: '1',
          unitLabel: '1',
          tenantName: 'A',
          periodLabel: 'Mar',
          amountUGX: 50,
          paidAt: DateTime(2026, 3, 5),
        ),
      ],
      now: DateTime(2026, 3, 10),
    );
    expect(k2.collectedThisMonth, 50);
    expect(k2.economicOccupancy, 0.5);
    expect(k2.unitsPaidThisMonth, 1);
    expect(k2.monthCollectionOfRoll, 0.5);
    expect(k.vacantUnits, 1);
    expect(k.topArrearsShare, 1.0);
    expect(k.prepaid, 0);
  });
}
