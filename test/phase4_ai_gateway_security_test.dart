import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/tmg_ai_gateway_client.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/firebase/firebase_sync_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_phase4_ai_sec_');
    Hive.init(dir.path);
  });

  tearDown(() {
    TmgAiGatewayClient.gatewayUrlOverride = '';
    TmgAiGatewayClient.httpClientOverride = null;
    TmgAiGatewayClient.idTokenProviderOverride = null;
  });

  group('Phase 4 AI Security Gateway & Zero Client Secret Suite', () {
    test('Client never stores or syncs provider geminiApiKey in TmgStore or FirebaseSyncService', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.updateGeminiApiKey('AIzaSy_SECRET_SHOULD_BE_PURGED');
      expect(store.geminiApiKey, isEmpty);

      await FirebaseSyncService.pushGlobalAiKey(
        'AIzaSy_SECRET_SHOULD_NOT_PUSH',
      );
      final pulled = await FirebaseSyncService.pullGlobalAiKey();
      expect(pulled, isNull);
    });

    test('TmgLiveAiService falls back cleanly offline when no authenticated cloud session exists', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      TmgAiGatewayClient.idTokenProviderOverride = () async => null;

      final reply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'How do I check daily sales?',
      );
      expect(reply.isLiveOnline, isFalse);
      expect(reply.text, contains('Interactive Demo AI'));
    });

    test('TmgLiveAiService & TmgAiToolsEngine call authenticated AI Gateway with Bearer token and tenant businessId', () async {
      final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
      await AiGovernancePolicyService.savePolicy(
        policy: TenantAiGovernancePolicy(
          businessId: store.activeBusinessId,
          consentGranted: true,
          allowedModels: const [
            'gemini-2.0-flash',
            'gemini-2.5-flash',
            'gemini-3.5-flash-lite',
            'gemini-3.5-pro',
          ],
          updatedAt: DateTime.now().toUtc(),
        ),
        actorRole: 'BOSS',
        actorName: 'Security Test Boss',
      );
      final capturedRequests = <http.Request>[];

      TmgAiGatewayClient.gatewayUrlOverride = 'https://example.test';
      TmgAiGatewayClient.idTokenProviderOverride = () async =>
          'firebase_id_token_abc123';
      TmgAiGatewayClient.httpClientOverride = MockClient((request) async {
        capturedRequests.add(request);
        return http.Response(
          jsonEncode({
            'reply': 'Verified server-mediated AI response.',
            'model': 'gemini-2.5-flash',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final reply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'Summarize our cash flow health today.',
      );
      expect(reply.isLiveOnline, isTrue);
      expect(reply.text, equals('Verified server-mediated AI response.'));
      expect(capturedRequests, hasLength(1));

      final req1 = capturedRequests.first;
      expect(req1.url.host, isNot(contains('://googleapis.com')));
      expect(req1.url.queryParameters.containsKey('key'), isFalse);
      expect(
        req1.headers['Authorization'],
        equals('Bearer firebase_id_token_abc123'),
      );
      expect(req1.headers.containsKey('x-goog-api-key'), isFalse);
      final body1 = jsonDecode(req1.body) as Map<String, dynamic>;
      expect(body1['businessId'], equals(store.activeBusinessId));

      final toolRes = await TmgAiToolsEngine.generate(
        slug: 'business-plan',
        userInput: 'Retail pharmacy expansion in Kampala',
        marketConfig: MarketConfig.ugandaConfig,
        businessId: store.activeBusinessId,
      );
      expect(toolRes.usedLiveGemini, isTrue);
      expect(toolRes.output, contains('Verified server-mediated AI response.'));
      expect(capturedRequests, hasLength(3));
    });

    test('TmgAiToolsEngine degrades safely to offline deliverable when gateway rejects with 401/403/429', () async {
      TmgAiGatewayClient.gatewayUrlOverride = 'https://example.test';
      TmgAiGatewayClient.idTokenProviderOverride = () async =>
          'expired_or_cross_tenant_token';
      TmgAiGatewayClient.httpClientOverride = MockClient((_) async {
        return http.Response(
          jsonEncode({'error': 'Active tenant membership required'}),
          403,
        );
      });

      final toolRes = await TmgAiToolsEngine.generate(
        slug: 'business-plan',
        userInput: 'Cross-tenant test brief',
        marketConfig: MarketConfig.globalConfig,
        businessId: 'foreign_tenant_999',
      );
      expect(toolRes.usedLiveGemini, isFalse);
      expect(toolRes.output, isNotEmpty);
    });
  });
}
