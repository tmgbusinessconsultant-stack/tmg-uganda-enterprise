import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/sacco_model.dart';
import 'package:tmg_app/services/analytics/sacco_kpi_engine.dart';

void main() {
  test('sacco kpis', () {
    final now = DateTime(2026, 1, 1);
    final k = SaccoKpiEngine.compute(
      [
        SaccoMemberModel(
          id: '1',
          memberNumber: 'M1',
          fullName: 'A',
          savingsBalanceUGX: 1000,
          shareCapitalUGX: 200,
        ),
      ],
      [
        SaccoLoanModel(
          id: '1',
          memberId: '1',
          memberName: 'A',
          principalUGX: 100,
          interestRatePercent: 0,
          amountRepaidUGX: 0,
          dueDate: DateTime(2025, 11, 1),
        ),
        SaccoLoanModel(
          id: '2',
          memberId: '1',
          memberName: 'A',
          principalUGX: 900,
          interestRatePercent: 0,
          amountRepaidUGX: 0,
          dueDate: DateTime(2026, 6, 1),
        ),
      ],
      now: now,
    );
    expect(k.par30, 0.1);
    expect(k.loanToDeposit, 1.0);
    expect(k.liquidity, closeTo(0.2, 1e-9));
    expect(k.par1, 0.1);
    expect(k.par90, 0);
    expect(k.overdueLoans, 1);
    expect(k.activeBorrowers, 1);
    expect(k.topBorrowerShare, 1.0);
    expect(k.savingsPerMember, 1000);
    expect(k.dueCollectionRate, 0);
    expect(k.borrowerShare, 1.0);
    expect(k.avgLoan, 500);
    expect(k.zeroSavings, 0);
  });
}
