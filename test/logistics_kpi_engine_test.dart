import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/logistics_kpi_engine.dart';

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
  });
}
