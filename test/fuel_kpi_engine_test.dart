import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/analytics/fuel_kpi_engine.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  test('fuel kpis', () {
    final k = FuelKpiEngine.compute([
      CatalogItemModel(
        id: '1',
        branchId: 'b',
        name: 'Petrol PMS',
        category: 'Petrol (PMS)',
        costPriceUGX: 4000,
        sellingPriceUGX: 4500,
        stockQty: 300,
        unitsSold: 300,
      ),
      CatalogItemModel(
        id: '2',
        branchId: 'b',
        name: 'Oil',
        category: 'Engine Lubricants',
        costPriceUGX: 10000,
        sellingPriceUGX: 15000,
        stockQty: 5,
        unitsSold: 10,
      ),
    ]);
    expect(k.marginPerLitre, 500);
    expect(k.daysCover, 30);
    expect(k.nonFuelShare, closeTo(150000 / 1500000, 1e-9));
    final now = DateTime(2026, 1, 31);
    final s2 = FuelKpiEngine.compute(
      [],
      from: now.subtract(const Duration(days: 30)),
      to: now,
      pumps: [FuelPumpModel(id: 'p', name: 'P1', tankLevelLitres: 600)],
      shifts: [
        FuelShiftModel(
          id: 's',
          pumpId: 'p',
          openingMeter: 1000,
          closingMeter: 1300,
          pricePerLitre: 5000,
          cashCollected: 1400000,
          createdAt: now,
        ),
        FuelShiftModel(
          id: 'old',
          pumpId: 'p',
          openingMeter: 0,
          closingMeter: 9999,
          pricePerLitre: 5000,
          createdAt: DateTime(2025),
        ),
      ],
    );
    expect(s2.litresSold, 300);
    expect(s2.daysCover, 60);
    expect(s2.shortfallPct, closeTo(100000 / 1500000, 1e-9));
    expect(s2.shortShifts, 1);
    final s3 = FuelKpiEngine.compute(
      [],
      from: now.subtract(const Duration(days: 30)),
      to: now,
      pumps: [
        FuelPumpModel(
          id: 'p',
          name: 'P1',
          tankCapacityLitres: 1000,
          tankLevelLitres: 100,
        ),
      ],
      shifts: [
        FuelShiftModel(
          id: 'a',
          pumpId: 'p',
          openingMeter: 0,
          closingMeter: 100,
          pricePerLitre: 5000,
          cashCollected: 400000,
          creditGiven: 50000,
          createdAt: now,
        ),
        FuelShiftModel(
          id: 'b',
          pumpId: 'p',
          openingMeter: 100,
          closingMeter: 200,
          pricePerLitre: 5000,
          cashCollected: 550000,
          createdAt: now,
        ),
        FuelShiftModel(
          id: 'c',
          pumpId: 'p',
          openingMeter: 200,
          closingMeter: 150,
          pricePerLitre: 5000,
          createdAt: now,
        ),
      ],
    );
    expect(s3.shortfallPct, 0);
    expect(s3.grossShortfallPct, closeTo(50000 / 1000000, 1e-9));
    expect(s3.creditShare, closeTo(0.05, 1e-9));
    expect(s3.lowTanks, 1);
    expect(s3.minTankPct, closeTo(0.1, 1e-9));
    expect(s3.rollbackShifts, 1);
  });
}
