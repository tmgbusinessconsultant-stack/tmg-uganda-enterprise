import '../../models/pos_receipt_model.dart';

class LogisticsKpis {
  final double revenuePerTrip, costRatio, contributionMargin, tripsPerDay;
  final int trips;
  const LogisticsKpis({
    required this.revenuePerTrip,
    required this.costRatio,
    required this.contributionMargin,
    required this.tripsPerDay,
    required this.trips,
  });
}

class LogisticsKpiEngine {
  static LogisticsKpis compute(
    List<PosReceiptModel> receipts, {
    required double operatingCost,
    int periodDays = 30,
  }) {
    final rev = receipts.fold<double>(0, (s, r) => s + r.finalTotal);
    return LogisticsKpis(
      revenuePerTrip: receipts.isEmpty ? 0 : rev / receipts.length,
      costRatio: rev <= 0 ? 0 : operatingCost / rev,
      contributionMargin: rev <= 0 ? 0 : (rev - operatingCost) / rev,
      tripsPerDay: periodDays <= 0 ? 0 : receipts.length / periodDays,
      trips: receipts.length,
    );
  }
}
