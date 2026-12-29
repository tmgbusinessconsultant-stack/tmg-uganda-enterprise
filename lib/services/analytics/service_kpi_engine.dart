import '../../models/pos_receipt_model.dart';

class ServiceKpis {
  final double avgTicket, repeatRate, revenuePerStaff, jobsPerDay;
  final int jobs, clients;
  final double walkInShare, topClientShare, discountRate;
  const ServiceKpis({
    required this.avgTicket,
    required this.repeatRate,
    required this.revenuePerStaff,
    required this.jobsPerDay,
    required this.jobs,
    required this.clients,
    this.walkInShare = 0,
    this.topClientShare = 0,
    this.discountRate = 0,
  });
}

class ServiceKpiEngine {
  static ServiceKpis compute(
    List<PosReceiptModel> all, {
    int periodDays = 30,
    DateTime? from,
    DateTime? to,
  }) {
    final completed = all
        .where((r) => r.status == ReceiptStatus.completed)
        .toList();
    final receipts = completed
        .where(
          (r) =>
              (from == null || !r.createdAt.isBefore(from)) &&
              (to == null || !r.createdAt.isAfter(to)),
        )
        .toList();
    final named = completed
        .where(
          (r) =>
              r.customerName.trim().isNotEmpty &&
              r.customerName != 'Walk-In Customer',
        )
        .toList();
    final counts = <String, int>{};
    for (final r in named) {
      counts[r.customerName] = (counts[r.customerName] ?? 0) + 1;
    }
    final repeat = counts.values.where((c) => c > 1).length;
    final staff = receipts.map((r) => r.cashierName).toSet().length;
    final byClient = <String, double>{};
    for (final r in named) {
      byClient[r.customerName] = (byClient[r.customerName] ?? 0) + r.finalTotal;
    }
    final namedRev = byClient.values.fold<double>(0, (a, b) => a + b);
    final sub = receipts.fold<double>(0, (s, r) => s + r.subtotal);
    final disc = receipts.fold<double>(0, (s, r) => s + r.discountAmount);
    final rev = receipts.fold<double>(0, (s, r) => s + r.finalTotal);
    return ServiceKpis(
      avgTicket: receipts.isEmpty ? 0 : rev / receipts.length,
      repeatRate: counts.isEmpty ? 0 : repeat / counts.length,
      revenuePerStaff: staff == 0 ? 0 : rev / staff,
      jobsPerDay: periodDays <= 0 ? 0 : receipts.length / periodDays,
      jobs: receipts.length,
      clients: counts.length,
      walkInShare: receipts.isEmpty
          ? 0
          : receipts
                    .where(
                      (r) =>
                          r.customerName.trim().isEmpty ||
                          r.customerName == 'Walk-In Customer',
                    )
                    .length /
                receipts.length,
      topClientShare: namedRev <= 0 || byClient.isEmpty
          ? 0
          : byClient.values.reduce((a, b) => a > b ? a : b) / namedRev,
      discountRate: sub <= 0 ? 0 : disc / sub,
    );
  }
}
