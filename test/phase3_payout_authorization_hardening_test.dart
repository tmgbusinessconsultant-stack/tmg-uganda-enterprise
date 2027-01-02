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
    final dir = Directory.systemTemp.createTempSync('tmg_phase3_payout_auth_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PartnerPaymentGatewayService.customExecutor = null;
  });

  tearDown(() {
    PartnerPaymentGatewayService.customExecutor = null;
  });

  group('Phase 3 (P0-011 to P0-013): Payout Authorization, Maker-Checker & Settlement Proof', () {
    test('Blocks unapproved execution, self-approval, unconfirmed manual paid status, and missing provider reference', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');

      final partner = store.registerPartnerProfile(
        PartnerProfile(
          partnerId: 'PTR-QAR-77',
          type: PartnerType.deliveryRider,
          fullName: 'Tariq Al-Kuwari',
          phone: '+97455009988',
          countryCode: 'QAR',
          city: 'Doha',
          currencyCode: 'QAR',
          accessPin: '4821',
          payoutMethod: 'QPay Qatar',
          payoutAccount: 'QA58DOHB00001234567890ABCDEFG',
          createdAt: DateTime.now(),
        ),
      );
      store.verifyPartnerProfile(partner.partnerId, approved: true);
      store.allPartnerWallets[partner.partnerId] = const PartnerWallet(
        partnerId: 'PTR-QAR-77',
        currencyCode: 'QAR',
        availableBalance: 2500,
        lifetimeEarnings: 2500,
      );

      expect(
        store.requestPartnerWithdrawal(
          partnerId: partner.partnerId,
          amount: 1000,
        ),
        isNull,
      );
      final reqId = store.allPartnerWithdrawals.first.requestId;

      // P0-011: Pending withdrawal cannot execute
      expect(
        await store.executeAutomatedPartnerPayout(requestId: reqId),
        contains('must be approved'),
      );

      // P0-012: Self-approval & anonymous 'TMG Admin' rejected
      expect(
        store.approvePartnerWithdrawal(
          requestId: reqId,
          approvedBy: 'Tariq Al-Kuwari',
          approverUserId: partner.partnerId,
        ),
        contains('Maker-checker violation'),
      );
      expect(
        store.approvePartnerWithdrawal(
          requestId: reqId,
          approvedBy: 'TMG Admin',
        ),
        contains('Verified approver identity'),
      );

      // Valid executive approval succeeds
      expect(
        store.approvePartnerWithdrawal(
          requestId: reqId,
          approvedBy: 'Director Amina',
          approverUserId: 'usr_director_amina',
        ),
        isNull,
      );

      // P0-013: Unconfirmed manual paid marking is rejected
      expect(
        store.markPartnerWithdrawalPaid(
          requestId: reqId,
          referenceCode: 'MANUAL-123',
          paidBy: 'Director Amina',
          providerSettlementConfirmed: false,
        ),
        contains('Confirmed provider or bank settlement evidence is required'),
      );

      // P0-013: Gateway response without providerReference holds payout for reconciliation
      PartnerPaymentGatewayService.customExecutor =
          ({required request, required rail, required idempotencyKey}) async =>
              PartnerPayoutGatewayResult(
                success: true,
                rail: rail,
                providerReference: '',
              );

      final holdErr = await store.executeAutomatedPartnerPayout(
        requestId: reqId,
      );
      expect(holdErr, contains('held for reconciliation'));
      expect(
        store.allPartnerWithdrawals
            .firstWhere((w) => w.requestId == reqId)
            .status,
        PartnerWithdrawalStatus.approved,
      );
    });
  });
}
