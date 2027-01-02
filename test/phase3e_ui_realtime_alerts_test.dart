import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/features/partners/partner_admin_oversight_card.dart';
import 'package:tmg_app/features/partners/partner_hub_screen.dart';
import 'package:tmg_app/features/partners/partner_realtime_alert_overlay.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/models/partners/partner_wallet.dart';
import 'package:tmg_app/models/partners/partner_withdrawal_request.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/partners/partner_payment_gateway_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase3e_ui_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PartnerPaymentGatewayService.customExecutor = null;
  });

  tearDown(() {
    PartnerPaymentGatewayService.customExecutor = null;
  });

  testWidgets(
    'Global alert overlay pops up live banner when a notification arrives',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final partner = store.registerPartnerProfile(
        PartnerProfile(
          partnerId: 'PTR-UI-01',
          type: PartnerType.deliveryRider,
          fullName: 'Rami Al-Dosari',
          phone: '+97455443322',
          countryCode: 'QA',
          city: 'Doha',
          currencyCode: 'QAR',
          accessPin: '1357',
          createdAt: DateTime.now(),
        ),
      );
      store.verifyPartnerProfile(partner.partnerId, approved: true);
      expect(
        store.loginAsPartner(phoneOrId: partner.phone, plainPin: '1357'),
        isNull,
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => PartnerRealtimeAlertOverlay(
            store: store,
            child: child ?? const SizedBox.shrink(),
          ),
          home: PartnerHubScreen(
            store: store,
            partner: partner,
            onSignOut: store.logoutPartner,
          ),
        ),
      );
      await tester.pump();
      // Post a new job -> triggers live notification & global top banner
      store.createPartnerJob(
        PartnerJob(
          jobId: 'JOB-UI-01',
          businessId: store.activeBusinessId,
          branchId: 'BR-01',
          category: PartnerJobCategory.values.first,
          requiredPartnerType: PartnerType.deliveryRider,
          title: 'Pearl Qatar Express Drop',
          pickupLocation: 'West Bay',
          dropoffLocation: 'Porto Arabia',
          rewardAmount: 75,
          currencyCode: 'QAR',
          createdAt: DateTime.now(),
        ),
      );
      await tester.pump();
      expect(
        find.textContaining('New Marketplace Job: Pearl Qatar Express Drop'),
        findsOneWidget,
      );
      expect(find.textContaining('Live GPS Telemetry'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'Admin Oversight Card One-Tap Auto-Disburse button triggers gateway payout',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final partner = store.registerPartnerProfile(
        PartnerProfile(
          partnerId: 'PTR-UI-PAY',
          type: PartnerType.deliveryRider,
          fullName: 'Zainab Ali',
          phone: '+97455667788',
          countryCode: 'QA',
          city: 'Doha',
          currencyCode: 'QAR',
          accessPin: '2580',
          payoutMethod: 'QPay Qatar',
          payoutAccount: 'QA98QNBA000011223344',
          createdAt: DateTime.now(),
        ),
      );
      store.verifyPartnerProfile(partner.partnerId, approved: true);
      store.allPartnerWallets[partner.partnerId] = const PartnerWallet(
        partnerId: 'PTR-UI-PAY',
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
      PartnerPaymentGatewayService.customExecutor =
          ({required request, required rail, required idempotencyKey}) async =>
              PartnerPayoutGatewayResult(
                success: true,
                rail: rail,
                providerReference: 'QPAY-DOHA-7721',
              );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PartnerAdminOversightCard(store: store),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Auto-Disburse'), findsNothing);
      expect(find.text('Approve'), findsOneWidget);
      await tester.ensureVisible(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(find.text('Auto-Disburse'), findsOneWidget);
      await tester.ensureVisible(find.text('Auto-Disburse'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Auto-Disburse'));
      await tester.pumpAndSettle();
      final settled = store.allPartnerWithdrawals.first;
      expect(settled.status, PartnerWithdrawalStatus.paid);
      expect(settled.referenceCode, 'QPAY-DOHA-7721');
    },
  );
}
