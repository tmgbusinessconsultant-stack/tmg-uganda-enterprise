import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/analytics/hardware_kpi_engine.dart';

void main() {
  test('hardware kpis', () {
    final k = HardwareKpiEngine.compute(
      [
        CatalogItemModel(
          id: '1',
          branchId: 'b',
          name: 'Cement',
          costPriceUGX: 100,
          sellingPriceUGX: 130,
          stockQty: 10,
          unitsSold: 0,
        ),
        CatalogItemModel(
          id: '2',
          branchId: 'b',
          name: 'Nails',
          costPriceUGX: 100,
          sellingPriceUGX: 130,
          stockQty: 10,
          unitsSold: 10,
        ),
      ],
      [],
      periodSales: 3000,
    );
    expect(k.deadStockShare, 0.5);
    expect(k.dsoDays, 0);
    expect(k.base.gmroi, closeTo(300 / 2000, 1e-9));
  });
}
