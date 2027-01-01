import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/features/platform_v2/services/subscription_billing_center_engine.dart';
import 'package:tmg_app/features/platform_v2/services/subscription_payment_service.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase1_pay_auth_');
    Hive.init(dir.path);
  });

  group(
    'Phase 1 (P0-004 & P0-014): Client Entitlement Isolation & Receipt Proof',
    () {
      test('P0-004: applyLocalPlanActivation never unlocks workspace transactions without signed server license', () {
        TmgWorkspaceAuthorizationService.resetStateForTesting();
        final biz = BusinessModel(
          id: 'biz_p004_unlicensed',
          businessName: 'Doha Ventures',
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

        SubscriptionPaymentService.instance.applyLocalPlanActivation(
          uid: 'uid_amina',
          planId: 'enterprise',
        );
        expect(
          SubscriptionPaymentService
              .instance
              .locallyRequestedPlans['uid_amina'],
          'enterprise',
        );

        // Authoritative workspace entitlement must still require a server-signed license
        final decision = TmgWorkspaceAuthorizationService.evaluateWorkspace(
          biz,
        );
        expect(decision.canCreateTransactions, isFalse);
        expect(decision.status, WorkspaceLicenseStatus.missing);
      });

      test('P0-014: Billing receipt creation rejects missing payment proof and succeeds with verified reference', () async {
        final biz = BusinessModel(
          id: 'biz_p014_billing',
          businessName: 'Doha Ventures',
          bossName: 'Director Amina',
          phone: '+97444001122',
          businessType: BusinessType.retail,
          planName: 'Enterprise',
          monthlyFeeUGX: 79,
          amountPaidUGX: 79,
          branches: const [],
          currencyCode: 'QAR',
          isDemo: false,
          lifecycleState: WorkspaceLifecycleState.active,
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

        final receipt = await SubscriptionBillingCenterEngine.createDocument(
          biz: biz,
          type: BillingDocumentType.receipt,
          grossAmount: 287.56,
          paymentProvider: 'Stripe',
          referenceNumber: 'pi_verified_998877',
        );
        expect(receipt.referenceNumber, 'pi_verified_998877');
        expect(receipt.type, BillingDocumentType.receipt);
      });
    },
  );
}
