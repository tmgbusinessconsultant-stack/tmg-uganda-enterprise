import '../../models/catalog_item_model.dart';
import '../../models/v4_sectors_model.dart';
import 'pharmacy_kpi_engine.dart';

class AgricultureKpis {
  final PharmacyKpis base;
  final double totalAcres, growingAcres, harvestedKg, yieldKgPerAcre;
  final double farmCosts,
      farmSales,
      farmProfit,
      profitPerAcre,
      costPerKg,
      salePricePerKg;
  final int plots, growingPlots;
  const AgricultureKpis({
    required this.base,
    this.totalAcres = 0,
    this.growingAcres = 0,
    this.harvestedKg = 0,
    this.yieldKgPerAcre = 0,
    this.farmCosts = 0,
    this.farmSales = 0,
    this.farmProfit = 0,
    this.profitPerAcre = 0,
    this.costPerKg = 0,
    this.salePricePerKg = 0,
    this.plots = 0,
    this.growingPlots = 0,
  });
  double get grossMarginPct => base.base.grossMarginPct;
  double get spoilageExposure => base.expiryExposure;
  double get stockoutRate => base.base.stockoutRate;
  double get turnover => base.base.turnover;
}

class AgricultureKpiEngine {
  static AgricultureKpis compute(
    List<CatalogItemModel> items, {
    DateTime? now,
    List<FarmPlotModel> plots = const [],
    List<FarmRecordModel> records = const [],
  }) {
    double sum(
      bool Function(FarmRecordModel) f,
      double Function(FarmRecordModel) v,
    ) => records.where(f).fold(0, (a, r) => a + v(r));
    final costs = sum((r) => r.isCost, (r) => r.amount);
    final sales = sum((r) => r.type == 'sale', (r) => r.amount);
    final kg = sum((r) => r.type == 'harvest', (r) => r.qtyKg);
    final saleKg = sum((r) => r.type == 'sale', (r) => r.qtyKg);
    final acres = plots.fold<double>(0, (a, p) => a + p.acres);
    final harvestedAcres = plots
        .where((p) => p.status == 'harvested')
        .fold<double>(0, (a, p) => a + p.acres);
    return AgricultureKpis(
      base: PharmacyKpiEngine.compute(items, now: now),
      totalAcres: acres,
      growingAcres: plots
          .where((p) => p.status == 'growing')
          .fold(0, (a, p) => a + p.acres),
      harvestedKg: kg,
      yieldKgPerAcre: harvestedAcres <= 0 ? 0 : kg / harvestedAcres,
      farmCosts: costs,
      farmSales: sales,
      farmProfit: sales - costs,
      profitPerAcre: acres <= 0 ? 0 : (sales - costs) / acres,
      costPerKg: kg <= 0 ? 0 : costs / kg,
      salePricePerKg: saleKg <= 0 ? 0 : sales / saleKg,
      plots: plots.length,
      growingPlots: plots.where((p) => p.status == 'growing').length,
    );
  }
}
