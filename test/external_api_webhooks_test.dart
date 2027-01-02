import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/external_api_webhooks_screen.dart';
import 'package:tmg_app/services/integrations/external_api_webhook_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';

void main() {
  group('v3.36 External API Gateway & HMAC-SHA256 Webhooks', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v336_api_');
      Hive.init(dir.path);
      await EnterprisePersistenceService.initializeAndHydrate();
    });
    setUp(() async {
      await EnterprisePersistenceService.clearAllBoxesForTest();
      ExternalApiWebhookEngine.clearForTest();
    });
    test('1. Issues scoped API keys, registers webhooks, and emits HMAC-SHA256 signed events', () async {
      expect(
        BosGovernanceGuard.pillarForRoute('external_api_webhooks'),
        equals(BosModule.settings),
      );
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final bizId = store.activeBusiness.id;
      final key = await ExternalApiWebhookEngine.issueApiKey(
        store: store,
        label: 'SAP S/4HANA Connector',
      );
      expect(key.isActive, isTrue);
      expect(key.maskedKey, contains('••••'));
      final ep = await ExternalApiWebhookEngine.registerWebhook(
        store: store,
        targetName: 'QuickBooks Online Sync',
        endpointUrl: 'example.com',
      );
      expect(ep.isActive, isTrue);
      final attempts = await ExternalApiWebhookEngine.emitEvent(
        store: store,
        topic: WebhookEventTopic.saleCompleted,
        data: {'receiptId': 'REC-901', 'amount': 450000},
      );
      expect(attempts.length, equals(1));
      expect(attempts.first.httpStatus, equals(200));
      expect(attempts.first.signatureHex.length, equals(64));
      ExternalApiWebhookEngine.revokeApiKey(key.id);
      expect(
        ExternalApiWebhookEngine.keysForBusiness(bizId).first.isActive,
        isFalse,
      );
    });
    testWidgets(
      '2. ExternalApiWebhooksScreen renders API key & webhook registration controls',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(home: ExternalApiWebhooksScreen(store: store)),
        );
        await tester.pumpAndSettle();
        expect(find.text('External API & Webhooks'), findsOneWidget);
        expect(find.text('Generate Scoped API Key'), findsOneWidget);
        expect(find.text('Register Webhook'), findsOneWidget);
        expect(find.text('Simulate Signed Test Event'), findsOneWidget);
        expect(find.text('DEMO / NOT CONNECTED'), findsOneWidget);
      },
    );
  });
}
