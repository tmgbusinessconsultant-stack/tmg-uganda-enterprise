import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_api_integration_hub_card.dart';
import 'package:tmg_app/services/integrations/enterprise_api_integration_hub.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p115_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseApiIntegrationHub.resetForTesting();
  });
  group(
    'Phase 11.5 (v3.85.0): REST API Gateway, HMAC Webhooks & Object Registry',
    () {
      test(
        '1. Issues scoped API keys, enforces scopes, rate limits & revocation',
        () async {
          const bizId = 'biz_phase115_api';
          final (
            keyRec,
            rawKey,
          ) = await EnterpriseApiIntegrationHub.issueApiKey(
            businessId: bizId,
            label: 'Bank Reconciliation Service',
            scopes: const {ApiScope.readAccounting},
            rateLimitPerMinute: 2,
            issuedBy: 'Director Tariq',
          );
          expect(rawKey, startsWith('tmg_live_'));
          expect(
            EnterpriseApiIntegrationHub.authorizeApiRequest(
              businessId: bizId,
              rawApiKey: rawKey,
              requiredScope: ApiScope.readAccounting,
            ),
            isTrue,
          );
          // Wrong scope denied
          expect(
            EnterpriseApiIntegrationHub.authorizeApiRequest(
              businessId: bizId,
              rawApiKey: rawKey,
              requiredScope: ApiScope.writePos,
            ),
            isFalse,
          );
          // 2nd allowed request hits rate limit (2/min)
          expect(
            EnterpriseApiIntegrationHub.authorizeApiRequest(
              businessId: bizId,
              rawApiKey: rawKey,
              requiredScope: ApiScope.readAccounting,
            ),
            isTrue,
          );
          expect(
            EnterpriseApiIntegrationHub.authorizeApiRequest(
              businessId: bizId,
              rawApiKey: rawKey,
              requiredScope: ApiScope.readAccounting,
            ),
            isFalse,
          );
          await EnterpriseApiIntegrationHub.revokeApiKey(
            businessId: bizId,
            keyId: keyRec.keyId,
            revokedBy: 'Director Tariq',
          );
          expect(keyRec.revoked, isTrue);
        },
      );
      test('2. Registers outbound webhooks, signs payloads with HMAC-SHA256 & exposes Object Registry', () async {
        const bizId = 'biz_phase115_wh';
        expect(EnterpriseApiIntegrationHub.objectRegistry.length, 6);
        final wh = await EnterpriseApiIntegrationHub.registerWebhook(
          businessId: bizId,
          targetName: 'External ERP',
          endpointUrl: 'example.com',
          subscribedEvents: const {'crm.deal_won'},
          registeredBy: 'System Admin',
        );
        final logs = await EnterpriseApiIntegrationHub.dispatchEvent(
          businessId: bizId,
          eventType: 'crm.deal_won',
          payload: const {'dealId': 'CRM-1', 'value': 25000},
        );
        expect(logs.length, 1);
        expect(logs.first.hmacSignature256.length, 64);
        expect(wh.signingSecret, startsWith('whsec_'));
      });
      testWidgets(
        '3. EnterpriseApiIntegrationHubCard renders API Key & HMAC Webhook controls',
        (tester) async {
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: EnterpriseApiIntegrationHubCard(
                    businessId: 'biz_phase115_ui',
                    bossName: 'Boss Tariq',
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            find.byKey(const Key('enterprise_api_integration_hub_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('issue_erp_api_key_btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('register_and_test_webhook_btn')),
            findsOneWidget,
          );
          expect(find.textContaining('DEMO / NOT CONNECTED'), findsOneWidget);
        },
      );
    },
  );
}
