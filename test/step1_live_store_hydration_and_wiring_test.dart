import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/models/partners/partner_wallet.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/accounts/enterprise_account_ledger_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/partners/partner_payment_gateway_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_step1_live_wiring_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    EnterpriseAccountingEngine.resetForTesting();
    EnterpriseAccountLedgerService.resetForTesting();
    PartnerPaymentGatewayService.customExecutor = null;
  });

  group('Production Step 1: Cold-Start Hydration & Live TmgStore Financial Orchestrator Wiring', () {
    test('1. POS checkout and Partner payout automatically update Enterprise Account & GL, and survive cold-start hydration', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final eaId = 'EA-${biz.id}';

      await EnterpriseAccountLedgerService.openEnterpriseAccount(
        accountId: eaId,
        tenantId: biz.id,
        legalOwnerId: 'usr_owner_qa',
        legalOwnerName: biz.businessName,
        countryCode: biz.currencyCode == 'QAR' ? 'QA' : 'UG',
        currencyCode: biz.currencyCode,
        verifiedPayoutDestination: 'QA58DOHB00001234567890ABCDEFG',
      );

      // 1. Live POS Digital Checkout -> Pending Settlement + GL Revenue Entry
      final branchId = biz.branches.first.id;
      final item = CatalogItemModel(
        id: 'sku_step1_pos',
        businessId: biz.id,
        branchId: branchId,
        name: 'Enterprise Cloud Terminal',
        category: 'Hardware',
        costPriceUGX: 400,
        sellingPriceUGX: 1000,
        stockQty: 10,
        reorderLevel: 2,
        trackStock: true,
      );
      store.addCatalogItem(item);
      store.addToCart(item, 2);

      final receipt = store.checkoutCartWithReceipt(
        branchId: branchId,
        workerName: 'Cashier Amina',
        paymentMethod: PaymentMethod.bankCard,
      );
      expect(receipt, isNotNull);

      // Allow unawaited orchestrator task to flush to Hive
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final afterPos = EnterpriseAccountLedgerService.projectBalance(
        tenantId: biz.id,
        accountId: eaId,
      );
      expect(afterPos.pendingMinor, greaterThan(0));
      expect(EnterpriseAccountingEngine.entriesForBusiness(biz.id).length, 1);

      // Settle pending funds to available so we can execute a live partner payout
      await EnterpriseAccountLedgerService.settlePendingToAvailable(
        idempotencyKey: 'settle_step1_1',
        tenantId: biz.id,
        accountId: eaId,
        amountMinor: afterPos.pendingMinor,
        settlementReference: 'QPAY-SETTLE-STEP1',
        actorUid: 'system',
      );

      // 2. Approved Partner Payout -> Automatic Disbursement + GL Expense Entry
      final partner = store.registerPartnerProfile(
        PartnerProfile(
          partnerId: 'PTR-STEP1-01',
          type: PartnerType.deliveryRider,
          fullName: 'Tariq Al-Mansoori',
          phone: '+97455112233',
          countryCode: biz.currencyCode == 'QAR' ? 'QA' : 'UG',
          city: 'Doha',
          currencyCode: biz.currencyCode,
          accessPin: '7391',
          payoutMethod: 'QPay Qatar',
          payoutAccount: 'QA58DOHB00001234567890ABCDEFG',
          createdAt: DateTime.now(),
        ),
      );
      store.verifyPartnerProfile(partner.partnerId, approved: true);
      store.allPartnerWallets[partner.partnerId] = PartnerWallet(
        partnerId: partner.partnerId,
        currencyCode: biz.currencyCode,
        availableBalance: 500,
        lifetimeEarnings: 500,
      );
      expect(
        store.requestPartnerWithdrawal(
          partnerId: partner.partnerId,
          amount: 300,
        ),
        isNull,
      );
      final reqId = store.allPartnerWithdrawals.first.requestId;
      expect(
        store.approvePartnerWithdrawal(
          requestId: reqId,
          approvedBy: 'Director Amina',
          approverUserId: 'usr_director_amina',
        ),
        isNull,
      );

      PartnerPaymentGatewayService.customExecutor =
          ({required request, required rail, required idempotencyKey}) async =>
              PartnerPayoutGatewayResult(
                success: true,
                rail: rail,
                providerReference: 'QPAY-DISB-STEP1-99',
              );

      final payoutErr = await store.executeAutomatedPartnerPayout(
        requestId: reqId,
        processedBy: 'Director Amina',
      );
      expect(payoutErr, isNull);
      expect(EnterpriseAccountingEngine.entriesForBusiness(biz.id).length, 2);

      // 3. Simulate Cold App Restart -> Hydrate both ledgers from disk
      EnterpriseAccountingEngine.resetForTesting();
      EnterpriseAccountLedgerService.resetForTesting();
      expect(EnterpriseAccountLedgerService.accountById(eaId), isNull);

      await EnterpriseAccountLedgerService.hydrateFromDisk();
      await EnterpriseAccountingEngine.hydrateFromDisk(businessId: biz.id);

      expect(EnterpriseAccountLedgerService.accountById(eaId), isNotNull);
      expect(EnterpriseAccountingEngine.entriesForBusiness(biz.id).length, 2);
    });
  });
}
