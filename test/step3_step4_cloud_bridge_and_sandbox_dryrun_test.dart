import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/accounts/enterprise_account_cloud_bridge.dart';
import 'package:tmg_app/services/accounts/enterprise_account_ledger_service.dart';
import 'package:tmg_app/services/accounts/enterprise_financial_orchestrator.dart';
import 'package:tmg_app/services/payments/payment_provider.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_step34_sandbox_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    EnterpriseAccountingEngine.resetForTesting();
    EnterpriseAccountLedgerService.resetForTesting();
    EnterpriseAccountCloudBridge.customHttpClient = null;
    EnterpriseAccountCloudBridge.customTokenSupplier = null;
    EnterpriseAccountCloudBridge.customBaseUrl = null;
  });

  group('Production Steps 3 & 4: Cloud Bridge, Hardened Firestore Rules & Sandbox Money Dry-Run', () {
    test('1. QPay Qatar sandbox checkout -> Cloud Bridge open/settle/payout -> Bank statement reconciliation (0 discrepancy)', () async {
      // 1. Verify QPay Qatar provider currency routing
      final qpay = QPayQatarProvider();
      expect(qpay.supportsCurrency('QAR'), isTrue);
      expect(qpay.supportsCurrency('UGX'), isFalse);

      final checkout = await qpay.initiateCheckout(
        businessId: 'biz_doha_01',
        planKey: 'enterprise',
        amount: 2500.00,
        currencyCode: 'QAR',
      );
      expect(checkout.success, isTrue);
      expect(checkout.transactionReference, startsWith('QPAY-PENDING-'));

      // 2. Wire Cloud Bridge to mock Render backend server
      EnterpriseAccountCloudBridge.customBaseUrl = 'https://example.test';
      EnterpriseAccountCloudBridge.customTokenSupplier = () async =>
          'firebase_id_tok_amina';

      final capturedAuthHeaders = <String>[];
      EnterpriseAccountCloudBridge.customHttpClient = MockClient((req) async {
        capturedAuthHeaders.add(req.headers['Authorization'] ?? '');
        if (req.url.path == '/api/accounts/open') {
          return http.Response(
            jsonEncode({
              'ok': true,
              'account': {'accountId': 'EA-QA-01', 'currencyCode': 'QAR'},
            }),
            201,
          );
        }
        if (req.url.path == '/api/accounts/movements') {
          return http.Response(
            jsonEncode({'ok': true, 'duplicate': false}),
            201,
          );
        }
        if (req.url.path == '/api/accounts/biz_doha_01/EA-QA-01/balance') {
          return http.Response(
            jsonEncode({
              'ok': true,
              'balance': {
                'availableMinor': 150000,
                'reservedMinor': 0,
                'currencyCode': 'QAR',
              },
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final openResp = await EnterpriseAccountCloudBridge.openAccount(
        businessId: 'biz_doha_01',
        accountId: 'EA-QA-01',
        legalOwnerName: 'Doha Holding WLL',
        countryCode: 'QA',
        currencyCode: 'QAR',
        verifiedPayoutDestination: 'QA58DOHB00001234567890ABCDEFG',
      );
      expect(openResp.ok, isTrue);
      expect(openResp.statusCode, 201);

      final movResp = await EnterpriseAccountCloudBridge.recordMovement(
        businessId: 'biz_doha_01',
        accountId: 'EA-QA-01',
        idempotencyKey: 'qpay_settle_dryrun_1',
        type: 'settlementRelease',
        amountMinor: 250000,
        referenceId: 'QPAY-SETTLE-2027-01',
      );
      expect(movResp.ok, isTrue);

      final balResp =
          await EnterpriseAccountCloudBridge.fetchAuthoritativeBalance(
            businessId: 'biz_doha_01',
            accountId: 'EA-QA-01',
          );
      expect(balResp.ok, isTrue);
      expect((balResp.data['balance'] as Map)['availableMinor'], 150000);
      expect(
        capturedAuthHeaders.every((h) => h == 'Bearer firebase_id_tok_amina'),
        isTrue,
      );

      // 3. Complete local Enterprise Account + GL + Statement Reconciliation Dry-Run
      await EnterpriseAccountLedgerService.openEnterpriseAccount(
        accountId: 'EA-QA-01',
        tenantId: 'biz_doha_01',
        legalOwnerId: 'uid_amina',
        legalOwnerName: 'Doha Holding WLL',
        countryCode: 'QA',
        currencyCode: 'QAR',
        verifiedPayoutDestination: 'QA58DOHB00001234567890ABCDEFG',
      );

      await EnterpriseFinancialOrchestrator.recordPosSale(
        idempotencyKey: 'dryrun_pos_1',
        tenantId: 'biz_doha_01',
        accountId: 'EA-QA-01',
        receiptId: 'TMG-QA-0001',
        grossAmountMajor: 2500.00,
        currencyCode: 'QAR',
        isCashPayment: false,
        actorUid: 'uid_cashier_1',
      );

      await EnterpriseAccountLedgerService.settlePendingToAvailable(
        idempotencyKey: 'dryrun_settle_1',
        tenantId: 'biz_doha_01',
        accountId: 'EA-QA-01',
        amountMinor: 250000,
        settlementReference: 'QPAY-SETTLE-2027-01',
        actorUid: 'system',
      );

      await EnterpriseFinancialOrchestrator.executeAuthorizedDisbursement(
        idempotencyKey: 'dryrun_disb_1',
        tenantId: 'biz_doha_01',
        accountId: 'EA-QA-01',
        batchOrPoReference: 'PAY-QA-001',
        category: DisbursementCategory.supplierPoPayment,
        amountMinor: 100000,
        actorUid: 'uid_maker_1',
        approverUid: 'uid_checker_amina',
        providerSettlementReference: 'DOHB-SWIFT-9901',
      );

      final recon =
          await EnterpriseFinancialOrchestrator.reconcileExternalStatement(
            tenantId: 'biz_doha_01',
            accountId: 'EA-QA-01',
            statementReference: 'DOHB-STMT-2027-01-01',
            idempotencyKey: 'recon_dryrun_1',
            expectedMinor: 150000,
            externalConfirmedMinor: 150000,
            actorUid: 'uid_checker_amina',
          );
      expect(recon.isReconciled, isTrue);
      expect(recon.discrepancyMinor, 0);
    });

    test('2. Production firestore.rules enforces server-only writes on Enterprise Accounts, Ledger Movements, Idempotency Keys & Payments', () {
      final rules = File('firestore.rules').readAsStringSync();
      expect(
        rules,
        contains(
          'match /businesses/{businessId}/enterprise_accounts/{accountId}',
        ),
      );
      expect(rules, contains('match /ledger_movements/{movementId}'));
      expect(rules, contains('match /idempotency_keys/{key}'));
      expect(rules, contains('match /payments/{paymentId}'));
      expect(rules, contains('match /billing_webhook_events/{eventId}'));
      expect(rules, contains('allow create, update, delete: if false;'));
    });
  });
}
