import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  test('Phase 16 SACCO Governance: Maker-checker loan auth, 3x savings limit, collateral lock, over-repayment guard & audit trail', () async {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Kampala Unity SACCO',
      bossName: 'Grace Namukasa',
      bossPin: '8492',
      phone: '+256772123456',
      type: BusinessType.sacco,
      planName: 'Enterprise Plan',
      feeUGX: 0,
      currencyCode: 'UGX',
      branchName: 'Central Branch',
      openTime: '08:00',
      closeTime: '17:00',
      managerPin: '6193',
    );
    final bizId = store.activeBusiness.id;
    store.addSaccoMember(
      fullName: 'Samuel Okello',
      phone: '+256701112233',
      nin: 'CM90012345678A',
      initialSharesUGX: 100000,
      initialSavingsUGX: 200000,
    );
    final member = store.saccoMembers.first;
    expect(member.memberNumber, 'SAC-001');
    store.currentUserRole = 'WORKER';
    final workerAttempt = store.issueSaccoLoan(
      memberId: member.id,
      principalUGX: 500000,
    );
    expect(workerAttempt, contains('authorization required'));
    expect(store.saccoLoans, isEmpty);
    store.currentUserRole = 'BOSS';
    final excessiveAttempt = store.issueSaccoLoan(
      memberId: member.id,
      principalUGX: 1200000,
    );
    expect(excessiveAttempt, contains('exceeds 3x savings/share limit'));
    final validLoanErr = store.issueSaccoLoan(
      memberId: member.id,
      principalUGX: 600000,
      interestRatePercent: 10.0,
      durationMonths: 3,
    );
    expect(validLoanErr, isNull);
    expect(store.saccoLoans.length, 1);
    final loan = store.saccoLoans.first;
    final lockedWithdrawErr = store.recordSaccoSavings(
      memberId: member.id,
      amountUGX: 150000,
      isDeposit: false,
    );
    expect(lockedWithdrawErr, contains('collateral lock'));
    final overPayErr = store.recordSaccoLoanRepayment(
      loanId: loan.id,
      paymentUGX: loan.balanceRemainingUGX + 50000,
    );
    expect(overPayErr, contains('exceeds remaining loan balance'));
    final exactPayErr = store.recordSaccoLoanRepayment(
      loanId: loan.id,
      paymentUGX: loan.balanceRemainingUGX,
    );
    expect(exactPayErr, isNull);
    expect(loan.balanceRemainingUGX, 0);
    final unlockedWithdrawErr = store.recordSaccoSavings(
      memberId: member.id,
      amountUGX: 150000,
      isDeposit: false,
    );
    expect(unlockedWithdrawErr, isNull);
    expect(member.savingsBalanceUGX, 50000);
    final logs = await AuditLogService.recentLogs(businessId: bizId);
    expect(logs.any((l) => l.action == 'SACCO_MEMBER_REGISTERED'), isTrue);
    expect(logs.any((l) => l.action == 'SACCO_LOAN_ISSUED'), isTrue);
    expect(logs.any((l) => l.action == 'SACCO_LOAN_REPAYMENT'), isTrue);
    expect(logs.any((l) => l.action == 'SACCO_SAVINGS_WITHDRAWAL'), isTrue);
  });
}
