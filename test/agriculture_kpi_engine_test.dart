import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/analytics/agriculture_kpi_engine.dart';

void main() {
  test('agri kpis', () {
    final k = AgricultureKpiEngine.compute([
      CatalogItemModel(
        id: '1',
        branchId: 'b',
        name: 'Maize',
        costPriceUGX: 100,
        sellingPriceUGX: 150,
        stockQty: 10,
        unitsSold: 10,
        expiryDate: DateTime(2026, 2, 1),
      ),
    ], now: DateTime(2026, 1, 1));
    expect(k.grossMarginPct, closeTo(1 / 3, 1e-9));
    expect(k.spoilageExposure, 1);
  });
}
