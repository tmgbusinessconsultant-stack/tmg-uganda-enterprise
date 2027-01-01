import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/payments/payment_provider.dart';
import 'package:tmg_app/services/payments/payment_verification_service.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_stage4_');
    Hive.init(dir.path);
  });

  test('1. Pending Activation -> Payment Verified -> Active transitions workspace & refreshes entitlements', () async {
    final store = TmgStore();
    final err = store.tryRegisterAndLoginBoss(
      accountType: TmgAccountType.business,
      bossName: 'Apex Logistics',
      phone: '+1555111222',
      bossPin: '4829',
      type: BusinessType.retail,
      planName: 'Starter (Active)',
      feeUGX: 9,
      currencyCode: 'USD',
      countryCode: 'US',
      dialCode: '+1',
      branchName: 'Main Hub',
      openTime: '08:00',
      closeTime: '20:00',
      workerName: 'Cashier 1',
      workerPin: '7391',
      payNowWithMoMo: true,
      momoTransactionRef: 'PAYPAL-REF-991',
    );
    expect(err, isNull);
    final biz = store.activeBusiness;
    expect(biz.lifecycleState, WorkspaceLifecycleState.pendingActivation);

    // Verify & upgrade via PaymentVerificationService sole authority
    final result = await PaymentVerificationService.instance
        .verifyAndActivateSubscription(
          store: store,
          paymentId: 'pay_991',
          workspaceId: biz.id,
          targetPlanId: 'business',
          gateway: 'paypal',
          transactionReference: 'PAYPAL-REF-991',
          amount: 19,
          currency: 'USD',
          verifiedBy: 'ADMIN_QA',
        );

    expect(result.success, isTrue);
    expect(result.newLifecycleState, WorkspaceLifecycleState.active);
    expect(store.activeBusiness.lifecycleState, WorkspaceLifecycleState.active);
    expect(store.activeBusiness.planId, 'business');
    expect(store.activeBusiness.resolvedPlan.allowPayroll, isTrue);
    expect(store.activeBusiness.maxBranchesAllowed, 3);
    expect(result.auditRecord, isNotNull);
    expect(result.auditRecord!.verifiedBy, 'ADMIN_QA');
    expect(result.auditRecord!.gateway, 'paypal');
  });

  test('2. Webhook processor rejects invalid signatures and activates valid Stripe/PayPal webhooks idempotently', () async {
    final store = TmgStore();
    store.tryRegisterAndLoginBoss(
      accountType: TmgAccountType.personal,
      bossName: 'Clara Personal',
      phone: '+1555333444',
      bossPin: '5928',
      type: BusinessType.retail,
      planName: 'Personal Free',
      feeUGX: 0,
      branchName: '',
      openTime: '08:00',
      closeTime: '21:00',
      workerName: '',
      workerPin: '',
      payNowWithMoMo: true,
    );
    final wsId = store.activeBusiness.id;

    // Invalid signature must fail
    final badRes = await PaymentVerificationService.instance
        .processGatewayWebhook(
          store: store,
          gateway: GlobalGatewayType.stripeCard,
          eventType: 'checkout.session.completed',
          paymentId: 'wh_bad_1',
          transactionReference: 'pi_bad_1',
          workspaceId: wsId,
          targetPlanId: 'personal_premium',
          amount: 9,
          currency: 'USD',
          signatureValid: false,
        );
    expect(badRes.success, isFalse);

    // Valid webhook activates personal_premium
    final goodRes = await PaymentVerificationService.instance
        .processGatewayWebhook(
          store: store,
          gateway: GlobalGatewayType.stripeCard,
          eventType: 'checkout.session.completed',
          paymentId: 'wh_good_1',
          transactionReference: 'pi_good_1',
          workspaceId: wsId,
          targetPlanId: 'personal_premium',
          amount: 9,
          currency: 'USD',
          signatureValid: true,
        );
    expect(goodRes.success, isTrue);
    expect(store.activeBusiness.planId, 'personal_premium');
    expect(store.activeBusiness.lifecycleState, WorkspaceLifecycleState.active);

    // Replaying identical webhook paymentId is idempotent
    final replayRes = await PaymentVerificationService.instance
        .processGatewayWebhook(
          store: store,
          gateway: GlobalGatewayType.stripeCard,
          eventType: 'checkout.session.completed',
          paymentId: 'wh_good_1',
          transactionReference: 'pi_good_1',
          workspaceId: wsId,
          targetPlanId: 'personal_premium',
          amount: 9,
          currency: 'USD',
          signatureValid: true,
        );
    expect(replayRes.success, isTrue);
    expect(
      PaymentVerificationService.instance.auditTrail
          .where((a) => a.paymentId == 'wh_good_1')
          .length,
      1,
    );
  });

  test('3. Automated lifecycle transitions: trial -> active -> grace/expired -> suspended -> archived', () {
    final store = TmgStore();
    store.tryRegisterAndLoginBoss(
      accountType: TmgAccountType.business,
      bossName: 'Horizon Retail',
      phone: '+1555666777',
      bossPin: '6482',
      type: BusinessType.retail,
      planName: 'Starter',
      feeUGX: 9,
      branchName: 'Branch A',
      openTime: '08:00',
      closeTime: '20:00',
      workerName: 'Cashier',
      workerPin: '8192',
      payNowWithMoMo: false,
    );
    final biz = store.activeBusiness;
    final pvs = PaymentVerificationService.instance;

    // Day 1: Trial
    expect(
      pvs.evaluateWorkspaceLifecycle(biz, atTime: DateTime.now()),
      WorkspaceLifecycleState.trial,
    );

    // Day 32 (2 days past 30-day expiry, inside 5-day grace window): Expired / Grace
    final day32 = biz.trialEndsAt.add(const Duration(days: 2));
    expect(
      pvs.evaluateWorkspaceLifecycle(biz, atTime: day32),
      WorkspaceLifecycleState.expired,
    );

    // Day 45 (15 days past expiry, outside 5-day grace window): Suspended
    final day45 = biz.trialEndsAt.add(const Duration(days: 15));
    expect(
      pvs.evaluateWorkspaceLifecycle(biz, atTime: day45),
      WorkspaceLifecycleState.suspended,
    );

    // Day 130 (100 days past expiry): Archived
    final day130 = biz.trialEndsAt.add(const Duration(days: 100));
    expect(
      pvs.evaluateWorkspaceLifecycle(biz, atTime: day130),
      WorkspaceLifecycleState.archived,
    );
  });
}
