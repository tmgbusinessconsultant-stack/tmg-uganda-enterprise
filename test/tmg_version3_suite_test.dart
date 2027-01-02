import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group('TMG Business Suite v3.0 \u2014 SACCO Savings/Loans & Rental Properties', () {
    test('1. SACCO Member Onboarding, Savings Deposits/Withdrawals & Loan Interest Math', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.addSaccoMember(
        fullName: 'Mukasa Kato',
        phone: '+256772111333',
        nin: 'CM90012345678A',
        initialSharesUGX: 100000,
        initialSavingsUGX: 250000,
      );
      expect(store.saccoMembers.length, 1);
      final member = store.saccoMembers.first;
      // Deposit 150,000 UGX -> Savings becomes 400,000 + 100,000 shares = 500,000 pool
      expect(
        store.recordSaccoSavings(
          memberId: member.id,
          amountUGX: 150000,
          isDeposit: true,
        ),
        isNull,
      );
      expect(store.totalSaccoSavingsUGX, 500000);
      // Issue 1,000,000 UGX loan at 10% interest -> 1,100,000 total payable
      expect(
        store.issueSaccoLoan(
          memberId: member.id,
          principalUGX: 1000000,
          interestRatePercent: 10,
          durationMonths: 4,
        ),
        isNull,
      );
      expect(store.totalSaccoLoanDueUGX, 1100000);
      // Repay 400,000 UGX -> 700,000 remaining
      final loan = store.saccoLoans.first;
      expect(
        store.recordSaccoLoanRepayment(loanId: loan.id, paymentUGX: 400000),
        isNull,
      );
      expect(store.totalSaccoLoanDueUGX, 700000);
    });
    test(
      '2. Rental Property Units, Monthly Rent Collection & Arrears Calculation',
      () {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.addRentalUnit(
          propertyName: 'Kampala Plaza Arcade',
          unitNumber: 'Shop B-04',
          monthlyRentUGX: 800000,
          tenantName: 'Namukasa Fashion House',
          tenantPhone: '+256701999888',
          initialPaidUGX: 500000,
        );
        expect(store.rentalUnits.length, 1);
        expect(store.totalRentalArrearsUGX, 300000);
        // Collect remaining 300,000 UGX arrears -> 0 arrears
        final unit = store.rentalUnits.first;
        expect(
          store.recordRentPayment(
            unitId: unit.id,
            periodLabel: 'November 2026',
            amountUGX: 300000,
            paymentMethod: 'MTN MoMo',
          ),
          isNull,
        );
        expect(store.totalRentalArrearsUGX, 0);
        expect(store.totalRentCollectedUGX, 300000);
      },
    );
  });
}
