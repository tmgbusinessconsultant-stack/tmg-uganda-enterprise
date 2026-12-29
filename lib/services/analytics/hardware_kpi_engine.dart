import '../../models/catalog_item_model.dart';
import '../../models/pos_receipt_model.dart';
import 'retail_kpi_engine.dart';

class HardwareKpis {
  final RetailKpis base;
  final double deadStockShare, receivables, dsoDays, creditShare;
  const HardwareKpis({
    required this.base,
    required this.deadStockShare,
    required this.receivables,
    required this.dsoDays,
    required this.creditShare,
  });
}

class HardwareKpiEngine {
  static HardwareKpis compute(
    List<CatalogItemModel> items,
    List<PosReceiptModel> receipts, {
    required double periodSales,
    int periodDays = 30,
  }) {
    var dead = 0.0;
    for (final e in items.where((e) => e.trackStock)) {
      if (e.unitsSold == 0 && e.stockQty > 0) dead += e.inventoryValueUGX;
    }
    final credit = receipts
        .where((r) => r.isCreditSale)
        .fold<double>(0, (s, r) => s + r.finalTotal);
    final total = receipts.fold<double>(0, (s, r) => s + r.finalTotal);
    final base = RetailKpiEngine.compute(items);
    return HardwareKpis(
      base: base,
      deadStockShare: base.inventoryValue <= 0 ? 0 : dead / base.inventoryValue,
      receivables: credit,
      dsoDays: periodSales <= 0 ? 0 : credit / (periodSales / periodDays),
      creditShare: total <= 0 ? 0 : credit / total,
    );
  }
}
