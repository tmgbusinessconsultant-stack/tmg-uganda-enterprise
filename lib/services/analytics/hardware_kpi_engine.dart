import '../../models/catalog_item_model.dart';
import '../../models/pos_receipt_model.dart';
import 'retail_kpi_engine.dart';

class HardwareKpis {
  final RetailKpis base;
  final double deadStockShare, receivables, dsoDays, creditShare, overdueCredit;
  final int creditCustomers;
  const HardwareKpis({
    required this.base,
    required this.deadStockShare,
    required this.receivables,
    required this.dsoDays,
    required this.creditShare,
    this.overdueCredit = 0,
    this.creditCustomers = 0,
  });
}

class HardwareKpiEngine {
  static HardwareKpis compute(
    List<CatalogItemModel> items,
    List<PosReceiptModel> receipts, {
    required double periodSales,
    int periodDays = 30,
    DateTime? from,
    DateTime? to,
    DateTime? now,
    List<CustomerModel> customers = const [],
  }) {
    var dead = 0.0;
    for (final e in items.where((e) => e.trackStock)) {
      if (e.unitsSold == 0 && e.stockQty > 0) dead += e.inventoryValueUGX;
    }
    final period = receipts
        .where(
          (r) =>
              r.status == ReceiptStatus.completed &&
              (from == null || !r.createdAt.isBefore(from)) &&
              (to == null || !r.createdAt.isAfter(to)),
        )
        .toList();
    final credit = customers.fold<double>(
      0,
      (s, c) => s + c.creditBalanceUGX.clamp(0, double.infinity),
    );
    final periodCredit = period
        .where((r) => r.isCreditSale)
        .fold<double>(0, (s, r) => s + r.finalTotal);
    final total = period.fold<double>(0, (s, r) => s + r.finalTotal);
    final n = now ?? DateTime.now();
    final base = RetailKpiEngine.compute(items);
    return HardwareKpis(
      base: base,
      deadStockShare: base.inventoryValue <= 0 ? 0 : dead / base.inventoryValue,
      receivables: credit,
      dsoDays: periodSales <= 0 ? 0 : credit / (periodSales / periodDays),
      creditShare: total <= 0 ? 0 : periodCredit / total,
      overdueCredit: customers
          .where(
            (c) =>
                c.creditBalanceUGX > 0 &&
                c.lastVisitAt.isBefore(n.subtract(const Duration(days: 30))),
          )
          .fold(0, (s, c) => s + c.creditBalanceUGX),
      creditCustomers: customers.where((c) => c.creditBalanceUGX > 0).length,
    );
  }
}
