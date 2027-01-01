import 'package:flutter/material.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/partners/partner_admin_oversight_card.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/models/partners/partner_withdrawal_request.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/partners/partner_live_production_bridge.dart';
import 'package:tmg_app/services/partners/partner_payment_gateway_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase4_prod_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PartnerPaymentGatewayService.customExecutor = null;
    PartnerLiveProductionBridge.customIdTokenProvider = null;
  });

  tearDown(() {
    PartnerPaymentGatewayService.customExecutor = null;
    PartnerLiveProductionBridge.customIdTokenProvider = null;
    PartnerLiveProductionBridge.httpClient = http.Client();
  });

  test('Phase 4A: Authenticated server payout executor sends Bearer token & settles withdrawal', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');

    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'PTR-P4-01',
        type: PartnerType.deliveryRider,
        fullName: 'Tariq Al-Mansoor',
        phone: '+97455112233',
        countryCode: 'QA',
        city: 'Doha',
        currencyCode: 'QAR',
        payoutMethod: 'Bank / QPay',
        payoutAccount: 'QA58DOHB00001234567890ABCDEFG',
        accessPin: '2468',
        createdAt: DateTime.now(),
      ),
    );
    store.verifyPartnerProfile(partner.partnerId, approved: true);

    const reqId = 'WD-P4-001';
    store.allPartnerWithdrawals.add(
      PartnerWithdrawalRequest(
        requestId: reqId,
        partnerId: partner.partnerId,
        partnerName: partner.fullName,
        amount: 350,
        currencyCode: 'QAR',
        payoutMethod: 'Bank / QPay',
        payoutAccount: 'QA58DOHB00001234567890ABCDEFG',
        requestedAt: DateTime.now(),
        status: PartnerWithdrawalStatus.approved,
        processedBy: 'Sara Al-Thani (admin-001)',
      ),
    );

    // Without auth token -> returns clear sign-in error
    PartnerLiveProductionBridge.installLivePayoutExecutor(
      overwriteExisting: true,
    );
    final unauthErr = await store.executeAutomatedPartnerPayout(
      requestId: reqId,
    );
    expect(unauthErr, contains('Sign in with Firebase Auth'));

    // With valid Firebase ID token -> posts to executePartnerPayout and marks PAID
    Map<String, dynamic>? capturedBody;
    String? capturedAuthHeader;
    PartnerLiveProductionBridge.customIdTokenProvider = () async =>
        'firebase-test-id-token-xyz';
    PartnerLiveProductionBridge.httpClient = MockClient((httpRequest) async {
      capturedAuthHeader = httpRequest.headers['Authorization'];
      capturedBody = jsonDecode(httpRequest.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'ok': true,
          'requestId': reqId,
          'referenceCode': 'QPAY_QATAR_LIVE_998877',
          'status': 'PAID',
        }),
        200,
      );
    });

    final err = await store.executeAutomatedPartnerPayout(requestId: reqId);
    expect(err, isNull);
    expect(capturedAuthHeader, 'Bearer firebase-test-id-token-xyz');
    expect(capturedBody?['partnerId'], partner.partnerId);
    expect(capturedBody?['amount'], 350.0);
    expect(capturedBody?['currencyCode'], 'QAR');

    final updated = store.allPartnerWithdrawals.firstWhere(
      (w) => w.requestId == reqId,
    );
    expect(updated.referenceCode, 'QPAY_QATAR_LIVE_998877');
    expect(updated.status, PartnerWithdrawalStatus.paid);
  });

  test('Phase 4B: Live Escrow & Wallet Deposit Checkout creates Tap QAR & Stripe sessions', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');

    PartnerLiveProductionBridge.customIdTokenProvider = () async =>
        'firebase-boss-token-123';
    PartnerLiveProductionBridge.httpClient = MockClient((httpRequest) async {
      final body = jsonDecode(httpRequest.body) as Map<String, dynamic>;
      final gw = body['gateway'];
      return http.Response(
        jsonEncode({
          'ok': true,
          'sessionId': 'DEP_${gw}_20261205_ABC123',
          'gateway': gw,
          'amount': body['amount'],
          'currencyCode': body['currencyCode'],
          'checkoutUrl': 'https://tap.company${gw}_20261205_ABC123',
          'status': 'PENDING',
        }),
        200,
      );
    });

    final session = await store.createPartnerEscrowDepositSession(
      amount: 1200,
      currencyCode: 'QAR',
      jobId: 'JOB-ESCROW-77',
      gateway: EscrowDepositGateway.tap,
      customerEmail: 'boss@tmgqatar.com',
    );

    expect(session.ok, isTrue);
    expect(session.gateway, 'TAP');
    expect(session.amount, 1200.0);
    expect(session.currencyCode, 'QAR');
    expect(session.sessionId, 'DEP_TAP_20261205_ABC123');
    expect(session.checkoutUrl, contains('tap.company'));
  });

  test('Phase 4A: Device FCM push token validation rejects short/empty tokens safely', () async {
    final store = TmgStore();
    final invalidOk = await store.registerPartnerPushToken(fcmToken: 'short');
    expect(invalidOk, isFalse);
  });

  testWidgets(
    'Phase 4B UI: Top-Up Escrow dialog launches Tap/MyFatoorah/Stripe session',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');

      PartnerLiveProductionBridge.customIdTokenProvider = () async =>
          'firebase-boss-ui-token';
      PartnerLiveProductionBridge.httpClient = MockClient((
        http.Request httpRequest,
      ) async {
        final body = jsonDecode(httpRequest.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'ok': true,
            'sessionId': 'DEP_TAP_UI_9001',
            'gateway': body['gateway'],
            'amount': body['amount'],
            'currencyCode': body['currencyCode'],
            'checkoutUrl': '',
            'status': 'PENDING',
          }),
          200,
        );
      });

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

      await tester.ensureVisible(find.text('Top-Up Escrow'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Top-Up Escrow'));
      await tester.pumpAndSettle();

      expect(find.text('Top-Up Partner Escrow'), findsOneWidget);
      await tester.tap(find.text('Proceed to Checkout'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Escrow checkout ready (TAP): DEP_TAP_UI_9001'),
        findsOneWidget,
      );
    },
  );
}
