import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/analytics/retail_kpi_engine.dart';

void main() {
  test('retail kpis', () {
    final k = RetailKpiEngine.compute([
      CatalogItemModel(
        id: '1',
        branchId: 'b',
        name: 'A',
        costPriceUGX: 100,
        sellingPriceUGX: 150,
        stockQty: 0,
        unitsSold: 10,
      ),
      CatalogItemModel(
        id: '2',
        branchId: 'b',
        name: 'B',
        costPriceUGX: 200,
        sellingPriceUGX: 200,
        stockQty: 10,
        unitsSold: 10,
      ),
    ]);
    expect(k.stockoutRate, 0.5);
    expect(k.sellThrough, closeTo(20 / 30, 1e-9));
    expect(k.netSales, 3500);
    expect(k.grossProfit, 500);
    expect(k.gmroi, closeTo(500 / 2000, 1e-9));
    expect(RetailKpiEngine.compute([]).stockoutRate, 0);
    expect(k.lowStockSkus, 1);
    expect(k.topSkuSalesShare, closeTo(2000 / 3500, 1e-9));
    final k2 = RetailKpiEngine.compute([
      CatalogItemModel(
        id: '3',
        branchId: 'b',
        name: 'C',
        costPriceUGX: 100,
        sellingPriceUGX: 80,
        stockQty: 5,
      ),
      CatalogItemModel(
        id: '4',
        branchId: 'b',
        name: 'D',
        sellingPriceUGX: 80,
        stockQty: 5,
        unitsSold: 2,
      ),
    ]);
    expect(k2.deadSkus, 1);
    expect(k2.deadStockValue, 500);
    expect(k2.belowCostSkus, 1);
    expect(k2.zeroCostSkus, 1);
  });
}
