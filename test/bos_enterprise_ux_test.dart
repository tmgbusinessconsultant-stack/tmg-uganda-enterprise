import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/utils/id_generator.dart';
import 'package:tmg_app/features/enterprise/bos_enterprise_workspace_screen.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/analytics/performance_inspector_engine.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  group('BOS Workspace UX, Deep-Link Routing & IdGenerator (v3.23)', () {
    setUpAll(() {
      final dir = Directory.systemTemp.createTempSync('tmg_bos_ux_test_');
      Hive.init(dir.path);
    });
    setUp(() {
      ProcurementEngine.clearForTest();
      AssetMaintenanceEngine.clearForTest();
      CrmPipelineEngine.clearForTest();
      ApprovalWorkflowEngine.clearForTest();
    });
    test('1. IdGenerator produces strictly unique monotonic IDs across rapid calls', () {
      final ids = List.generate(50, (_) => IdGenerator.next('CRM')).toSet();
      expect(ids.length, equals(50));
      expect(ids.first, startsWith('CRM-'));
    });
    test('2. PerformanceInspectorEngine attaches exact BosEnterpriseTab deep-links & prefill payloads', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;
      store.addCatalogItem(
        CatalogItemModel(
          id: 'item_roof_dl',
          businessId: biz.id,
          branchId: branchId,
          name: 'Roofing Sheets Gauge 28',
          category: 'Hardware',
          costPriceUGX: 32000,
          sellingPriceUGX: 38000,
          stockQty: 2,
          reorderLevel: 20,
          trackStock: true,
        ),
      );
      final gen = AssetMaintenanceEngine.registerAsset(
        store: store,
        branchId: branchId,
        name: 'Perkins Generator #2',
        category: AssetCategory.generator,
        purchaseCost: 15000000,
      );
      AssetMaintenanceEngine.openMaintenanceTicket(
        store: store,
        assetId: gen.id,
        issueDescription: 'Oil pressure warning',
      );
      final lead = CrmPipelineEngine.createLead(
        store: store,
        branchId: branchId,
        contactName: 'Kira Estates Ltd',
        phone: '0772123456',
        estimatedValue: 3500000,
      );
      ApprovalWorkflowEngine.submitApprovalRequest(
        store: store,
        branchId: branchId,
        domain: ApprovalDomain.expense,
        title: 'Bulk Fuel Refill',
        amount: 900000,
      );
      final verdicts = PerformanceInspectorEngine.inspect(store);
      final stockVerdict = verdicts.firstWhere(
        (v) => v.deepLinkTab == BosEnterpriseTab.procurement,
      );
      expect(
        stockVerdict.deepLinkPrimaryLabel,
        equals('Create Purchase Order'),
      );
      expect(stockVerdict.prefillItemName, equals('Roofing Sheets Gauge 28'));
      final assetVerdict = verdicts.firstWhere(
        (v) => v.deepLinkTab == BosEnterpriseTab.assets,
      );
      expect(assetVerdict.deepLinkPrimaryLabel, equals('Schedule Maintenance'));
      expect(assetVerdict.prefillAssetId, equals(gen.id));
      final crmVerdict = verdicts.firstWhere(
        (v) => v.deepLinkTab == BosEnterpriseTab.crm,
      );
      expect(crmVerdict.deepLinkPrimaryLabel, equals('Follow Up Lead'));
      expect(crmVerdict.prefillLeadId, equals(lead.id));
      final aprVerdict = verdicts.firstWhere(
        (v) => v.deepLinkTab == BosEnterpriseTab.approvals,
      );
      expect(aprVerdict.deepLinkPrimaryLabel, equals('Review Now'));
    });
    testWidgets(
      '3. BosEnterpriseWorkspaceScreen deep-links directly into Procurement & pre-fills Purchase Request dialog',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(
            home: BosEnterpriseWorkspaceScreen(
              store: store,
              branchId: 'ALL',
              initialTab: BosEnterpriseTab.procurement,
              prefillItemName: 'Roofing Sheets Gauge 28',
              prefillQty: 40,
              prefillUnitCost: 32000,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('New Purchase Request'), findsWidgets);
        expect(find.text('Roofing Sheets Gauge 28'), findsOneWidget);
        expect(find.text('40'), findsOneWidget);
      },
    );
  });
}
