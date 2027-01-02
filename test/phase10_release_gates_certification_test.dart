import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/config/country_pack_registry.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/features/platform_v2/services/subscription_billing_center_engine.dart';
import 'package:tmg_app/features/platform_v2/services/subscription_payment_service.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/models/partners/partner_wallet.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/accounts/enterprise_account_ledger_service.dart';
import 'package:tmg_app/services/accounts/enterprise_financial_orchestrator.dart';
import 'package:tmg_app/services/marketplace/customer_marketplace_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase10_gates_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    EnterpriseAccountingEngine.resetForTesting();
    EnterpriseAccountLedgerService.resetForTesting();
    TmgWorkspaceAuthorizationService.resetStateForTesting();
  });

  group('Phase 9 & Phase 10: Master Release-Blocking Certification Gates (Gates A through J)', () {
    test('Gates A, D, F, J: Authorization, Tenant Isolation, Payout Safety & Regulatory Readiness', () async {
      // Gate J: Regulatory readiness
      expect(
        CountryPackRegistry.canOperateLiveMoney(
          countryCode: 'QA',
          currencyCode: 'QAR',
          paymentRailId: 'qpay',
        ),
        isTrue,
      );
      expect(
        CountryPackRegistry.canOperateLiveMoney(
          countryCode: 'UNAPPROVED_XX',
          currencyCode: 'USD',
        ),
        isFalse,
      );

      // Gate D: Tenant isolation on Enterprise Account
      await EnterpriseAccountLedgerService.openEnterpriseAccount(
        accountId: 'EA-GATE-QA',
        tenantId: 'biz_gate_tenant_a',
        legalOwnerId: 'usr_owner_a',
        legalOwnerName: 'Doha Alpha Group',
        countryCode: 'QA',
        currencyCode: 'QAR',
        verifiedPayoutDestination: 'QA58DOHB00001234567890ABCDEFG',
      );
      expect(
        () => EnterpriseAccountLedgerService.projectBalance(
          tenantId: 'biz_gate_tenant_b',
          accountId: 'EA-GATE-QA',
        ),
        throwsStateError,
      );

      // Gate A & F: Unapproved payout blocked + maker-checker enforced
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final partner = store.registerPartnerProfile(
        PartnerProfile(
          partnerId: 'PTR-GATE-01',
          type: PartnerType.deliveryRider,
          fullName: 'Yousef Al-Thani',
          phone: '+97455123456',
          countryCode: 'QA',
          city: 'Doha',
          currencyCode: 'QAR',
          accessPin: '7391',
          payoutMethod: 'QPay Qatar',
          payoutAccount: 'QA58DOHB00001234567890ABCDEFG',
          createdAt: DateTime.now(),
        ),
      );
      store.verifyPartnerProfile(partner.partnerId, approved: true);
      store.allPartnerWallets[partner.partnerId] = const PartnerWallet(
        partnerId: 'PTR-GATE-01',
        currencyCode: 'QAR',
        availableBalance: 500,
        lifetimeEarnings: 500,
      );
      expect(
        store.requestPartnerWithdrawal(
          partnerId: partner.partnerId,
          amount: 200,
        ),
        isNull,
      );
      final reqId = store.allPartnerWithdrawals.first.requestId;
      expect(
        await store.executeAutomatedPartnerPayout(requestId: reqId),
        contains('must be approved'),
      );
    });

    test('Gates B, C, E, G, H, I: Durability, Idempotency, Payment Authenticity, Accounting, Reconciliation & Recovery', () async {
      final biz = BusinessModel(
        id: 'biz_gate_full',
        businessName: 'Lusail Global Enterprises',
        bossName: 'Director Amina',
        phone: '+97444001122',
        businessType: BusinessType.retail,
        planName: 'Free',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: const [],
        currencyCode: 'QAR',
        isDemo: false,
        lifecycleState: WorkspaceLifecycleState.active,
      );

      // Gate E: Local plan display change never grants paid entitlement; receipt requires payment proof
      SubscriptionPaymentService.instance.applyLocalPlanActivation(
        uid: 'usr_amina',
        planId: 'enterprise',
      );
      expect(
        TmgWorkspaceAuthorizationService.evaluateWorkspace(biz)
            .canCreateTransactions,
        isFalse,
      );
      await expectLater(
        () => SubscriptionBillingCenterEngine.createDocument(
          biz: biz,
          type: BillingDocumentType.receipt,
          grossAmount: 287.56,
          referenceNumber: '',
        ),
        throwsArgumentError,
      );

      // Gate G: Unbalanced GL posting rejected
      await expectLater(
        () => EnterpriseAccountingEngine.postJournalEntry(
          businessId: biz.id,
          reference: 'UNBAL-1',
          description: 'Invalid entry',
          postedBy: 'usr_amina',
          lines: const [
            JournalLine(accountCode: '1000', debit: 100),
            JournalLine(accountCode: '4000', credit: 90),
          ],
        ),
        throwsA(isA<AccountingBalanceException>()),
      );

      // Gate B, C, H, I: Durable idempotent posting + reconciliation + restart recovery
      await EnterpriseAccountLedgerService.openEnterpriseAccount(
        accountId: 'EA-GATE-FULL',
        tenantId: biz.id,
        legalOwnerId: 'usr_amina',
        legalOwnerName: biz.businessName,
        countryCode: 'QA',
        currencyCode: 'QAR',
        verifiedPayoutDestination: 'QA58DOHB00001234567890ABCDEFG',
      );
      await EnterpriseFinancialOrchestrator.recordPosSale(
        idempotencyKey: 'gate_pos_1',
        tenantId: biz.id,
        accountId: 'EA-GATE-FULL',
        receiptId: 'RCPT-GATE-1',
        grossAmountMajor: 500.00,
        currencyCode: 'QAR',
        isCashPayment: false,
        actorUid: 'usr_amina',
      );
      // Duplicate idempotencyKey does not double-credit
      await EnterpriseFinancialOrchestrator.recordPosSale(
        idempotencyKey: 'gate_pos_1',
        tenantId: biz.id,
        accountId: 'EA-GATE-FULL',
        receiptId: 'RCPT-GATE-1',
        grossAmountMajor: 500.00,
        currencyCode: 'QAR',
        isCashPayment: false,
        actorUid: 'usr_amina',
      );
      await EnterpriseAccountLedgerService.settlePendingToAvailable(
        idempotencyKey: 'gate_settle_1',
        tenantId: biz.id,
        accountId: 'EA-GATE-FULL',
        amountMinor: 50000,
        settlementReference: 'QPAY-GATE-SETTLE',
        actorUid: 'system',
      );

      final recon =
          await EnterpriseFinancialOrchestrator.reconcileExternalStatement(
            idempotencyKey: 'gate_recon_1',
            tenantId: biz.id,
            accountId: 'EA-GATE-FULL',
            statementReference: 'DOHB-GATE-STMT',
            expectedMinor: 50000,
            externalConfirmedMinor: 50000,
            actorUid: 'usr_amina',
          );
      expect(recon.isReconciled, isTrue);

      // Simulate restart & recover both GL and Enterprise Account from disk
      EnterpriseAccountingEngine.resetForTesting();
      EnterpriseAccountLedgerService.resetForTesting();
      expect(
        await EnterpriseAccountingEngine.hydrateFromDisk(businessId: biz.id),
        1,
      );
      await EnterpriseAccountLedgerService.hydrateFromDisk();
      expect(
        EnterpriseAccountLedgerService.projectBalance(
          tenantId: biz.id,
          accountId: 'EA-GATE-FULL',
        ).availableMinor,
        50000,
      );

      // Gate I (Marketplace): Persistence failure rolls back reserved stock
      final mkt = CustomerMarketplaceService();
      final reg = mkt.registerCustomer(
        fullName: 'Noora Al-Kuwari',
        phone: '+97455998877',
        email: 'noora@example.qa',
        plainPin: '619428',
        deliveryAddress: 'The Pearl, Doha',
      );
      mkt.verifyCustomerEmail(
        customerId: reg.account!.customerId,
        code: reg.verificationCode!,
      );
      final item = CatalogItemModel(
        id: 'sku_gate_1',
        businessId: biz.id,
        branchId: 'MAIN',
        name: 'Luxury Oud Gift Set',
        category: 'Retail',
        costPriceUGX: 150,
        sellingPriceUGX: 300,
        stockQty: 4,
        reorderLevel: 1,
        trackStock: true,
        isPublishedToMarketplace: true,
      );
      mkt.addToCustomerCart(
        customerId: reg.account!.customerId,
        business: biz,
        item: item,
        quantity: 2,
      );
      final failedCheckout = mkt.checkoutCustomerOrder(
        customerId: reg.account!.customerId,
        business: biz,
        catalogItems: [item],
        deliveryAddress: 'The Pearl, Doha',
        onCommitOrder: (_) => throw StateError('Simulated DB outage'),
      );
      expect(failedCheckout.success, isFalse);
      expect(item.stockQty, 4);
    });
  });
}
