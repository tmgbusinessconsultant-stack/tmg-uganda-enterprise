import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/water_billing_models.dart';
import 'package:tmg_app/services/analytics/water_kpi_engine.dart';

WaterBillModel bill(double paid, DateTime due) => WaterBillModel(
  id: '1',
  billNumber: 'B1',
  companyId: 'c',
  branchId: 'b',
  customerId: 'cu',
  customerName: 'A',
  meterNumber: 'M1',
  billingPeriod: '2026-12',
  previousReading: 0,
  currentReading: 10,
  consumption: 10,
  tariffPerUnit: 100,
  currencyCode: 'UGX',
  tariffVersion: 1,
  currentCharge: 1000,
  totalAmount: 1000,
  amountPaid: paid,
  dueDate: due,
);
void main() {
  test('water kpis', () {
    final k = WaterKpiEngine.compute(
      [bill(900, DateTime(2026, 1, 1)), bill(1000, DateTime(2030, 1, 1))],
      producedVolumeM3: 25,
      operatingCost: 1000,
      now: DateTime(2026, 6, 1),
    );
    expect(k.collectionEfficiency, closeTo(1900 / 2000, 1e-9));
    expect(k.nrw, closeTo(0.2, 1e-9));
    expect(k.omCostCoverage, closeTo(1.9, 1e-9));
    expect(k.overdueShare, 0.5);
    expect(k.latestPeriod, '2026-12');
    expect(k.arrearsBalance, 0);
    expect(WaterKpiEngine.compute([]).nrw, isNull);
  });
}
