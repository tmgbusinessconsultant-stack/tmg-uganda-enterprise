import '../../models/rental_model.dart';

class RentalKpis {
  final double occupancy,
      collectionRate,
      economicOccupancy,
      arrearsRate,
      arrears,
      potentialRent,
      rentRoll,
      vacancyLoss,
      arrearsMonths,
      collectedThisMonth;
  final int units, occupied, unitsInArrears;
  final int vacantUnits, unitsPaidThisMonth;
  final double topArrearsShare, prepaid, monthCollectionOfRoll;
  const RentalKpis({
    required this.occupancy,
    required this.collectionRate,
    required this.economicOccupancy,
    required this.arrearsRate,
    required this.arrears,
    required this.potentialRent,
    required this.units,
    required this.occupied,
    this.rentRoll = 0,
    this.vacancyLoss = 0,
    this.arrearsMonths = 0,
    this.collectedThisMonth = 0,
    this.unitsInArrears = 0,
    this.vacantUnits = 0,
    this.unitsPaidThisMonth = 0,
    this.topArrearsShare = 0,
    this.prepaid = 0,
    this.monthCollectionOfRoll = 0,
  });
}

class RentalKpiEngine {
  static RentalKpis compute(
    List<RentalUnitModel> u, {
    List<RentPaymentModel> payments = const [],
    DateTime? now,
  }) {
    final occ = u.where((e) => e.isOccupied).length;
    final billed = u.fold<double>(0, (s, e) => s + e.totalBilledUGX);
    final paid = u.fold<double>(0, (s, e) => s + e.totalPaidUGX);
    final arrears = u.fold<double>(0, (s, e) => s + e.arrearsUGX);
    final potential = u.fold<double>(0, (s, e) => s + e.monthlyRentUGX);
    final roll = u
        .where((e) => e.isOccupied)
        .fold<double>(0, (s, e) => s + e.monthlyRentUGX);
    final n = now ?? DateTime.now();
    final topArrears = u.fold<double>(
      0,
      (m, e) => e.arrearsUGX > m ? e.arrearsUGX : m,
    );
    final monthPaid = payments
        .where((e) => e.paidAt.year == n.year && e.paidAt.month == n.month)
        .fold<double>(0, (s, e) => s + e.amountUGX);
    return RentalKpis(
      occupancy: u.isEmpty ? 0 : occ / u.length,
      collectionRate: billed <= 0 ? 0 : paid / billed,
      economicOccupancy: potential <= 0
          ? 0
          : (payments.isNotEmpty
                    ? monthPaid
                    : roll * (billed <= 0 ? 0 : paid / billed)) /
                potential,
      arrearsRate: billed <= 0 ? 0 : arrears / billed,
      arrears: arrears,
      potentialRent: potential,
      units: u.length,
      occupied: occ,
      rentRoll: roll,
      vacancyLoss: potential - roll,
      arrearsMonths: roll <= 0 ? 0 : arrears / roll,
      collectedThisMonth: monthPaid,
      unitsInArrears: u.where((e) => e.arrearsUGX > 0.01).length,
      vacantUnits: u.length - occ,
      unitsPaidThisMonth: payments
          .where((e) => e.paidAt.year == n.year && e.paidAt.month == n.month)
          .map((e) => e.unitId)
          .toSet()
          .length,
      topArrearsShare: arrears <= 0 ? 0 : topArrears / arrears,
      prepaid: u
          .where((e) => e.totalPaidUGX > e.totalBilledUGX)
          .fold(0, (s, e) => s + e.totalPaidUGX - e.totalBilledUGX),
      monthCollectionOfRoll: roll <= 0 ? 0 : monthPaid / roll,
    );
  }
}
