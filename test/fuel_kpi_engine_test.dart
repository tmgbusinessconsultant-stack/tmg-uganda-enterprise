import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/analytics/fuel_kpi_engine.dart';

void main() {
  test('fuel kpis', () {
    final k = FuelKpiEngine.compute([
      CatalogItemModel(
        id: '1',
        branchId: 'b',
        name: 'Petrol PMS',
        category: 'Petrol (PMS)',
        costPriceUGX: 4000,
        sellingPriceUGX: 4500,
        stockQty: 300,
        unitsSold: 300,
      ),
      CatalogItemModel(
        id: '2',
        branchId: 'b',
        name: 'Oil',
        category: 'Engine Lubricants',
        costPriceUGX: 10000,
        sellingPriceUGX: 15000,
        stockQty: 5,
        unitsSold: 10,
      ),
    ]);
    expect(k.marginPerLitre, 500);
    expect(k.daysCover, 30);
    expect(k.nonFuelShare, closeTo(150000 / 1500000, 1e-9));
  });
}
