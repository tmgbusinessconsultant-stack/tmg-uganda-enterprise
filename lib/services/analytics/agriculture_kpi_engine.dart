import '../../models/catalog_item_model.dart';
import 'pharmacy_kpi_engine.dart';

class AgricultureKpis {
  final PharmacyKpis base;
  const AgricultureKpis({required this.base});
  double get grossMarginPct => base.base.grossMarginPct;
  double get spoilageExposure => base.expiryExposure;
  double get stockoutRate => base.base.stockoutRate;
  double get turnover => base.base.turnover;
}

class AgricultureKpiEngine {
  static AgricultureKpis compute(
    List<CatalogItemModel> items, {
    DateTime? now,
  }) => AgricultureKpis(base: PharmacyKpiEngine.compute(items, now: now));
}
