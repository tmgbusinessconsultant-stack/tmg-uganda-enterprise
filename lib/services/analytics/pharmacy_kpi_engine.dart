import '../../models/catalog_item_model.dart';
import '../../models/v4_sectors_model.dart';
import 'retail_kpi_engine.dart';

class PharmacyKpis {
  final RetailKpis base;
  final double expiryExposure, expiredShare, deadStockShare;
  final double expiryValue,
      deadStockValue,
      expiredValue,
      expiry30Value,
      noExpiryShare;
  final double? fillRate;
  const PharmacyKpis({
    required this.base,
    required this.expiryExposure,
    required this.expiredShare,
    required this.deadStockShare,
    required this.expiryValue,
    required this.deadStockValue,
    this.expiredValue = 0,
    this.expiry30Value = 0,
    this.noExpiryShare = 0,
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
    var exp = 0.0, expired = 0.0, dead = 0.0, exp30 = 0.0, noExp = 0.0;
    for (final e in items.where((e) => e.trackStock)) {
      final v = e.inventoryValueUGX;
      if (e.unitsSold == 0 && e.stockQty > 0) dead += v;
      if (e.expiryDate == null && e.stockQty > 0) noExp += v;
      final d = e.expiryDate?.difference(n).inDays;
      if (d != null && d >= 0 && d <= 30) exp30 += v;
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
      expiredValue: expired,
      expiry30Value: exp30,
      noExpiryShare: r(noExp),
      fillRate: () {
        final doneRx = prescriptions
            .where(
              (r) => [
                'dispensed',
                'partial',
                'unfilled',
              ].contains(r.rxStatus.name),
            )
            .toList();
        if (doneRx.isEmpty) return null;
        final withLines = doneRx.where((r) => r.lines.isNotEmpty).toList();
        if (withLines.length == doneRx.length) {
          final req = withLines
              .expand((r) => r.lines)
              .fold<int>(0, (a, l) => a + l.qtyPrescribed);
          if (req > 0) {
            final got = withLines
                .expand((r) => r.lines)
                .fold<int>(
                  0,
                  (a, l) =>
                      a +
                      (l.qtyDispensed > l.qtyPrescribed
                          ? l.qtyPrescribed
                          : l.qtyDispensed),
                );
            return got / req;
          }
        }
        final filled = doneRx
            .where((r) => r.rxStatus == RxStatus.dispensed)
            .length;
        final partial = doneRx
            .where((r) => r.rxStatus == RxStatus.partial)
            .length;
        return (filled + 0.5 * partial) / doneRx.length;
      }(),
    );
  }
}
