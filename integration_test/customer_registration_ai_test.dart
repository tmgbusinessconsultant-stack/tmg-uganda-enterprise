import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';
import 'package:tmg_app/services/analytics/tmg_ai_gateway_client.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/document_standards/document_quality_scorer.dart';
import 'package:tmg_app/services/document_standards/document_release_gate.dart';
import 'package:tmg_app/services/history/ai_document_history_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('tmg_int_journey_');
    Hive.init(tempDir.path);
  });

  tearDown(() {
    TmgAiGatewayClient.httpClientOverride = null;
    TmgAiGatewayClient.idTokenProviderOverride = null;
    TmgLiveAiService.forceOfflineMode = false;
    TmgLiveAiService.clearSessionMemory();
    AiDocumentHistoryService.clearActiveContext();
  });

  testWidgets('AI-020: Complete installation -> registration -> AI authorization -> document generation -> history restoration journey', (tester) async {
    final store = TmgStore();

    // 1. Customer registers workspace & activates tenant session
    final regError = store.tryRegisterAndLoginBoss(
      bossName: 'Sarah Nakato',
      phone: '+256772112233',
      bossPin: '4927',
      type: BusinessType.retail,
      planName: 'Enterprise Plan',
      feeUGX: 120000,
      branchName: 'Kampala Flagship',
      openTime: '08:00',
      closeTime: '21:00',
      workerName: 'David Okello',
      workerPin: '6184',
    );
    expect(regError, isNull);
    final bizId = store.activeBusinessId;
    expect(bizId, isNotEmpty);

    // 2. Administrator grants AI governance consent for the workspace
    await AiGovernancePolicyService.savePolicy(
      policy: TenantAiGovernancePolicy(
        businessId: bizId,
        consentGranted: true,
        updatedAt: DateTime.now().toUtc(),
      ),
      actorRole: 'BOSS',
      actorName: 'Sarah Nakato',
    );

    // 3. Authenticated cloud AI request succeeds
    TmgAiGatewayClient.idTokenProviderOverride = () async => 'verified_firebase_id_token';
    TmgAiGatewayClient.httpClientOverride = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(req.headers['Authorization'], 'Bearer verified_firebase_id_token');
      expect(body['businessId'], bizId);
      return http.Response(
        jsonEncode({
          'ok': true,
          'reply': '1. Executive Summary\nKampala Flagship retail operations are active with verified controls.\n2. Recommendation\nMaintain daily shift reconciliation and reorder thresholds.',
          'source': 'cloud',
          'model': 'gemini-2.5-flash',
          'businessId': bizId,
        }),
        200,
      );
    });

    final aiReply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'Summarize my retail operations readiness.',
    );
    expect(aiReply.isLiveOnline, isTrue);
    expect(aiReply.text, contains('Kampala Flagship'));

    // 4. Customer generates an enterprise deliverable & verifies quality gate
    final deliverable = await TmgAiToolsEngine.generate(
      slug: 'business-plan',
      userInput: 'Expand Kampala Flagship retail store to 2 branches in Uganda.',
      marketConfig: MarketConfig.ugandaConfig,
      businessId: bizId,
      workspaceRole: 'BOSS',
      clientOrganization: store.activeBusiness.bossName,
    );
    expect(deliverable.usedLiveGemini, isTrue);
    final score = DocumentQualityScorer.evaluate(
      slug: deliverable.slug,
      content: deliverable.output,
    );
    expect(score.hasCriticalDefect, isFalse);

    // 5. Save to workspace-scoped history, logout, sign in again & restore authorized history
    final saved = await AiDocumentHistoryService.save(
      businessId: bizId,
      toolSlug: deliverable.slug,
      toolTitle: deliverable.title,
      output: deliverable.output,
      prompt: 'Expand Kampala Flagship',
      usedLiveGemini: true,
      currencyCode: 'UGX',
      status: DocumentReleaseGate.isClientReady(score) ? 'CLIENT_READY' : 'DRAFT',
    );
    expect(saved.id, isNotEmpty);

    store.logout();
    AiDocumentHistoryService.clearActiveContext();
    expect(await AiDocumentHistoryService.all(), isEmpty);

    // Sign back in and restore tenant history
    final loggedIn = store.loginAsBoss(phoneOrName: '+256772112233', pin: '4927');
    expect(loggedIn, isTrue);
    final restored = await AiDocumentHistoryService.all(businessId: store.activeBusinessId);
    expect(restored.length, 1);
    expect(restored.first.id, saved.id);
  });
}
