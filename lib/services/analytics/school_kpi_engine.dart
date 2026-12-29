import '../../models/v4_sectors_model.dart';

class SchoolKpis {
  final double collectionRate,
      arrearsRate,
      fullyPaidShare,
      avgClassSize,
      arrears,
      staleArrears;
  final int students, classes, defaulters;
  const SchoolKpis({
    required this.collectionRate,
    required this.arrearsRate,
    required this.fullyPaidShare,
    required this.avgClassSize,
    required this.arrears,
    required this.students,
    required this.classes,
    this.staleArrears = 0,
    this.defaulters = 0,
  });
}

class SchoolKpiEngine {
  static SchoolKpis compute(List<SchoolStudentModel> all, {DateTime? now}) {
    final s = all.where((e) => e.studentStatus == 'active').toList();
    final billed = s.fold<double>(0, (a, e) => a + e.netBilledUGX);
    final paid = s.fold<double>(0, (a, e) => a + e.termFeesPaidUGX);
    final arrears = s.fold<double>(0, (a, e) => a + e.feeBalanceUGX);
    final classes = s.map((e) => e.className).toSet().length;
    final full = s
        .where((e) => e.netBilledUGX > 0 && e.feeBalanceUGX <= 0.01)
        .length;
    final billedCount = s.where((e) => e.netBilledUGX > 0).length;
    final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 60));
    double stale = 0;
    for (final e in s) {
      var cover = e.termFeesPaidUGX + e.bursaryUGX;
      final ch = [...e.charges]
        ..sort((a, b) => a.chargedAt.compareTo(b.chargedAt));
      for (final c in ch) {
        final unpaid = c.amount - cover;
        cover = unpaid < 0 ? -unpaid : 0;
        if (unpaid > 0 && c.chargedAt.isBefore(cutoff)) stale += unpaid;
      }
    }
    return SchoolKpis(
      collectionRate: billed <= 0 ? 0 : paid / billed,
      arrearsRate: billed <= 0 ? 0 : arrears / billed,
      fullyPaidShare: billedCount == 0 ? 0 : full / billedCount,
      staleArrears: stale,
      defaulters: s.where((e) => e.feeBalanceUGX > 0.01).length,
      avgClassSize: classes == 0 ? 0 : s.length / classes,
      arrears: arrears,
      students: s.length,
      classes: classes,
    );
  }
}
