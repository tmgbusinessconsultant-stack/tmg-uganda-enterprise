import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/personal/personal_workspace_shell.dart';
import 'package:tmg_app/features/platform_v2/services/tmg_platform_v2_service.dart';
import 'package:tmg_app/main.dart';
import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';
import 'package:tmg_app/services/analytics/tmg_ai_gateway_client.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/tmg_ai_copilot_sheet.dart';
import 'package:tmg_app/widgets/tmg_language_switcher_button.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_gemmie_gate_');
    Hive.init(dir.path);
  });

  tearDown(() {
    TmgAiGatewayClient.httpClientOverride = null;
    TmgAiGatewayClient.idTokenProviderOverride = null;
    TmgAiGatewayClient.isGatewayOnline = false;
    TmgAiGatewayClient.isGeminiConfiguredOnServer = false;
    TmgPlatformV2Service.instance.clearActiveUser();
  });

  test('Gate 1: Gemmie AI connects LIVE with Firebase token, wakes sleeping gateway, and returns online reply', () async {
    int postAttempts = 0;
    TmgAiGatewayClient.idTokenProviderOverride = () async =>
        'valid_firebase_id_token_123';
    TmgAiGatewayClient.httpClientOverride = MockClient((req) async {
      if (req.method == 'GET' && req.url.path.endsWith('/status')) {
        return http.Response(
          jsonEncode({
            'ok': true,
            'gatewayOnline': true,
            'geminiConfigured': true,
          }),
          200,
        );
      }
      if (req.method == 'POST' && req.url.path.endsWith('/ai-proxy')) {
        postAttempts++;
        if (postAttempts == 1) {
          return http.Response('Service waking up', 503);
        }
        expect(
          req.headers['Authorization'],
          'Bearer valid_firebase_id_token_123',
        );
        return http.Response(
          jsonEncode({
            'reply': 'Live Gemmie Executive Strategy: Increase reorder velocity on top 5 SKUs.',
            'model': 'gemini-2.5-flash',
          }),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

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
      actorName: 'Gate Test Boss',
    );
    final reply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'Analyze my stock velocity and margin',
    );

    expect(
      postAttempts,
      2,
      reason:
          'Must automatically wake sleeping Render container and retry once',
    );
    expect(
      reply.isLiveOnline,
      isTrue,
      reason: 'Gemmie must stay LIVE online when gateway & token succeed',
    );
    expect(reply.text, contains('Live Gemmie Executive Strategy'));
  });

  testWidgets(
    'Gate 2: TmgAiCopilotSheet displays LIVE badge and renders live Gemmie response',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      TmgAiGatewayClient.isGatewayOnline = true;
      TmgAiGatewayClient.isGeminiConfiguredOnServer = true;
      TmgAiGatewayClient.idTokenProviderOverride = () async =>
          'valid_firebase_id_token_123';
      TmgAiGatewayClient.httpClientOverride = MockClient((req) async {
        if (req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'ok': true,
              'gatewayOnline': true,
              'geminiConfigured': true,
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'reply':
                'Staff PIN rotation is under Boss Dashboard > Branches & Team.',
          }),
          200,
        );
      });

      final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
      await tester.runAsync(() async {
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
          actorName: 'Gate Test Boss',
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TmgAiCopilotSheet(
              store: store,
              initialPrompt: 'How do I hire or change worker PIN?',
              replyProvider:
                  ({
                    required TmgStore store,
                    required String question,
                    required List<AiChatTurn> history,
                  }) async => const AiCoPilotReply(
                    text: 'Staff PIN rotation is under Boss Dashboard > Branches & Team.',
                    isLiveOnline: true,
                  ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('LIVE'), findsOneWidget);
      expect(
        find.textContaining('Staff PIN rotation is under Boss Dashboard'),
        findsOneWidget,
      );
      expect(find.textContaining('Live Gemini AI'), findsWidgets);
    },
  );

  testWidgets(
    'Gate 3: Personal Account top-right buttons (Language Switcher, Upgrade/Start Business, Logout) all work without freeze',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = TmgStore();
      store.tryRegisterAndLoginBoss(
        bossName: 'Tariq Personal',
        phone: '+15550100199',
        bossPin: '4829',
        type: BusinessType.retail,
        planName: 'Personal Free',
        feeUGX: 0,
        branchName: '',
        workerName: '',
        workerPin: '',
        openTime: '08:00',
        closeTime: '21:00',
      );

      await tester.pumpWidget(TmgEnterpriseApp(store: store));
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byType(PersonalWorkspaceShell), findsOneWidget);

      final langPopup = tester.widget<PopupMenuButton<String>>(
        find.descendant(
          of: find.byType(TmgLanguageSwitcherButton),
          matching: find.byType(PopupMenuButton<String>),
        ),
      );
      langPopup.onSelected?.call('ar');
      await tester.pump(const Duration(milliseconds: 300));
      expect(store.preferredLanguageCode, 'ar');

      langPopup.onSelected?.call('en');
      await tester.pump(const Duration(milliseconds: 300));
      expect(store.preferredLanguageCode, 'en');

      await tester.tap(find.text('Start Business'));
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(AlertDialog), findsOneWidget);
      Navigator.of(tester.element(find.byType(AlertDialog))).pop();
      await tester.pump(const Duration(milliseconds: 450));

      await tester.tap(find.byTooltip('Logout'));
      await tester.pump(const Duration(milliseconds: 450));
      expect(store.isPersonalWorkspace, isFalse);
      expect(find.byType(PersonalWorkspaceShell), findsNothing);

      final reLoginOk = store.loginAsBoss(
        phoneOrName: '+15550100199',
        pin: '4829',
      );
      expect(reLoginOk, isTrue);
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(PersonalWorkspaceShell), findsOneWidget);
    },
  );
}
