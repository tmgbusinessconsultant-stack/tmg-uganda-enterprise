import '../../models/sacco_model.dart';

class SaccoKpis {
  final int members, activeBorrowers, overdueLoans;
  final int newMembers30d, zeroSavings;
  final double borrowerShare, avgLoan, interestDue;
  final double par30,
      loanToDeposit,
      liquidity,
      collectionRate,
      outstanding,
      deposits,
      par1,
      par90,
      dueCollectionRate,
      topBorrowerShare,
      savingsPerMember;
  const SaccoKpis({
    required this.par30,
    required this.loanToDeposit,
    required this.liquidity,
    required this.collectionRate,
    required this.outstanding,
    required this.deposits,
    this.par1 = 0,
    this.par90 = 0,
    this.dueCollectionRate = 0,
    this.topBorrowerShare = 0,
    this.savingsPerMember = 0,
    this.members = 0,
    this.activeBorrowers = 0,
    this.overdueLoans = 0,
    this.newMembers30d = 0,
    this.zeroSavings = 0,
    this.borrowerShare = 0,
    this.avgLoan = 0,
    this.interestDue = 0,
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
    double parDays(int d) => loans
        .where(
          (l) => !l.isFullyPaid && n.isAfter(l.dueDate.add(Duration(days: d))),
        )
        .fold(0, (s, l) => s + l.balanceRemainingUGX);
    var expectedDue = 0.0;
    for (final l in loans) {
      final total = l.dueDate.difference(l.issuedAt).inDays;
      final elapsed = n.difference(l.issuedAt).inDays;
      final f = total <= 0 ? 1.0 : (elapsed / total).clamp(0.0, 1.0);
      expectedDue += l.totalPayableUGX * f;
    }
    final byMember = <String, double>{};
    for (final l in loans) {
      byMember[l.memberId] =
          (byMember[l.memberId] ?? 0) + l.balanceRemainingUGX;
    }
    final payable = loans.fold<double>(0, (s, l) => s + l.totalPayableUGX);
    final repaid = loans.fold<double>(0, (s, l) => s + l.amountRepaidUGX);
    return SaccoKpis(
      par30: out <= 0 ? 0 : par / out,
      loanToDeposit: deposits <= 0 ? 0 : out / deposits,
      liquidity: deposits <= 0 ? 0 : (deposits + shares - out) / deposits,
      collectionRate: payable <= 0 ? 0 : repaid / payable,
      outstanding: out,
      deposits: deposits,
      par1: out <= 0 ? 0 : parDays(0) / out,
      par90: out <= 0 ? 0 : parDays(90) / out,
      dueCollectionRate: expectedDue <= 0 ? 0 : repaid / expectedDue,
      topBorrowerShare: out <= 0 || byMember.isEmpty
          ? 0
          : byMember.values.reduce((a, b) => a > b ? a : b) / out,
      savingsPerMember: members.isEmpty ? 0 : deposits / members.length,
      members: members.length,
      activeBorrowers: byMember.entries.where((e) => e.value > 0.01).length,
      newMembers30d: members
          .where(
            (m) =>
                !m.joinedAt.isBefore(n.subtract(const Duration(days: 30))) &&
                !m.joinedAt.isAfter(n),
          )
          .length,
      zeroSavings: members.where((m) => m.savingsBalanceUGX <= 0).length,
      borrowerShare: members.isEmpty
          ? 0
          : byMember.entries.where((e) => e.value > 0.01).length /
                members.length,
      avgLoan: loans.where((l) => !l.isFullyPaid).isEmpty
          ? 0
          : out / loans.where((l) => !l.isFullyPaid).length,
      interestDue: loans.fold(
        0,
        (s, l) => s + (l.totalPayableUGX - l.principalUGX),
      ),
      overdueLoans: loans
          .where((l) => !l.isFullyPaid && n.isAfter(l.dueDate))
          .length,
    );
  }
}
