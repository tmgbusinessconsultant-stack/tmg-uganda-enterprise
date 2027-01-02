import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/services/accounts/enterprise_account_ledger_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase6_ea_core_');
    Hive.init(dir.path);
  });

  setUp(() {
    EnterpriseAccountLedgerService.resetForTesting();
  });

  group('Phase 6: Enterprise Account Registry & 8-State Ledger Projection', () {
    test('1. Full lifecycle: Pending -> Available -> Reserved -> Payout Settled + Idempotency + Restart Hydration', () async {
      const tenantId = 'biz_doha_enterprise';
      const accountId = 'EA-QA-0001';

      final account =
          await EnterpriseAccountLedgerService.openEnterpriseAccount(
            accountId: accountId,
            tenantId: tenantId,
            legalOwnerId: 'usr_amina',
            legalOwnerName: 'Al-Wakra Trading WLL',
            countryCode: 'QA',
            currencyCode: 'QAR',
            verifiedPayoutDestination: 'QA58DOHB00001234567890ABCDEFG',
          );
      expect(account.currencyCode, 'QAR');

      // 1. Collect QAR 1,000.00 (100000 minor units) -> pending
      await EnterpriseAccountLedgerService.recordPendingCollection(
        idempotencyKey: 'col_001',
        tenantId: tenantId,
        accountId: accountId,
        amountMinor: 100000,
        referenceId: 'QPAY-INV-1001',
        actorUid: 'usr_amina',
      );
      // Duplicate idempotencyKey does not double-credit
      await EnterpriseAccountLedgerService.recordPendingCollection(
        idempotencyKey: 'col_001',
        tenantId: tenantId,
        accountId: accountId,
        amountMinor: 100000,
        referenceId: 'QPAY-INV-1001',
        actorUid: 'usr_amina',
      );

      var proj = EnterpriseAccountLedgerService.projectBalance(
        tenantId: tenantId,
        accountId: accountId,
      );
      expect(proj.pendingMinor, 100000);
      expect(proj.availableMinor, 0);
      expect(proj.withdrawableMinor, 0);

      // 2. Settle pending -> available
      await EnterpriseAccountLedgerService.settlePendingToAvailable(
        idempotencyKey: 'settle_001',
        tenantId: tenantId,
        accountId: accountId,
        amountMinor: 100000,
        settlementReference: 'QPAY-SETTLE-01',
        actorUid: 'system_settlement',
      );

      proj = EnterpriseAccountLedgerService.projectBalance(
        tenantId: tenantId,
        accountId: accountId,
      );
      expect(proj.pendingMinor, 0);
      expect(proj.availableMinor, 100000);
      expect(proj.withdrawableMinor, 100000);

      // 3. Reserve QAR 400.00 (40000 minor units) for approved payout
      await EnterpriseAccountLedgerService.placeReservation(
        idempotencyKey: 'res_001',
        tenantId: tenantId,
        accountId: accountId,
        amountMinor: 40000,
        referenceId: 'PAYOUT-REQ-01',
        actorUid: 'usr_accountant',
        approverUid: 'usr_amina',
      );

      proj = EnterpriseAccountLedgerService.projectBalance(
        tenantId: tenantId,
        accountId: accountId,
      );
      expect(proj.reservedMinor, 40000);
      expect(proj.withdrawableMinor, 60000);

      // 4. Execute confirmed payout -> reduces reserved and available
      await EnterpriseAccountLedgerService.executeReservedPayout(
        idempotencyKey: 'pay_001',
        tenantId: tenantId,
        accountId: accountId,
        amountMinor: 40000,
        providerSettlementReference: 'DOHB-WIRE-8822',
        actorUid: 'usr_accountant',
        approverUid: 'usr_amina',
      );

      proj = EnterpriseAccountLedgerService.projectBalance(
        tenantId: tenantId,
        accountId: accountId,
      );
      expect(proj.reservedMinor, 0);
      expect(proj.availableMinor, 60000);
      expect(proj.withdrawableMinor, 60000);

      // 5. Simulate restart and hydrate from disk
      EnterpriseAccountLedgerService.resetForTesting();
      await EnterpriseAccountLedgerService.hydrateFromDisk();
      final hydratedProj = EnterpriseAccountLedgerService.projectBalance(
        tenantId: tenantId,
        accountId: accountId,
      );
      expect(hydratedProj.availableMinor, 60000);
    });

    test('2. Marketplace split & COD tracking enforce tenant isolation and exact minor-unit conservation', () async {
      await EnterpriseAccountLedgerService.openEnterpriseAccount(
        accountId: 'EA-AE-01',
        tenantId: 'biz_dubai_1',
        legalOwnerId: 'usr_omar',
        legalOwnerName: 'Dubai Tech LLC',
        countryCode: 'AE',
        currencyCode: 'AED',
      );

      await EnterpriseAccountLedgerService.recordMarketplaceOrderSplit(
        idempotencyKey: 'mkt_split_1',
        tenantId: 'biz_dubai_1',
        sellerAccountId: 'EA-AE-01',
        grossAmountMinor: 50000, // AED 500.00
        platformCommissionMinor: 5000, // AED 50.00
        deliveryFeeMinor: 2500, // AED 25.00
        taxMinor: 2500, // AED 25.00
        orderReference: 'MKT-901',
        actorUid: 'system_mkt',
      );

      await EnterpriseAccountLedgerService.recordCodCashCollected(
        idempotencyKey: 'cod_1',
        tenantId: 'biz_dubai_1',
        accountId: 'EA-AE-01',
        amountMinor: 15000,
        orderReference: 'COD-101',
        actorUid: 'rider_07',
      );

      final proj = EnterpriseAccountLedgerService.projectBalance(
        tenantId: 'biz_dubai_1',
        accountId: 'EA-AE-01',
      );
      expect(proj.pendingMinor, 40000);
      expect(proj.platformPayableMinor, 5000);
      expect(proj.cashCollectedMinor, 15000);

      // Cross-tenant access must fail closed
      expect(
        () => EnterpriseAccountLedgerService.projectBalance(
          tenantId: 'biz_other_tenant',
          accountId: 'EA-AE-01',
        ),
        throwsStateError,
      );
    });
  });
}
