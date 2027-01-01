import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/logistics_kpi_engine.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

PosReceiptModel r(String id, double v) => PosReceiptModel(
  id: id,
  receiptNumber: id,
  branchId: 'b',
  branchName: 'B',
  cashierName: 'D',
  items: const [],
  finalTotal: v,
  createdAt: DateTime(2026),
);
void main() {
  test('logistics kpis', () {
    final k = LogisticsKpiEngine.compute([
      r('1', 100),
      r('2', 300),
    ], operatingCost: 100);
    expect(k.revenuePerTrip, 200);
    expect(k.costRatio, 0.25);
    expect(k.contributionMargin, 0.75);
    expect(k.tripsPerDay, closeTo(2 / 30, 1e-9));
    final now = DateTime(2026, 3, 1);
    TripModel t(
      String id,
      double f,
      double fuel,
      double paid,
      String st,
      int daysAgo,
    ) => TripModel(
      id: id,
      fromPlace: 'A',
      toPlace: 'B',
      freightCharge: f,
      fuelCost: fuel,
      otherCost: 50,
      amountPaid: paid,
      status: st,
      createdAt: now.subtract(Duration(days: daysAgo)),
    );
    final k2 = LogisticsKpiEngine.compute(
      [],
      operatingCost: 9999,
      now: now,
      trips: [
        t('1', 1000, 300, 1000, 'delivered', 5),
        t('2', 1000, 300, 400, 'booked', 2),
        t('3', 5000, 0, 0, 'delivered', 90),
      ],
    );
    expect(k2.trips, 2);
    expect(k2.contributionMargin, closeTo(0.65, 1e-9));
    expect(k2.fuelShare, closeTo(0.3, 1e-9));
    expect(k2.collectionRate, closeTo(0.7, 1e-9));
    expect(k2.balanceDue, 600);
    expect(k2.activeTrips, 1);
  });
}
