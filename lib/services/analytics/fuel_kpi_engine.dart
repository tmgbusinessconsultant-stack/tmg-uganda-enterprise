import '../../models/catalog_item_model.dart';
import '../../models/v4_sectors_model.dart';

class FuelKpis {
  final double marginPerLitre,
      litresSold,
      daysCover,
      nonFuelShare,
      grossMarginPct,
      shortfallPct,
      varianceUGX;
  const FuelKpis({
    required this.marginPerLitre,
    required this.litresSold,
    required this.daysCover,
    required this.nonFuelShare,
    required this.grossMarginPct,
    this.shortfallPct = 0,
    this.varianceUGX = 0,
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

  static FuelKpis compute(
    List<CatalogItemModel> items, {
    int periodDays = 30,
    List<FuelShiftModel> shifts = const [],
    List<FuelPumpModel> pumps = const [],
    DateTime? from,
    DateTime? to,
  }) {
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
    final periodShifts = shifts
        .where(
          (e) =>
              (from == null || !e.createdAt.isBefore(from)) &&
              (to == null || !e.createdAt.isAfter(to)),
        )
        .toList();
    final shiftLitres = periodShifts.fold<double>(
      0,
      (s, e) => s + e.litresSold,
    );
    final expected = periodShifts.fold<double>(
      0,
      (s, e) => s + e.expectedSales,
    );
    final variance = periodShifts.fold<double>(0, (s, e) => s + e.variance);
    final tankStock = pumps.fold<double>(0, (s, e) => s + e.tankLevelLitres);
    final effLitres = shiftLitres > 0 ? shiftLitres : litres;
    final effStock = pumps.isNotEmpty ? tankStock : stock;
    final daily = periodDays <= 0 ? 0 : effLitres / periodDays;
    return FuelKpis(
      marginPerLitre: litres <= 0 ? 0 : (fuelRev - fuelCost) / litres,
      litresSold: effLitres,
      daysCover: daily <= 0 ? 0 : effStock / daily,
      shortfallPct: expected <= 0 || variance >= 0 ? 0 : -variance / expected,
      varianceUGX: variance,
      nonFuelShare: totalRev <= 0 ? 0 : (totalRev - fuelRev) / totalRev,
      grossMarginPct: fuelRev <= 0 ? 0 : (fuelRev - fuelCost) / fuelRev,
    );
  }
}
