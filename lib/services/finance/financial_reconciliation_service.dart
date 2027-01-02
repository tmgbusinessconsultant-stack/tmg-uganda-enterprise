import '../../models/catalog_item_model.dart';
import '../../models/daily_record_model.dart';
import '../../models/expense_model.dart';
import '../../models/inventory_v2_model.dart';
import '../../models/pos_receipt_model.dart';

class ReconciledFinancialSummary {
  final String businessId;
  final String branchId;
  final double grossSales;
  final double refundsTotal;
  final double netSales;
  final double cogs;
  final double grossProfit;
  final double shiftExpenses;
  final double categorizedExpenses;
  final double totalOperatingExpenses;
  final double operatingProfit;
  final double posReceiptsNetSales;
  final double salesReconciliationDelta;
  final int deduplicatedExpenseCount;
  final int duplicateExpenseEntriesSkipped;

  const ReconciledFinancialSummary({
    required this.businessId,
    required this.branchId,
    required this.grossSales,
    required this.refundsTotal,
    required this.netSales,
    required this.cogs,
    required this.grossProfit,
    required this.shiftExpenses,
    required this.categorizedExpenses,
    required this.totalOperatingExpenses,
    required this.operatingProfit,
    required this.posReceiptsNetSales,
    required this.salesReconciliationDelta,
    required this.deduplicatedExpenseCount,
    required this.duplicateExpenseEntriesSkipped,
  });

  bool get hasCogsData => cogs > 0;
  bool get isSalesReconciled => salesReconciliationDelta.abs() < 0.01;
}

class FinancialReconciliationService {
  static ReconciledFinancialSummary reconcile({
    required String businessId,
    String branchId = 'ALL',
    required List<DailyRecordModel> records,
    required List<ExpenseModel> expenses,
    required List<PosReceiptModel> receipts,
    required List<CatalogItemModel> items,
    List<SaleReturnModel> saleReturns = const [],
    DateTime? from,
    DateTime? to,
  }) {
    bool inPeriod(DateTime d) =>
        (from == null || !d.isBefore(from)) && (to == null || d.isBefore(to));
    final scopedRecords = <DailyRecordModel>[];
    final seenRecordIds = <String>{};
    for (final r in records) {
      if (r.businessId != businessId) continue;
      if (branchId != 'ALL' && r.branchId != branchId) continue;
      if (!inPeriod(r.date)) continue;
      if (r.id.isNotEmpty && !seenRecordIds.add(r.id)) continue;
      scopedRecords.add(r);
    }

    double grossSales = 0.0;
    double refundsTotal = 0.0;
    double shiftExpenses = 0.0;
    for (final r in scopedRecords) {
      if (!r.isClosedDay) {
        if (r.totalSalesUGX >= 0) {
          grossSales += r.totalSalesUGX;
        } else {
          refundsTotal += r.totalSalesUGX.abs();
        }
      }
      if (r.totalExpensesUGX > 0) {
        shiftExpenses += r.totalExpensesUGX;
      }
    }
    final netSales = grossSales - refundsTotal;

    // Deduplicate categorized expenses by ID and exclude any expense whose receiptRef
    // already links to an included DailyRecordModel ID (FIN-001 deduplication).
    final seenExpenseIds = <String>{};
    double categorizedExpenses = 0.0;
    int deduplicatedExpenseCount = 0;
    int duplicateExpenseEntriesSkipped = 0;

    for (final e in expenses) {
      if (e.businessId != businessId) continue;
      if (branchId != 'ALL' && e.branchId != branchId) continue;
      if (!inPeriod(e.date)) continue;
      if (e.id.isNotEmpty && !seenExpenseIds.add(e.id)) {
        duplicateExpenseEntriesSkipped++;
        continue;
      }
      // FIN-004: settling supplier AP is not opex; inventory cost is in COGS.
      if (e.category.trim().toLowerCase() == 'supplier payment') continue;
      final ref = e.receiptRef.trim();
      if (ref.isNotEmpty && seenRecordIds.contains(ref)) {
        duplicateExpenseEntriesSkipped++;
        continue;
      }
      if (e.amountUGX > 0) {
        categorizedExpenses += e.amountUGX;
        deduplicatedExpenseCount++;
      }
    }

    final totalOperatingExpenses = shiftExpenses + categorizedExpenses;

    // Authoritative COGS & POS receipt reconciliation (FIN-002 & FIN-003)
    final scopedItems = items
        .where(
          (i) =>
              i.businessId == businessId &&
              (branchId == 'ALL' ||
                  i.branchId == branchId ||
                  i.branchId == 'ALL'),
        )
        .toList();
    final itemById = {for (final i in scopedItems) i.id: i};

    final seenReceiptIds = <String>{};
    double cogs = 0.0;
    double posReceiptsNetSales = 0.0;
    bool hasValidReceipts = false;

    for (final rec in receipts) {
      if (rec.businessId != businessId) continue;
      if (branchId != 'ALL' && rec.branchId != branchId) continue;
      if (!inPeriod(rec.createdAt)) continue;
      if (rec.id.isNotEmpty && !seenReceiptIds.add(rec.id)) continue;
      if (rec.status == ReceiptStatus.voided ||
          rec.status == ReceiptStatus.cancelled) {
        continue;
      }
      hasValidReceipts = true;
      if (rec.status == ReceiptStatus.refunded) {
        // Fully refunded receipt nets to 0.0 (matching +sale and -refund daily records)
        continue;
      }
      final partialRefund = saleReturns
          .where((sr) => sr.businessId == businessId && sr.receiptId == rec.id)
          .fold<double>(0.0, (s, sr) => s + sr.refundAmountUGX)
          .clamp(0.0, rec.finalTotalUGX);
      final netReceiptTotal = (rec.finalTotalUGX - partialRefund).clamp(
        0.0,
        double.infinity,
      );
      final netRatio = rec.finalTotalUGX > 0
          ? (netReceiptTotal / rec.finalTotalUGX)
          : 1.0;
      posReceiptsNetSales += netReceiptTotal;
      for (final line in rec.items) {
        final catItem = itemById[line.itemId];
        if (catItem != null && catItem.costPriceUGX > 0) {
          cogs += netRatio * (catItem.costPriceUGX * line.quantity);
        }
      }
    }

    if (!hasValidReceipts &&
        scopedItems.isNotEmpty &&
        from == null &&
        to == null) {
      cogs = scopedItems.fold<double>(
        0.0,
        (s, i) => s + (i.costPriceUGX * i.unitsSold),
      );
    }
    if (cogs < 0) cogs = 0.0;

    final grossProfit = netSales - cogs;
    final operatingProfit = grossProfit - totalOperatingExpenses;
    final salesReconciliationDelta = netSales - posReceiptsNetSales;

    return ReconciledFinancialSummary(
      businessId: businessId,
      branchId: branchId,
      grossSales: grossSales,
      refundsTotal: refundsTotal,
      netSales: netSales,
      cogs: cogs,
      grossProfit: grossProfit,
      shiftExpenses: shiftExpenses,
      categorizedExpenses: categorizedExpenses,
      totalOperatingExpenses: totalOperatingExpenses,
      operatingProfit: operatingProfit,
      posReceiptsNetSales: posReceiptsNetSales,
      salesReconciliationDelta: salesReconciliationDelta,
      deduplicatedExpenseCount: deduplicatedExpenseCount,
      duplicateExpenseEntriesSkipped: duplicateExpenseEntriesSkipped,
    );
  }
}
