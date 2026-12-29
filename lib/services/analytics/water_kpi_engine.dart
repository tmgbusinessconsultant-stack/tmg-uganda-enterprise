import '../../models/water_billing_models.dart';

class WaterKpis {
  final double collectionEfficiency, overdueShare, billedVolumeM3;
  final double billedAmount, collectedAmount, arrearsBalance;
  final double? nrw, omCostCoverage;
  final int billCount, overdueCount;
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
      arrears += b.balanceDue;
      if (b.balanceDue > 0 && b.dueDate.isBefore(n)) overdue++;
    }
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
    );
  }
}
