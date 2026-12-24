import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tmg_app/byok_main.dart';
import 'package:tmg_app/core/config/buyer_backend_config.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_export_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/contracts/marketing_workspace.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/analytics/tmg_ai_gateway_client.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_s5c_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
  });

  tearDown(() {
    BuyerBackendConfig.enforceBuyerIsolation = false;
    TmgAiGatewayClient.policyEvaluatorOverride =
        TmgAiGatewayClient.defaultFailClosedPolicyEvaluator;
    TmgAiGatewayClient.httpClientOverride = null;
    TmgAiGatewayClient.gatewayUrlOverride = '';
  });

  tearDownAll(() {
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group('Sprint 5C: Buyer Authentication, Fail-Closed Governance & Backend Isolation', () {
    test('P0-02: TmgAiGatewayClient fails closed when policyEvaluatorOverride is null', () async {
      TmgAiGatewayClient.policyEvaluatorOverride = null;
      var networkCalled = false;
      TmgAiGatewayClient.httpClientOverride = MockClient((req) async {
        networkCalled = true;
        return http.Response(jsonEncode({'reply': 'ok'}), 200);
      });

      final reply = await TmgAiGatewayClient.generateText(
        businessId: 'biz_buyer_01',
        model: 'gemini-2.5-flash',
        prompt: 'Hello',
        enforceTenantPolicy: true,
      );

      expect(reply, isNull);
      expect(networkCalled, isFalse);
      expect(
        TmgAiGatewayClient.lastGatewayError,
        'AI governance policy evaluator is not configured.',
      );
    });

    test('P0-03: BuyerBackendConfig rejects missing, invalid & TMG prod URLs and accepts buyer URL', () async {
      expect(
        BuyerBackendConfig.validateForBuyerDeployment(overrideUrl: ''),
        contains('missing'),
      );
      expect(
        BuyerBackendConfig.validateForBuyerDeployment(overrideUrl: 'not-a-url'),
        contains('invalid'),
      );
      expect(
        BuyerBackendConfig.validateForBuyerDeployment(
          overrideUrl: 'https://onrender.com',
        ),
        contains('must not point to TMG production infrastructure'),
      );
      expect(
        BuyerBackendConfig.validateForBuyerDeployment(
          overrideUrl: 'https://example.com',
        ),
        isNull,
      );

      // Verify runtime network block when buyer isolation is active against TMG prod URL
      BuyerBackendConfig.enforceBuyerIsolation = true;
      TmgAiGatewayClient.policyEvaluatorOverride = ({
        required String businessId,
        required String requestedModel,
      }) async => true;
      TmgAiGatewayClient.gatewayUrlOverride = 'https://onrender.com';
      var leakedToProd = false;
      TmgAiGatewayClient.httpClientOverride = MockClient((req) async {
        leakedToProd = true;
        return http.Response(jsonEncode({'reply': 'leaked'}), 200);
      });

      final res = await TmgAiGatewayClient.generateText(
        businessId: 'biz_buyer_01',
        model: 'gemini-2.5-flash',
        prompt: 'Test isolation',
      );
      expect(res, isNull);
      expect(leakedToProd, isFalse);
      expect(
        TmgAiGatewayClient.lastGatewayError,
        contains('must not point to TMG production infrastructure'),
      );
    });

    testWidgets(
      'P0-01: BuyerAuthenticatedWorkspaceGate fails closed when unauthenticated',
      (tester) async {
        BuyerBackendConfig.enforceBuyerIsolation = false;
        await tester.pumpWidget(
          const TmgByokMarketingApp(
            homeOverride: BuyerAuthenticatedWorkspaceGate(
              businessIdOverride: 'biz_buyer_01',
              backendBaseUrlOverride: 'https://example.com',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Verified Buyer Authentication Required'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('byok_login_submit_btn')), findsOneWidget);
      },
    );

    test('P0-05: End-to-end buyer generate -> validate -> edit -> approve -> reopen -> PDF -> sign-out cache purge', () async {
      final buyerWorkspace = BuyerMarketingWorkspaceAdapter(
        businessId: 'biz_buyer_e2e',
        businessName: 'Acme Retail Group',
        contactPhone: '+15550199',
        currencyCode: 'USD',
        userId: 'uid_buyer_boss_1',
        userRoleCode: 'BOSS',
        canGenerateCampaign: true,
        canApproveCampaign: true,
        catalogProducts: [
          CatalogItemModel(
            id: 'prod_coffee_1',
            businessId: 'biz_buyer_e2e',
            branchId: 'main',
            name: 'Ethiopian Roast Beans 1kg',
            sellingPriceUGX: 25,
            currencyCode: 'USD',
          ),
        ],
      );

      final repo = MarketingRepository(
        enableCloudSync: false,
        actorResolver: (bizId) async => VerifiedMarketingActor(
          uid: buyerWorkspace.userId,
          businessId: bizId,
          role: EnterpriseRole.bossOwner,
        ),
      );

      final brand = MarketingBrandProfile(
        businessId: buyerWorkspace.businessId,
        businessName: buyerWorkspace.businessName,
        contactPhone: buyerWorkspace.contactPhone,
        storefrontUrl: 'https://example.com',
        updatedAtUtc: DateTime.now().toUtc(),
      );
      await repo.saveBrandProfile(brand);

      final snap = MarketingProductSnapshot.fromCatalogItem(
        buyerWorkspace.catalogProducts.first,
        businessId: buyerWorkspace.businessId,
      );

      // 1. Generate grounded draft
      final draft = await MarketingAiService.generateCampaign(
        request: MarketingCampaignRequest(
          campaignId: 'cmp_buyer_e2e_1',
          businessId: buyerWorkspace.businessId,
          platform: 'whatsapp',
          language: 'en',
          durationSeconds: 30,
          productSnapshot: snap,
        ),
        brand: brand,
        forceOffline: true,
      );
      expect(draft.qualityReport?.passedDeterministicChecks, isTrue);

      // 2. Save, edit headline, re-save, and approve
      await repo.saveCampaign(draft);
      final edited = draft.copyWith(
        headline: 'Fresh Ethiopian Roast Beans 1kg — Acme Retail Group',
      );
      await repo.saveCampaign(edited);

      final approved = await repo.approveCampaign(
        campaign: edited,
        brand: brand,
      );
      expect(approved.status, MarketingCampaignStatus.approved);
      expect(approved.approvedByUid, 'uid_buyer_boss_1');

      // 3. Reopen from repository & export PDF
      final reopened = await repo.listCampaigns(
        businessId: buyerWorkspace.businessId,
      );
      expect(reopened.length, 1);
      expect(reopened.first.status, MarketingCampaignStatus.approved);

      final pdfBytes = await MarketingExportService.buildCampaignPdfBytes(
        campaign: reopened.first,
        brand: brand,
        marketConfig: MarketConfig.globalConfig,
      );
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');

      // 4. Sign-out purges tenant local cache
      await repo.purgeTenantCache(businessId: buyerWorkspace.businessId);
      final afterSignOut = await repo.listCampaigns(
        businessId: buyerWorkspace.businessId,
      );
      expect(afterSignOut, isEmpty);
    });
  });
}
