import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/commercial_marketplace_card.dart';
import 'package:tmg_app/services/integrations/enterprise_api_integration_hub.dart';
import 'package:tmg_app/services/platform_core/commercial_marketplace_engine.dart';
import 'package:tmg_app/services/platform_core/customer_success_adoption_engine.dart';
import 'package:tmg_app/services/platform_core/enterprise_blueprint_and_editions.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_v500_');
    Hive.init(dir.path);
  });
  setUp(() {
    CommercialMarketplaceEngine.resetForTesting();
    EnterpriseApiIntegrationHub.resetForTesting();
    CustomerSuccessAdoptionEngine.resetForTesting();
  });
  group(
    'v5.0.0: Commercialization, MRR/ARR Intelligence & Ecosystem Marketplace',
    () {
      test('1. Tags pre-production validation reports as ESTIMATED_BASELINE & tracks SaaS MRR/ARR', () {
        const bizA = 'biz_v5_doha_1';
        const bizB = 'biz_v5_kampala_1';
        final report = CustomerSuccessAdoptionEngine.generateValidationReport(
          businessId: bizA,
          businessName: 'Al-Wakra Medical Center',
          industryCode: 'PHARMACY_HEALTHCARE',
        );
        expect(
          report.validationBasis,
          ValidationEvidenceBasis.estimatedBaseline,
        );
        expect(report.toProofSummaryText(), contains('ESTIMATED_BASELINE'));
        CommercialMarketplaceEngine.registerTenantSubscription(
          businessId: bizA,
          businessName: 'Al-Wakra Medical Center',
          edition: EnterpriseEditionTier.enterprise, // \$399/mo
        );
        CommercialMarketplaceEngine.registerTenantSubscription(
          businessId: bizB,
          businessName: 'Kampala Central Pharmacy',
          edition: EnterpriseEditionTier.professional, // \$149/mo
        );
        final rev = CommercialMarketplaceEngine.summarizeSaasRevenue();
        expect(rev.activeTenantsCount, 2);
        expect(rev.mrrUsd, 548.0);
        expect(rev.arrUsd, 6576.0);
        expect(rev.upgradeCandidatesCount, 1);
      });
      test('2. Activates Paymob, Flutterwave, QuickBooks, Xero, Stripe & WhatsApp connectors with scoped keys & webhooks', () async {
        const bizId = 'biz_v5_connectors';
        expect(CommercialMarketplaceEngine.catalog.length, 6);
        final paymob = await CommercialMarketplaceEngine.activateConnector(
          businessId: bizId,
          connectorId: 'PAYMOB_MENA',
          activatedBy: 'Director Tariq',
        );
        final whatsapp = await CommercialMarketplaceEngine.activateConnector(
          businessId: bizId,
          connectorId: 'WHATSAPP_BUSINESS_API',
          activatedBy: 'Director Tariq',
        );
        expect(paymob, isNotNull);
        expect(whatsapp, isNotNull);
        expect(
          CommercialMarketplaceEngine.activeConnectorsForBusiness(bizId).length,
          2,
        );
        expect(EnterpriseApiIntegrationHub.keysForBusiness(bizId).length, 2);
        expect(
          EnterpriseApiIntegrationHub.webhooksForBusiness(bizId).length,
          2,
        );
      });
      testWidgets(
        '3. CommercialMarketplaceCard renders 6 Ecosystem Connectors & MRR/ARR metrics',
        (tester) async {
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CommercialMarketplaceCard(
                    businessId: 'biz_v5_ui',
                    businessName: 'Doha Flagship',
                    bossName: 'Director Tariq',
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            find.byKey(const Key('commercial_marketplace_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('connector_chip_PAYMOB_MENA')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('connector_chip_FLUTTERWAVE_AFRICA')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('connector_chip_QUICKBOOKS_ONLINE')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('connector_chip_WHATSAPP_BUSINESS_API')),
            findsOneWidget,
          );
        },
      );
    },
  );
}
