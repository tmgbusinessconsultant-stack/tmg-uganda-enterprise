import 'package:tmg_app/services/intelligence/unified_dataset.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/governance/tenant_data_context.dart';
import 'package:tmg_app/services/graph/business_graph_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/power_bi_chart.dart';

void main() {
  test(
    'Phase 18 Gate 1: BusinessGraphEngine blocks cross-tenant datasets',
    () {
      final store = TmgStore();
      store.registerNewClient(
        businessName: 'Doha Apex Retail',
        bossName: 'Khalid Al-Mansoori',
        bossPin: '8492',
        phone: '+97470454450',
        type: BusinessType.retail,
        planName: 'Enterprise Plan',
        feeUGX: 0,
        currencyCode: 'QAR',
        branchName: 'Doha HQ',
        openTime: '08:00',
        closeTime: '22:00',
      managerPin: '6193'
      );
      final biz = store.activeBusiness;
      final tenant = TenantDataContext(
        businessId: biz.id,
        workspaceId: biz.id,
        branchScope: 'ALL',
        countryCode: 'QA',
        currencyCode: 'QAR',
        actorRole: 'BOSS',
        featureFlags: IntelligenceFeatureFlags.forPlan(biz.planName),
      );
      final foreignTenant = TenantDataContext(
        businessId: 'biz_foreign_tenant',
        workspaceId: 'biz_foreign_tenant',
        branchScope: 'ALL',
        countryCode: 'QA',
        currencyCode: 'QAR',
        actorRole: 'BOSS',
        featureFlags: IntelligenceFeatureFlags.forPlan(biz.planName),
      );
      final foreignDataset = UnifiedDataset.empty(
        tenant: foreignTenant,
        sourceName: 'Leaked Competitor Sheet.xlsx',
        format: IngestedSourceFormat.xlsx,
      );

      expect(
        () => BusinessGraphEngine.buildGraph(
          tenant: tenant,
          business: biz,
          internalRecords: const [],
          internalItems: const [],
          internalReceipts: const [],
          externalDatasets: [foreignDataset],
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  testWidgets(
    'Phase 18 Gate 2: PowerBiSuite enforces RBAC lock for WORKER and unlocks Executive BI for BOSS',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = TmgStore();
      store.registerNewClient(
        businessName: 'Doha Apex Retail',
        bossName: 'Khalid Al-Mansoori',
        bossPin: '8492',
        phone: '+97470454450',
        type: BusinessType.retail,
        planName: 'Enterprise Plan',
        feeUGX: 0,
        currencyCode: 'QAR',
        branchName: 'Doha HQ',
        openTime: '08:00',
        closeTime: '22:00',
      managerPin: '6193'
      );

      // 1. WORKER role cannot access CEO Cockpit or Data Fabric
      store.currentUserRole = 'WORKER';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PowerBiSuite(store: store),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Executive BI & Exports require Boss or Supervisor access'),
        findsOneWidget,
      );
      expect(find.text('CEO Cockpit & Simulator'), findsNothing);

      // 2. BOSS role unlocks CEO Cockpit & Data Fabric
      store.currentUserRole = 'BOSS';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PowerBiSuite(store: store, key: UniqueKey()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Executive BI & Exports require Boss or Supervisor access'),
        findsNothing,
      );
      expect(find.text('CEO Cockpit & Simulator'), findsOneWidget);
    },
  );
}