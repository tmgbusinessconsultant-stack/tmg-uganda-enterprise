import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/analytics/restaurant_kpi_engine.dart';

void main() {
  test('restaurant kpis', () {
    final k = RestaurantKpiEngine.compute(
      netSales: 1000,
      foodCost: 310,
      labourCost: 280,
      orders: 20,
    );
    expect(k.foodCostPct, 0.31);
    expect(k.primeCostPct, closeTo(0.59, 1e-9));
    expect(k.averageCheck, 50);
    expect(
      RestaurantKpiEngine.compute(
        netSales: 0,
        foodCost: 1,
        labourCost: 1,
      ).primeCostPct,
      0,
    );
    final w = RestaurantKpiEngine.compute(
      netSales: 1000,
      foodCost: 300,
      labourCost: 280,
      wasteCost: 20,
    );
    expect(w.foodCostPct, closeTo(0.32, 1e-9));
    expect(w.wastePct, closeTo(0.02, 1e-9));
    expect(w.primeCostPct, closeTo(0.60, 1e-9));
    expect(k.salesPerLabourUGX, closeTo(1000 / 280, 1e-9));
    expect(k.contributionPerOrder, closeTo(410 / 20, 1e-9));
    expect(k.orders, 20);
  });
}
