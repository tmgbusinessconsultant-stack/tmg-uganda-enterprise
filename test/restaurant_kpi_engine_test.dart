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
  });
}
