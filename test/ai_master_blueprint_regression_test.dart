import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';
import 'package:tmg_app/services/analytics/tmg_ai_gateway_client.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/document_standards/document_quality_scorer.dart';
import 'package:tmg_app/services/document_standards/document_release_gate.dart';
import 'package:tmg_app/services/history/ai_document_history_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('tmg_ai_master_');
    Hive.init(tempDir.path);
  });

  tearDown(() {
    TmgAiGatewayClient.httpClientOverride = null;
    TmgAiGatewayClient.idTokenProviderOverride = null;
    TmgLiveAiService.forceOfflineMode = false;
    TmgLiveAiService.clearSessionMemory();
    AiDocumentHistoryService.clearActiveContext();
  });

  tearDownAll(() {
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group('TMG Master AI Blueprint Regression Suite (P0 & P1)', () {
    test('AI-001: Governance default models & legacy gemini-3.5-* policies align with backend registry', () {
      final defaultPolicy = TenantAiGovernancePolicy(
        businessId: 'biz_reg_01',
        updatedAt: DateTime.now().toUtc(),
      );
      expect(defaultPolicy.allowedModels, contains('gemini-2.5-flash'));
      expect(defaultPolicy.allowedModels, contains('gemini-2.5-pro'));

      final legacyPolicy = TenantAiGovernancePolicy(
        businessId: 'biz_legacy_01',
        consentGranted: true,
        allowedModels: const ['gemini-3.5-flash-lite', 'gemini-3.5-pro'],
        updatedAt: DateTime.now().toUtc(),
      );
      expect(
        AiGovernancePolicyService.selectModelForTier(
          policy: legacyPolicy,
          tier: AiTaskTier.fast,
        ),
        'gemini-2.5-flash-lite',
      );
      expect(
        AiGovernancePolicyService.selectModelForTier(
          policy: legacyPolicy,
          tier: AiTaskTier.reasoning,
        ),
        'gemini-2.5-pro',
      );
    });

    test('AI-008 & AI-009: Cached responses report isLiveOnline=false, fromCache=true and stay strictly isolated per workspace', () async {
      final storeA = TmgStore();
      storeA.tryRegisterAndLoginBoss(
        bossName: 'Tenant A Boss',
        phone: '+256771000111',
        bossPin: '4829',
        type: BusinessType.retail,
        planName: 'Business Plan',
        feeUGX: 60000,
        branchName: 'Branch A',
        openTime: '08:00',
        closeTime: '21:00',
        workerName: 'Cashier A',
        workerPin: '7391',
      );

      final storeB = TmgStore();
      storeB.tryRegisterAndLoginBoss(
        bossName: 'Tenant B Boss',
        phone: '+256771000222',
        bossPin: '5913',
        type: BusinessType.pharmacy,
        planName: 'Business Plan',
        feeUGX: 60000,
        branchName: 'Branch B',
        openTime: '08:00',
        closeTime: '21:00',
        workerName: 'Cashier B',
        workerPin: '8426',
      );

      await AiGovernancePolicyService.savePolicy(
        policy: TenantAiGovernancePolicy(
          businessId: storeA.activeBusinessId,
          consentGranted: true,
          updatedAt: DateTime.now().toUtc(),
        ),
        actorRole: 'BOSS',
        actorName: 'Tenant A Boss',
      );
      await AiGovernancePolicyService.savePolicy(
        policy: TenantAiGovernancePolicy(
          businessId: storeB.activeBusinessId,
          consentGranted: true,
          updatedAt: DateTime.now().toUtc(),
        ),
        actorRole: 'BOSS',
        actorName: 'Tenant B Boss',
      );

      int gatewayCalls = 0;
      TmgAiGatewayClient.idTokenProviderOverride = () async =>
          'firebase_token_a';
      TmgAiGatewayClient.httpClientOverride = MockClient((req) async {
        gatewayCalls++;
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'ok': true,
            'reply': 'Verified guide for ${body['businessId']}',
            'source': 'cloud',
            'model': 'gemini-2.5-flash',
            'businessId': body['businessId'],
          }),
          200,
        );
      });

      final firstReply = await TmgLiveAiService.askCoPilot(
        store: storeA,
        question: 'How do I close my daily shift?',
      );
      expect(firstReply.isLiveOnline, isTrue);
      expect(firstReply.fromCache, isFalse);
      expect(gatewayCalls, 1);

      // Second identical question in Tenant A hits cache and accurately reports isLiveOnline=false, fromCache=true
      final cachedReply = await TmgLiveAiService.askCoPilot(
        store: storeA,
        question: 'How do I close my daily shift?',
      );
      expect(cachedReply.isLiveOnline, isFalse);
      expect(cachedReply.fromCache, isTrue);
      expect(gatewayCalls, 1);

      // Tenant B must NOT receive Tenant A's cached reply
      final tenantBReply = await TmgLiveAiService.askCoPilot(
        store: storeB,
        question: 'How do I close my daily shift?',
      );
      expect(tenantBReply.fromCache, isFalse);
      expect(tenantBReply.text, contains(storeB.activeBusinessId));
      expect(gatewayCalls, 2);
    });

    test('AI-013: DocumentReleaseGate blocks documents with unreplaced placeholders or credential leaks even when structure score is high', () {
      const leakyContent = '''
1. Executive Summary
Comprehensive strategic plan covering problem, solution, market, competitor, persona, revenue model, cost structure, capital requirements, funding request, break-even, swot, risk, implementation, and recommendation.
Note: [TODO: insert verified revenue] and debug hash pbkdf2:10000:salt:hash.
''';
      final score = DocumentQualityScorer.evaluate(
        slug: 'business-plan',
        content: leakyContent,
      );
      expect(score.hasCriticalDefect, isTrue);
      expect(score.isClientReady, isFalse);
      expect(
        DocumentReleaseGate.evaluate(score),
        DocumentReleaseDecision.draftOnly,
      );
    });

    test('AI-016: AiDocumentHistoryService isolates tenant histories and prevents unscoped cross-tenant leakage', () async {
      await AiDocumentHistoryService.save(
        businessId: 'biz_iso_alpha',
        toolSlug: 'business-plan',
        toolTitle: 'Alpha Plan',
        output: 'Confidential Alpha Output',
        prompt: 'Plan Alpha',
        usedLiveGemini: true,
      );
      await AiDocumentHistoryService.save(
        businessId: 'biz_iso_beta',
        toolSlug: 'business-plan',
        toolTitle: 'Beta Plan',
        output: 'Confidential Beta Output',
        prompt: 'Plan Beta',
        usedLiveGemini: true,
      );

      final alphaDocs = await AiDocumentHistoryService.all(
        businessId: 'biz_iso_alpha',
      );
      final betaDocs = await AiDocumentHistoryService.all(
        businessId: 'biz_iso_beta',
      );
      final guestDocs = await AiDocumentHistoryService.all();

      expect(alphaDocs.map((d) => d.toolTitle), ['Alpha Plan']);
      expect(betaDocs.map((d) => d.toolTitle), ['Beta Plan']);
      expect(guestDocs, isEmpty);
    });
  });
}
