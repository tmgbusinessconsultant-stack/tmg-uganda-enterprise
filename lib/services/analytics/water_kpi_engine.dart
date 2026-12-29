import '../../models/water_billing_models.dart';

class WaterKpis {
  final double collectionEfficiency, overdueShare, billedVolumeM3;
  final double billedAmount, collectedAmount, arrearsBalance;
  final double? nrw, omCostCoverage;
  final int billCount, overdueCount;
  final int customersInArrears, zeroConsumption;
  final double arrears90, latestPeriodCollection;
  final String latestPeriod;
  const WaterKpis({
    required this.collectionEfficiency,
    required this.overdueShare,
    required this.billedVolumeM3,
    required this.billedAmount,
    required this.collectedAmount,
    required this.arrearsBalance,
    required this.nrw,
    required this.omCostCoverage,
    required this.billCount,
    required this.overdueCount,
    this.customersInArrears = 0,
    this.zeroConsumption = 0,
    this.arrears90 = 0,
    this.latestPeriodCollection = 0,
    this.latestPeriod = '',
  });
}

class WaterKpiEngine {
  static WaterKpis compute(
    List<WaterBillModel> bills, {
    double? producedVolumeM3,
    double? operatingCost,
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    var vol = 0.0, billed = 0.0, paid = 0.0, arrears = 0.0;
    var overdue = 0;
    for (final b in bills) {
      vol += b.consumption;
      billed += b.currentCharge;
      paid += b.amountPaid;
      if (b.balanceDue > 0 && b.dueDate.isBefore(n)) overdue++;
    }
    final latest = <String, WaterBillModel>{};
    for (final b in bills) {
      final cur = latest[b.customerId];
      if (cur == null || !b.createdAt.isBefore(cur.createdAt)) {
        latest[b.customerId] = b;
      }
    }
    arrears = latest.values.fold(
      0,
      (s, b) => s + b.balanceDue.clamp(0, double.infinity),
    );
    final periods = bills.map((b) => b.billingPeriod).toSet().toList()..sort();
    final lp = periods.isEmpty ? '' : periods.last;
    final lpBills = bills.where((b) => b.billingPeriod == lp);
    double r(double a, double b) => b <= 0 ? 0 : a / b;
    return WaterKpis(
      collectionEfficiency: r(paid, billed),
      overdueShare: r(overdue.toDouble(), bills.length.toDouble()),
      billedVolumeM3: vol,
      billedAmount: billed,
      collectedAmount: paid,
      arrearsBalance: arrears,
      nrw: (producedVolumeM3 == null || producedVolumeM3 <= 0)
          ? null
          : (producedVolumeM3 - vol) / producedVolumeM3,
      omCostCoverage: (operatingCost == null || operatingCost <= 0)
          ? null
          : paid / operatingCost,
      billCount: bills.length,
      overdueCount: overdue,
      customersInArrears: latest.values.where((b) => b.balanceDue > 0).length,
      zeroConsumption: bills.where((b) => b.consumption <= 0).length,
      arrears90: latest.values
          .where(
            (b) =>
                b.balanceDue > 0 &&
                b.dueDate.isBefore(n.subtract(const Duration(days: 90))),
          )
          .fold(0, (s, b) => s + b.balanceDue),
      latestPeriodCollection: r(
        lpBills.fold(0, (s, b) => s + b.amountPaid),
        lpBills.fold(0, (s, b) => s + b.currentCharge),
      ),
      latestPeriod: lp,
    );
  }
}
