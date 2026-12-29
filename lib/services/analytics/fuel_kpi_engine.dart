import '../../models/catalog_item_model.dart';

class FuelKpis {
  final double marginPerLitre,
      litresSold,
      daysCover,
      nonFuelShare,
      grossMarginPct;
  const FuelKpis({
    required this.marginPerLitre,
    required this.litresSold,
    required this.daysCover,
    required this.nonFuelShare,
    required this.grossMarginPct,
  });
}

class FuelKpiEngine {
  static bool _isFuel(CatalogItemModel e) {
    final s = '${e.name} ${e.category}'.toLowerCase();
    return s.contains('petrol') ||
        s.contains('diesel') ||
        s.contains('kerosene') ||
        s.contains('pms') ||
        s.contains('ago') ||
        s.contains('bik') ||
        s.contains('fuel');
  }

  static FuelKpis compute(List<CatalogItemModel> items, {int periodDays = 30}) {
    final fuel = items.where(_isFuel).toList();
    final litres = fuel.fold<double>(0, (s, e) => s + e.unitsSold);
    final fuelRev = fuel.fold<double>(
      0,
      (s, e) => s + e.unitsSold * e.sellingPriceUGX,
    );
    final fuelCost = fuel.fold<double>(
      0,
      (s, e) => s + e.unitsSold * e.costPriceUGX,
    );
    final stock = fuel.fold<double>(0, (s, e) => s + e.stockQty);
    final totalRev = items.fold<double>(
      0,
      (s, e) => s + e.unitsSold * e.sellingPriceUGX,
    );
    final daily = periodDays <= 0 ? 0 : litres / periodDays;
    return FuelKpis(
      marginPerLitre: litres <= 0 ? 0 : (fuelRev - fuelCost) / litres,
      litresSold: litres,
      daysCover: daily <= 0 ? 0 : stock / daily,
      nonFuelShare: totalRev <= 0 ? 0 : (totalRev - fuelRev) / totalRev,
      grossMarginPct: fuelRev <= 0 ? 0 : (fuelRev - fuelCost) / fuelRev,
    );
  }
}
