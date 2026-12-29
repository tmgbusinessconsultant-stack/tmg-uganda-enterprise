import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  test('shift litres, expected, shortage variance', () {
    final sh = FuelShiftModel(
      id: 'f1',
      pumpId: 'p1',
      openingMeter: 1000,
      closingMeter: 1120,
      pricePerLitre: 3000,
      cashCollected: 300000,
      mobileCollected: 50000,
    );
    expect(sh.litresSold, 120);
    expect(sh.expectedSales, 360000);
    expect(sh.variance, -10000);
    expect(sh.isShort, isTrue);
    final back = FuelShiftModel.fromMap(sh.toMap());
    expect(back.litresSold, 120);
  });
  test('pump low tank', () {
    final p = FuelPumpModel(
      id: 'p1',
      name: 'Pump 1',
      tankCapacityLitres: 10000,
      tankLevelLitres: 1000,
    );
    expect(p.tankPct, 10);
    expect(p.isLowTank, isTrue);
  });
}
