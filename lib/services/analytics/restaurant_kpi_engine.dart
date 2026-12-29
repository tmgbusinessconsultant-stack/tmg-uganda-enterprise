class RestaurantKpis {
  final double foodCostPct, labourPct, primeCostPct, averageCheck, wastePct;
  final double salesPerLabourUGX, contributionPerOrder;
  final int orders;
  const RestaurantKpis({
    required this.foodCostPct,
    required this.labourPct,
    required this.primeCostPct,
    required this.averageCheck,
    this.wastePct = 0,
    this.salesPerLabourUGX = 0,
    this.contributionPerOrder = 0,
    this.orders = 0,
  });
}

class RestaurantKpiEngine {
  static RestaurantKpis compute({
    required double netSales,
    required double foodCost,
    required double labourCost,
    int orders = 0,
    double wasteCost = 0,
  }) {
    double r(double a) => netSales <= 0 ? 0 : a / netSales;
    return RestaurantKpis(
      foodCostPct: r(foodCost + wasteCost),
      labourPct: r(labourCost),
      primeCostPct: r(foodCost + wasteCost + labourCost),
      wastePct: r(wasteCost),
      averageCheck: orders <= 0 ? 0 : netSales / orders,
      salesPerLabourUGX: labourCost <= 0 ? 0 : netSales / labourCost,
      contributionPerOrder: orders <= 0
          ? 0
          : (netSales - foodCost - wasteCost - labourCost) / orders,
      orders: orders,
    );
  }
}
