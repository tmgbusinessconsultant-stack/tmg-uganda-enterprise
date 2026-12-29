import '../../models/pos_receipt_model.dart';

class ServiceKpis {
  final double avgTicket, repeatRate, revenuePerStaff, jobsPerDay;
  final int jobs, clients;
  const ServiceKpis({
    required this.avgTicket,
    required this.repeatRate,
    required this.revenuePerStaff,
    required this.jobsPerDay,
    required this.jobs,
    required this.clients,
  });
}

class ServiceKpiEngine {
  static ServiceKpis compute(
    List<PosReceiptModel> receipts, {
    int periodDays = 30,
  }) {
    final named = receipts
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
    final rev = receipts.fold<double>(0, (s, r) => s + r.finalTotal);
    return ServiceKpis(
      avgTicket: receipts.isEmpty ? 0 : rev / receipts.length,
      repeatRate: counts.isEmpty ? 0 : repeat / counts.length,
      revenuePerStaff: staff == 0 ? 0 : rev / staff,
      jobsPerDay: periodDays <= 0 ? 0 : receipts.length / periodDays,
      jobs: receipts.length,
      clients: counts.length,
    );
  }
}
