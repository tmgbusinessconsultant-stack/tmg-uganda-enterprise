import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_architecture_console_card.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/assets/enterprise_asset_lifecycle_engine.dart';
import 'package:tmg_app/services/crm/enterprise_crm_pipeline_engine.dart';
import 'package:tmg_app/services/platform_core/enterprise_architecture_core.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_v400_');
    Hive.init(dir.path);
  });
  setUp(() {
    CentralOrganizationSettingsStore.resetForTesting();
    GlobalEntityRegistry.resetForTesting();
    EnterpriseEventBus.resetForTesting();
    EnterpriseMetadataRegistry.resetForTesting();
    EnterpriseCrmPipelineEngine.resetForTesting();
    EnterpriseAssetLifecycleEngine.resetForTesting();
  });
  group('v4.0.0: Enterprise Architecture Consolidation Release', () {
    test('1. Enforces One-Domain-One-Owner Capability Registry, Canonical BusinessModel & Global Entity IDs', () {
      final bm = BusinessModel(
        id: 'biz_v4_1',
        businessName: 'TMG Qatar Holding',
        legalBusinessName: 'TMG Qatar Holding W.L.L.',
        bossName: 'Director Tariq',
        phone: '+97455112233',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        currencyCode: 'QAR',
        defaultLanguage: 'ar',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: const [],
      );
      expect(bm.displayName, 'TMG Qatar Holding');
      expect(bm.legalName, 'TMG Qatar Holding W.L.L.');
      expect(bm.primaryCurrency, 'QAR');
      expect(bm.language, 'ar');
      // Verify every domain has a unique single owner
      final domainCodes = PlatformCapabilityRegistry.capabilities
          .map((c) => c.domainCode)
          .toSet();
      expect(
        domainCodes.length,
        PlatformCapabilityRegistry.capabilities.length,
      );
      expect(
        PlatformCapabilityRegistry.ownerForDomain('ACCOUNTING_GL')!
            .ownerEngineName,
        'EnterpriseAccountingEngine',
      );
      final e1 = GlobalEntityRegistry.register(
        businessId: bm.id,
        prefix: 'AST',
        sourceLocalId: 'AST-99',
        title: 'Doha Chiller #1',
        domain: 'Assets',
      );
      expect(e1.canonicalId, 'AST-0001');
    });
    test('2. Enterprise Event Bus, Extensible Metadata Registry & Cross-Module Global Search (Ctrl+K)', () async {
      const bizId = 'biz_v4_search';
      int receivedEvents = 0;
      EnterpriseEventBus.subscribe(EnterpriseEventType.leadWon, (event) {
        receivedEvents++;
      });
      await EnterpriseEventBus.publish(
        EnterpriseDomainEvent(
          eventType: EnterpriseEventType.leadWon,
          businessId: bizId,
          actorName: 'Sales Lead',
          payload: const {'dealValue': 50000},
        ),
      );
      expect(receivedEvents, 1);
      EnterpriseMetadataRegistry.registerCustomValue(
        businessId: bizId,
        taxonomyKey: 'ASSET_TYPES',
        value: 'Solar Microgrid',
      );
      expect(
        EnterpriseMetadataRegistry.valuesFor(bizId, 'ASSET_TYPES'),
        contains('Solar Microgrid'),
      );
      await EnterpriseCrmPipelineEngine.createLead(
        businessId: bizId,
        leadName: 'Sheikh Omar',
        companyName: 'Lusail Marina Hotel',
        dealValue: 65000,
        currencyCode: 'QAR',
        ownerName: 'Director Tariq',
      );
      await EnterpriseAssetLifecycleEngine.registerAsset(
        businessId: bizId,
        assetTag: 'SOL-01',
        name: 'Lusail Solar Inverter',
        category: 'Solar Microgrid',
        purchaseCost: 30000,
        warrantyExpiryUtc: DateTime.now().toUtc().add(
          const Duration(days: 365),
        ),
        nextMaintenanceUtc: DateTime.now().toUtc().add(
          const Duration(days: 90),
        ),
        registeredBy: 'Director Tariq',
        postCapitalizationToGl: false,
      );
      final hits = EnterpriseGlobalSearchEngine.search(
        businessId: bizId,
        query: 'Lusail',
      );
      expect(
        hits.length,
        2,
      ); // Matches both CRM deal and Fixed Asset in one search
      expect(
        EnterpriseObservabilityEngine.inspect(bizId).overallSystemStatus,
        contains('HEALTHY'),
      );
    });
    testWidgets(
      '3. EnterpriseArchitectureConsoleCard renders Ctrl+K Global Search & Platform Telemetry',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseArchitectureConsoleCard(
                  businessId: 'biz_v4_ui',
                  businessName: 'TMG Doha Enterprise',
                  bossName: 'Director Tariq',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('enterprise_architecture_console_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('enterprise_global_search_input')),
          findsOneWidget,
        );
        expect(find.textContaining('HEALTHY'), findsOneWidget);
      },
    );
  });
}
