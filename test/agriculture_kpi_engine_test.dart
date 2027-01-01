import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/analytics/agriculture_kpi_engine.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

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
    final f = AgricultureKpiEngine.compute(
      [],
      plots: [
        FarmPlotModel(id: 'p1', name: 'A', acres: 2, status: 'harvested'),
        FarmPlotModel(id: 'p2', name: 'B', acres: 3),
      ],
      records: [
        FarmRecordModel(id: 'r1', plotId: 'p1', type: 'input', amount: 400),
        FarmRecordModel(id: 'r2', plotId: 'p1', type: 'labour', amount: 100),
        FarmRecordModel(id: 'r3', plotId: 'p1', type: 'harvest', qtyKg: 1000),
        FarmRecordModel(
          id: 'r4',
          plotId: 'p1',
          type: 'sale',
          amount: 1500,
          qtyKg: 1000,
        ),
      ],
    );
    expect(f.yieldKgPerAcre, 500);
    expect(f.farmProfit, 1000);
    expect(f.profitPerAcre, 200);
    expect(f.costPerKg, 0.5);
    expect(f.salePricePerKg, 1.5);
    expect(f.growingAcres, 3);
  });
}
