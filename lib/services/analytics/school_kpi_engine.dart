import '../../models/v4_sectors_model.dart';

class SchoolKpis {
  final double collectionRate,
      arrearsRate,
      fullyPaidShare,
      avgClassSize,
      arrears;
  final int students, classes;
  const SchoolKpis({
    required this.collectionRate,
    required this.arrearsRate,
    required this.fullyPaidShare,
    required this.avgClassSize,
    required this.arrears,
    required this.students,
    required this.classes,
  });
}

class SchoolKpiEngine {
  static SchoolKpis compute(List<SchoolStudentModel> s) {
    final billed = s.fold<double>(0, (a, e) => a + e.termFeesBilledUGX);
    final paid = s.fold<double>(0, (a, e) => a + e.termFeesPaidUGX);
    final arrears = s.fold<double>(0, (a, e) => a + e.feeBalanceUGX);
    final classes = s.map((e) => e.className).toSet().length;
    final full = s.where((e) => e.feeBalanceUGX <= 0.01).length;
    return SchoolKpis(
      collectionRate: billed <= 0 ? 0 : paid / billed,
      arrearsRate: billed <= 0 ? 0 : arrears / billed,
      fullyPaidShare: s.isEmpty ? 0 : full / s.length,
      avgClassSize: classes == 0 ? 0 : s.length / classes,
      arrears: arrears,
      students: s.length,
      classes: classes,
    );
  }
}
