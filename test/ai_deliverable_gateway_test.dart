import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';
import 'package:tmg_app/services/analytics/tmg_ai_gateway_client.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';

void main() {
  setUpAll(() {
    Hive.init(Directory.systemTemp.createTempSync('tmg_deliverable_').path);
  });

  tearDown(() {
    TmgAiGatewayClient.httpClientOverride = null;
    TmgAiGatewayClient.idTokenProviderOverride = null;
  });

  test('TmgAiToolsEngine sends X-TMG-Workspace-Session header and returns live Gemini deliverable', () async {
    String? capturedSessionHeader;
    String? capturedModel;

    await AiGovernancePolicyService.savePolicy(
      policy: TenantAiGovernancePolicy(
        businessId: 'biz_doha_coffee_01',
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
      actorName: 'Deliverable Test Boss',
    );

    TmgAiGatewayClient.idTokenProviderOverride = () async => null;
    TmgAiGatewayClient.httpClientOverride = MockClient((request) async {
      capturedSessionHeader = request.headers['X-TMG-Workspace-Session'];
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      capturedModel = body['model'] as String?;
      return http.Response(
        jsonEncode({
          'reply':
              '# Executive Business Plan\nLive Gemini Deliverable Verified.',
          'model': 'gemini-2.5-flash',
          'businessId': body['businessId'],
        }),
        200,
      );
    });

    final result = await TmgAiToolsEngine.generate(
      slug: 'business-plan',
      userInput:
          'Launch a specialty coffee roastery in Doha Qatar with 3 branches.',
      marketConfig: MarketConfig.globalConfig,
      businessId: 'biz_doha_coffee_01',
      workspaceRole: 'BOSS',
    );

    expect(capturedSessionHeader, 'biz_doha_coffee_01:BOSS');
    expect(capturedModel, 'gemini-2.5-flash');
    expect(result.usedLiveGemini, isTrue);
    expect(result.output, contains('Live Gemini Deliverable Verified'));
  });
}
