import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';
import 'package:tmg_app/services/analytics/tmg_ai_gateway_client.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/history/ai_document_history_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('tmg_int_isolation_');
    Hive.init(tempDir.path);
  });

  tearDown(() {
    TmgAiGatewayClient.httpClientOverride = null;
    TmgAiGatewayClient.idTokenProviderOverride = null;
    TmgLiveAiService.clearSessionMemory();
    AiDocumentHistoryService.clearActiveContext();
  });

  testWidgets('AI-022: Two-tenant live isolation prevents cross-tenant cache, memory & document history leakage', (tester) async {
    final storeA = TmgStore()
      ..tryRegisterAndLoginBoss(
        bossName: 'Owner Alpha',
        phone: '+256771334455',
        bossPin: '4829',
        type: BusinessType.retail,
        planName: 'Business Plan',
        feeUGX: 60000,
        branchName: 'Alpha Branch',
        openTime: '08:00',
        closeTime: '20:00',
        workerName: 'Worker Alpha',
        workerPin: '7391',
      );
    final storeB = TmgStore()
      ..tryRegisterAndLoginBoss(
        bossName: 'Owner Beta',
        phone: '+256771667788',
        bossPin: '5913',
        type: BusinessType.pharmacy,
        planName: 'Business Plan',
        feeUGX: 60000,
        branchName: 'Beta Pharmacy',
        openTime: '08:00',
        closeTime: '20:00',
        workerName: 'Worker Beta',
        workerPin: '8426',
      );

    for (final id in [storeA.activeBusinessId, storeB.activeBusinessId]) {
      await AiGovernancePolicyService.savePolicy(
        policy: TenantAiGovernancePolicy(
          businessId: id,
          consentGranted: true,
          updatedAt: DateTime.now().toUtc(),
        ),
        actorRole: 'BOSS',
        actorName: 'Owner',
      );
    }

    TmgAiGatewayClient.idTokenProviderOverride = () async => 'verified_token';
    TmgAiGatewayClient.httpClientOverride = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final biz = body['businessId'] as String;
      return http.Response(
        jsonEncode({
          'ok': true,
          'reply': 'Tenant-isolated response for $biz',
          'source': 'cloud',
          'model': 'gemini-2.5-flash',
          'businessId': biz,
        }),
        200,
      );
    });

    final replyA = await TmgLiveAiService.askCoPilot(
      store: storeA,
      question: 'How do I export monthly reports?',
    );
    final replyB = await TmgLiveAiService.askCoPilot(
      store: storeB,
      question: 'How do I export monthly reports?',
    );
    expect(replyA.text, contains(storeA.activeBusinessId));
    expect(replyB.text, contains(storeB.activeBusinessId));
    expect(replyB.text, isNot(contains(storeA.activeBusinessId)));

    await AiDocumentHistoryService.save(
      businessId: storeA.activeBusinessId,
      toolSlug: 'sop-builder',
      toolTitle: 'Alpha Secret SOP',
      output: 'Alpha Confidential Procedure',
      prompt: 'SOP Alpha',
      usedLiveGemini: true,
    );

    final betaHistory = await AiDocumentHistoryService.all(businessId: storeB.activeBusinessId);
    expect(betaHistory, isEmpty);
  });
}
