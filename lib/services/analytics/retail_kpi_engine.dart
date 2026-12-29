import '../../models/catalog_item_model.dart';

/// Retail KPIs, docs/industries/retail.md. Received approximated as
/// unitsSold + stockQty until goods-received history exists.
class RetailKpis {
  final double stockoutRate, sellThrough, grossMarginPct, gmroi, turnover;
  final int trackedSkus, outOfStockSkus, unitsSold;
  final int lowStockSkus, deadSkus, belowCostSkus, zeroCostSkus;
  final double deadStockValue, topSkuSalesShare;
  final double inventoryValue, grossProfit, cogs, netSales;
  const RetailKpis({
    required this.stockoutRate,
    required this.sellThrough,
    required this.grossMarginPct,
    required this.gmroi,
    required this.turnover,
    required this.trackedSkus,
    required this.outOfStockSkus,
    required this.unitsSold,
    required this.inventoryValue,
    required this.grossProfit,
    required this.cogs,
    required this.netSales,
    this.lowStockSkus = 0,
    this.deadSkus = 0,
    this.belowCostSkus = 0,
    this.zeroCostSkus = 0,
    this.deadStockValue = 0,
    this.topSkuSalesShare = 0,
  });
}

class RetailKpiEngine {
  static RetailKpis compute(List<CatalogItemModel> items) {
    final t = items.where((e) => e.trackStock).toList();
    final oos = t.where((e) => e.isOutOfStock).length;
    var sold = 0, received = 0;
    var inv = 0.0, profit = 0.0, cogs = 0.0, sales = 0.0;
    for (final e in t) {
      sold += e.unitsSold;
      received += e.unitsSold + e.stockQty.clamp(0, 1 << 31);
      inv += e.inventoryValueUGX;
      profit += e.unitsSold * e.unitProfitUGX;
      cogs += e.unitsSold * e.costPriceUGX;
      sales += e.unitsSold * e.sellingPriceUGX;
    }
    double r(double a, double b) => b <= 0 ? 0 : a / b;
    final topSales = t.fold<double>(0, (m, e) {
      final v = e.unitsSold * e.sellingPriceUGX;
      return v > m ? v : m;
    });
    return RetailKpis(
      stockoutRate: r(oos.toDouble(), t.length.toDouble()),
      sellThrough: r(sold.toDouble(), received.toDouble()),
      grossMarginPct: r(profit, sales),
      gmroi: r(profit, inv),
      turnover: r(cogs, inv),
      trackedSkus: t.length,
      outOfStockSkus: oos,
      unitsSold: sold,
      inventoryValue: inv,
      grossProfit: profit,
      cogs: cogs,
      netSales: sales,
      lowStockSkus: t.where((e) => e.stockQty > 0 && e.isLowStock).length,
      deadSkus: t.where((e) => e.unitsSold == 0 && e.stockQty > 0).length,
      belowCostSkus: t.where((e) => e.sellingPriceUGX < e.costPriceUGX).length,
      zeroCostSkus: t
          .where((e) => e.costPriceUGX <= 0 && e.unitsSold > 0)
          .length,
      deadStockValue: t
          .where((e) => e.unitsSold == 0 && e.stockQty > 0)
          .fold(0, (a, e) => a + e.inventoryValueUGX),
      topSkuSalesShare: r(topSales, sales),
    );
  }
}
