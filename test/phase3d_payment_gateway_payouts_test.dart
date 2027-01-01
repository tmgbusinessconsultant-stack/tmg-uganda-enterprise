import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/models/partners/partner_wallet.dart';
import 'package:tmg_app/models/partners/partner_withdrawal_request.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/partners/partner_payment_gateway_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase3d_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PartnerPaymentGatewayService.customExecutor = null;
  });

  tearDown(() {
    PartnerPaymentGatewayService.customExecutor = null;
  });

  test(
    'Regional payment rail resolver maps QAR -> QPay Qatar and UGX -> MTN MoMo',
    () {
      expect(
        PartnerPaymentGatewayService.resolveRail(
          payoutMethod: 'Bank / QPay',
          currencyCode: 'QAR',
        ),
        PartnerPaymentRail.qpayQatar,
      );
      expect(
        PartnerPaymentGatewayService.resolveRail(
          payoutMethod: 'MTN MoMo',
          currencyCode: 'UGX',
        ),
        PartnerPaymentRail.mtnMomo,
      );
      expect(
        PartnerPaymentGatewayService.resolveRail(
          payoutMethod: 'Stripe Connect',
          currencyCode: 'USD',
        ),
        PartnerPaymentRail.stripeConnect,
      );
    },
  );

  test('Automated gateway payout settles withdrawal, notifies partner, blocks double-pay, and rolls back on error', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'PTR-PAY-01',
        type: PartnerType.deliveryRider,
        fullName: 'Samuel Kato',
        phone: '+256772112233',
        countryCode: 'UG',
        city: 'Kampala',
        currencyCode: 'UGX',
        accessPin: '5193',
        payoutMethod: 'MTN MoMo',
        payoutAccount: '+256772112233',
        createdAt: DateTime.now(),
      ),
    );
    store.verifyPartnerProfile(partner.partnerId, approved: true);
    store.allPartnerWallets[partner.partnerId] = const PartnerWallet(
      partnerId: 'PTR-PAY-01',
      currencyCode: 'UGX',
      availableBalance: 120000,
      lifetimeEarnings: 120000,
    );
    expect(
      store.requestPartnerWithdrawal(
        partnerId: partner.partnerId,
        amount: 80000,
      ),
      isNull,
    );
    final reqId = store.allPartnerWithdrawals.first.requestId;

    // 0. Phase 3 (P0-011 & P0-012): Pending payout cannot execute before approval, and approval requires verified actor
    final unapprovedErr = await store.executeAutomatedPartnerPayout(
      requestId: reqId,
    );
    expect(unapprovedErr, contains('must be approved'));
    expect(
      store.approvePartnerWithdrawal(requestId: reqId, approvedBy: ''),
      contains('Verified approver identity'),
    );
    expect(
      store.approvePartnerWithdrawal(
        requestId: reqId,
        approvedBy: 'Samuel Kato',
        approverUserId: partner.partnerId,
      ),
      contains('Maker-checker violation'),
    );
    expect(
      store.approvePartnerWithdrawal(
        requestId: reqId,
        approvedBy: 'Director Amina',
        approverUserId: 'usr_director_amina',
      ),
      isNull,
    );

    // 1. Simulate gateway failure -> preserves approved status without losing funds
    PartnerPaymentGatewayService.customExecutor =
        ({required request, required rail, required idempotencyKey}) async =>
            PartnerPayoutGatewayResult(
              success: false,
              rail: rail,
              errorMessage: 'MTN MoMo upstream timeout',
            );
    final failErr = await store.executeAutomatedPartnerPayout(requestId: reqId);
    expect(failErr, contains('timeout'));
    expect(
      store.allPartnerWithdrawals
          .firstWhere((w) => w.requestId == reqId)
          .status,
      PartnerWithdrawalStatus.approved,
    );
    // 2. Simulate gateway success -> marks paid, records provider reference & notifies partner
    PartnerPaymentGatewayService.customExecutor =
        ({required request, required rail, required idempotencyKey}) async =>
            PartnerPayoutGatewayResult(
              success: true,
              rail: rail,
              providerReference: 'MOMO-UG-994812',
            );
    final okErr = await store.executeAutomatedPartnerPayout(requestId: reqId);
    expect(okErr, isNull);
    final settled = store.allPartnerWithdrawals.firstWhere(
      (w) => w.requestId == reqId,
    );
    expect(settled.status, PartnerWithdrawalStatus.paid);
    expect(settled.referenceCode, 'MOMO-UG-994812');
    expect(
      store
          .notificationsForPartner(partner.partnerId)
          .any((n) => n.type == 'PAYOUT'),
      isTrue,
    );
    // 3. Idempotency guard blocks duplicate disbursement
    final dupErr = await store.executeAutomatedPartnerPayout(requestId: reqId);
    expect(dupErr, contains('already been paid'));
  });
}
