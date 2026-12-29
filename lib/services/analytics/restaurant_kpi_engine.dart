class RestaurantKpis {
  final double foodCostPct, labourPct, primeCostPct, averageCheck;
  const RestaurantKpis({
    required this.foodCostPct,
    required this.labourPct,
    required this.primeCostPct,
    required this.averageCheck,
  });
}

class RestaurantKpiEngine {
  static RestaurantKpis compute({
    required double netSales,
    required double foodCost,
    required double labourCost,
    int orders = 0,
  }) {
    double r(double a) => netSales <= 0 ? 0 : a / netSales;
    return RestaurantKpis(
      foodCostPct: r(foodCost),
      labourPct: r(labourCost),
      primeCostPct: r(foodCost + labourCost),
      averageCheck: orders <= 0 ? 0 : netSales / orders,
    );
  }
}
