import '../../models/sacco_model.dart';

class SaccoKpis {
  final double par30,
      loanToDeposit,
      liquidity,
      collectionRate,
      outstanding,
      deposits;
  const SaccoKpis({
    required this.par30,
    required this.loanToDeposit,
    required this.liquidity,
    required this.collectionRate,
    required this.outstanding,
    required this.deposits,
  });
}

class SaccoKpiEngine {
  static SaccoKpis compute(
    List<SaccoMemberModel> members,
    List<SaccoLoanModel> loans, {
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    final deposits = members.fold<double>(0, (s, m) => s + m.savingsBalanceUGX);
    final shares = members.fold<double>(0, (s, m) => s + m.shareCapitalUGX);
    final out = loans.fold<double>(0, (s, l) => s + l.balanceRemainingUGX);
    final par = loans
        .where(
          (l) =>
              !l.isFullyPaid &&
              n.isAfter(l.dueDate.add(const Duration(days: 30))),
        )
        .fold<double>(0, (s, l) => s + l.balanceRemainingUGX);
    final payable = loans.fold<double>(0, (s, l) => s + l.totalPayableUGX);
    final repaid = loans.fold<double>(0, (s, l) => s + l.amountRepaidUGX);
    return SaccoKpis(
      par30: out <= 0 ? 0 : par / out,
      loanToDeposit: deposits <= 0 ? 0 : out / deposits,
      liquidity: deposits <= 0 ? 0 : (deposits + shares - out) / deposits,
      collectionRate: payable <= 0 ? 0 : repaid / payable,
      outstanding: out,
      deposits: deposits,
    );
  }
}
