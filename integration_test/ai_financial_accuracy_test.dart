import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';
import 'package:tmg_app/services/analytics/tmg_ai_analyst.dart';
import 'package:tmg_app/services/analytics/tmg_ai_gateway_client.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('tmg_int_finance_');
    Hive.init(tempDir.path);
  });

  tearDown(() {
    TmgAiGatewayClient.httpClientOverride = null;
    TmgAiGatewayClient.idTokenProviderOverride = null;
    TmgLiveAiService.clearSessionMemory();
  });

  testWidgets('AI-021: Deterministic financial grounding injects exact verified ledger figures into AI context', (tester) async {
    final store = TmgStore()
      ..tryRegisterAndLoginBoss(
        bossName: 'Finance Owner',
        phone: '+256773119900',
        bossPin: '4829',
        type: BusinessType.retail,
        planName: 'Enterprise Plan',
        feeUGX: 120000,
        branchName: 'Main Branch',
        openTime: '08:00',
        closeTime: '21:00',
        workerName: 'Cashier',
        workerPin: '7391',
      );

    final bizId = store.activeBusinessId;
    final branchId = store.activeBusiness.branches.first.id;
    final now = DateTime.now();

    // Add deterministic daily sales & expense ledger records
    store.allRecords.addAll([
      DailyRecordModel(
        id: 'rec_day_1',
        businessId: bizId,
        branchId: branchId,
        date: now,
        totalSalesUGX: 500000,
        totalExpensesUGX: 50000,
        currencyCode: store.currencyCode,
        recordedByWorkerName: 'Cashier',
      ),
    ]);

    final verifiedReport = TmgAiAnalyst.analyzeBusiness(
      business: store.activeBusiness,
      records: store.records,
      items: store.catalogItems,
      receipts: store.receipts,
      customers: store.customers,
    );
    expect(verifiedReport.grossSalesUGX, 500000);
    expect(verifiedReport.trueNetProfitUGX, 450000);

    await AiGovernancePolicyService.savePolicy(
      policy: TenantAiGovernancePolicy(
        businessId: bizId,
        consentGranted: true,
        updatedAt: DateTime.now().toUtc(),
      ),
      actorRole: 'BOSS',
      actorName: 'Finance Owner',
    );

    String capturedSystemInstruction = '';
    TmgAiGatewayClient.idTokenProviderOverride = () async => 'verified_token';
    TmgAiGatewayClient.httpClientOverride = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      capturedSystemInstruction = (body['systemInstruction'] as String?) ?? '';
      return http.Response(
        jsonEncode({
          'ok': true,
          'reply': 'Verified Gross Sales: 500,000 | True Net Profit: 450,000.',
          'source': 'cloud',
          'model': 'gemini-2.5-flash',
          'businessId': bizId,
        }),
        200,
      );
    });

    final reply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'What is my exact gross sales and true net profit?',
    );
    expect(capturedSystemInstruction, contains('VERIFIED TENANT METRICS ($bizId'));
    expect(capturedSystemInstruction, contains('Gross Sales=500000'));
    expect(capturedSystemInstruction, contains('True Net Profit=450000'));
    expect(reply.text, contains('450,000'));
  });
}
