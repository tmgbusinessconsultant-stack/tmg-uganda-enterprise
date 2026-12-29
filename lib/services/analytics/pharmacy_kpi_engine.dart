import '../../models/catalog_item_model.dart';
import '../../models/v4_sectors_model.dart';
import 'retail_kpi_engine.dart';

class PharmacyKpis {
  final RetailKpis base;
  final double expiryExposure, expiredShare, deadStockShare;
  final double expiryValue, deadStockValue;
  final double? fillRate;
  const PharmacyKpis({
    required this.base,
    required this.expiryExposure,
    required this.expiredShare,
    required this.deadStockShare,
    required this.expiryValue,
    required this.deadStockValue,
    this.fillRate,
  });
}

class PharmacyKpiEngine {
  static PharmacyKpis compute(
    List<CatalogItemModel> items, {
    DateTime? now,
    List<PharmacyPrescriptionModel> prescriptions = const [],
  }) {
    final n = now ?? DateTime.now();
    var exp = 0.0, expired = 0.0, dead = 0.0;
    for (final e in items.where((e) => e.trackStock)) {
      final v = e.inventoryValueUGX;
      if (e.unitsSold == 0 && e.stockQty > 0) dead += v;
      final d = e.expiryDate?.difference(n).inDays;
      if (d != null && d < 0) {
        expired += v;
        exp += v;
      } else if (d != null && d <= 90) {
        exp += v;
      }
    }
    final base = RetailKpiEngine.compute(items);
    double r(double a) =>
        base.inventoryValue <= 0 ? 0 : a / base.inventoryValue;
    return PharmacyKpis(
      base: base,
      expiryExposure: r(exp),
      expiredShare: r(expired),
      deadStockShare: r(dead),
      expiryValue: exp,
      deadStockValue: dead,
      fillRate: () {
        final done = prescriptions
            .where(
              (r) => [
                'dispensed',
                'partial',
                'unfilled',
              ].contains(r.rxStatus.name),
            )
            .length;
        if (done == 0) return null;
        final filled = prescriptions
            .where((r) => r.rxStatus == RxStatus.dispensed)
            .length;
        final partial = prescriptions
            .where((r) => r.rxStatus == RxStatus.partial)
            .length;
        return (filled + 0.5 * partial) / done;
      }(),
    );
  }
}
