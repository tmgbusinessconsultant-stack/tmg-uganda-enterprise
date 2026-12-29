import '../../models/pos_receipt_model.dart';
import '../../models/v4_sectors_model.dart';

class LogisticsKpis {
  final double revenuePerTrip, costRatio, contributionMargin, tripsPerDay;
  final double freightRevenue,
      tripProfit,
      fuelShare,
      collectionRate,
      balanceDue,
      deliveredShare;
  final int trips, activeTrips, vehicles;
  const LogisticsKpis({
    required this.revenuePerTrip,
    required this.costRatio,
    required this.contributionMargin,
    required this.tripsPerDay,
    required this.trips,
    this.freightRevenue = 0,
    this.tripProfit = 0,
    this.fuelShare = 0,
    this.collectionRate = 0,
    this.balanceDue = 0,
    this.deliveredShare = 0,
    this.activeTrips = 0,
    this.vehicles = 0,
  });
}

class LogisticsKpiEngine {
  static LogisticsKpis compute(
    List<PosReceiptModel> receipts, {
    required double operatingCost,
    int periodDays = 30,
    List<TripModel> trips = const [],
    int vehicles = 0,
    DateTime? now,
  }) {
    if (trips.isNotEmpty) {
      final cutoff = (now ?? DateTime.now()).subtract(
        Duration(days: periodDays),
      );
      final t = trips
          .where(
            (e) => e.status != 'cancelled' && !e.createdAt.isBefore(cutoff),
          )
          .toList();
      final freight = t.fold<double>(0, (s, e) => s + e.freightCharge);
      final fuel = t.fold<double>(0, (s, e) => s + e.fuelCost);
      final costs = t.fold<double>(0, (s, e) => s + e.fuelCost + e.otherCost);
      final paid = t.fold<double>(0, (s, e) => s + e.amountPaid);
      return LogisticsKpis(
        revenuePerTrip: t.isEmpty ? 0 : freight / t.length,
        costRatio: freight <= 0 ? 0 : costs / freight,
        contributionMargin: freight <= 0 ? 0 : (freight - costs) / freight,
        tripsPerDay: periodDays <= 0 ? 0 : t.length / periodDays,
        trips: t.length,
        freightRevenue: freight,
        tripProfit: freight - costs,
        fuelShare: freight <= 0 ? 0 : fuel / freight,
        collectionRate: freight <= 0 ? 0 : paid / freight,
        balanceDue: t.fold(0, (s, e) => s + (e.balance > 0 ? e.balance : 0)),
        deliveredShare: t.isEmpty
            ? 0
            : t.where((e) => e.status == 'delivered').length / t.length,
        activeTrips: t.where((e) => e.isActive).length,
        vehicles: vehicles,
      );
    }
    final done = receipts
        .where((r) => r.status == ReceiptStatus.completed)
        .toList();
    final rev = done.fold<double>(0, (s, r) => s + r.finalTotal);
    return LogisticsKpis(
      revenuePerTrip: done.isEmpty ? 0 : rev / done.length,
      costRatio: rev <= 0 ? 0 : operatingCost / rev,
      contributionMargin: rev <= 0 ? 0 : (rev - operatingCost) / rev,
      tripsPerDay: periodDays <= 0 ? 0 : done.length / periodDays,
      trips: done.length,
      freightRevenue: rev,
      vehicles: vehicles,
    );
  }
}
