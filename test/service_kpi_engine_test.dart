import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/service_kpi_engine.dart';

PosReceiptModel r(String id, String c, String s, double v) => PosReceiptModel(
  id: id,
  receiptNumber: id,
  branchId: 'b',
  branchName: 'B',
  cashierName: s,
  customerName: c,
  items: const [],
  finalTotal: v,
  createdAt: DateTime(2026),
);
void main() {
  test('service kpis', () {
    final k = ServiceKpiEngine.compute([
      r('1', 'A', 'X', 100),
      r('2', 'A', 'X', 100),
      r('3', 'B', 'Y', 200),
    ]);
    expect(k.avgTicket, closeTo(400 / 3, 1e-9));
    expect(k.repeatRate, 0.5);
    expect(k.revenuePerStaff, 200);
    expect(k.jobsPerDay, 0.1);
    expect(k.topClientShare, 0.5);
    final k2 = ServiceKpiEngine.compute([
      r('1', 'A', 'X', 100),
    ], from: DateTime(2026, 2));
    expect(k2.jobs, 0);
    expect(k2.clients, 1);
  });
}
