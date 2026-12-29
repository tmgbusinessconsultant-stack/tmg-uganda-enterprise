import '../../models/rental_model.dart';

class RentalKpis {
  final double occupancy,
      collectionRate,
      economicOccupancy,
      arrearsRate,
      arrears,
      potentialRent;
  final int units, occupied;
  const RentalKpis({
    required this.occupancy,
    required this.collectionRate,
    required this.economicOccupancy,
    required this.arrearsRate,
    required this.arrears,
    required this.potentialRent,
    required this.units,
    required this.occupied,
  });
}

class RentalKpiEngine {
  static RentalKpis compute(List<RentalUnitModel> u) {
    final occ = u.where((e) => e.isOccupied).length;
    final billed = u.fold<double>(0, (s, e) => s + e.totalBilledUGX);
    final paid = u.fold<double>(0, (s, e) => s + e.totalPaidUGX);
    final arrears = u.fold<double>(0, (s, e) => s + e.arrearsUGX);
    final potential = u.fold<double>(0, (s, e) => s + e.monthlyRentUGX);
    return RentalKpis(
      occupancy: u.isEmpty ? 0 : occ / u.length,
      collectionRate: billed <= 0 ? 0 : paid / billed,
      economicOccupancy: potential <= 0
          ? 0
          : (paid > potential ? potential : paid) / potential,
      arrearsRate: billed <= 0 ? 0 : arrears / billed,
      arrears: arrears,
      potentialRent: potential,
      units: u.length,
      occupied: occ,
    );
  }
}
