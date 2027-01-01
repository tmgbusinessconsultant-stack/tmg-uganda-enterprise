import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/multi_branch_command_center_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/analytics/multi_branch_command_engine.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  group('v3.30 Multi-Branch Enterprise Command Center & Stock Transfers', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v330_branch_');
      Hive.init(dir.path);
      await EnterprisePersistenceService.initializeAndHydrate();
    });

    setUp(() async {
      await EnterprisePersistenceService.clearAllBoxesForTest();
      await MultiBranchCommandEngine.clearTransfersForTest();
      ProcurementEngine.clearForTest();
      AssetMaintenanceEngine.clearForTest();
      CrmPipelineEngine.clearForTest();
      ApprovalWorkflowEngine.clearForTest();
    });

    test('1. Builds ranked Branch Health Matrix & executes validated inter-branch stock transfer', () async {
      expect(
        BosGovernanceGuard.pillarForRoute('multi_branch_command'),
        equals(BosModule.staff),
      );

      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.currentUserRole = 'BOSS';
      final biz = store.activeBusiness;
      final br1 = biz.branches.first;
      final br2 = BranchModel(
        id: 'br_lusail_02',
        name: 'Lusail Marina Branch',
        openTime: '08:00',
        closeTime: '22:00',
        workers: const [],
      );
      biz.branches.add(br2);

      // Add healthy stock to Branch 1 and a breakdown asset to Branch 2
      store.addCatalogItem(
        CatalogItemModel(
          id: 'item_cable_01',
          businessId: biz.id,
          branchId: br1.id,
          name: 'Armored Copper Cable 16mm',
          category: 'Electrical',
          costPriceUGX: 45000,
          sellingPriceUGX: 55000,
          stockQty: 30,
          reorderLevel: 5,
          trackStock: true,
        ),
      );
      final gen = AssetMaintenanceEngine.registerAsset(
        store: store,
        branchId: br2.id,
        name: 'Backup Diesel Generator',
        category: AssetCategory.generator,
        purchaseCost: 14000000,
      );
      AssetMaintenanceEngine.openMaintenanceTicket(
        store: store,
        assetId: gen.id,
        issueDescription: 'Coolant sensor fault',
      );

      final matrix = MultiBranchCommandEngine.buildBranchMatrix(store);
      expect(matrix.length, equals(2));
      expect(matrix.map((b) => b.branchId), containsAll([br1.id, br2.id]));
      expect(
        matrix.first.healthScore,
        greaterThanOrEqualTo(matrix.last.healthScore),
      );

      // Transfer 12 units from Branch 1 -> Branch 2
      final err = await MultiBranchCommandEngine.transferStockBetweenBranches(
        store: store,
        fromBranchId: br1.id,
        toBranchId: br2.id,
        sourceItemId: 'item_cable_01',
        quantity: 12,
      );
      expect(err, isNull);

      final srcAfter = store.allCatalogItems.firstWhere(
        (i) => i.id == 'item_cable_01',
      );
      expect(srcAfter.stockQty, equals(18));

      final dstAfter = store.allCatalogItems.firstWhere(
        (i) => i.branchId == br2.id && i.name == 'Armored Copper Cable 16mm',
      );
      expect(dstAfter.stockQty, equals(12));
      expect(
        MultiBranchCommandEngine.transfersForBusiness(biz.id).length,
        equals(1),
      );
    });

    testWidgets(
      '2. MultiBranchCommandCenterScreen renders Leaderboard, Health Scores & Stock Transfer button',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.enterDemoWorkspace(role: 'BOSS');

        await tester.pumpWidget(
          MaterialApp(home: MultiBranchCommandCenterScreen(store: store)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Multi-Branch Command Center'), findsOneWidget);
        expect(find.text('BRANCH HEALTH MATRIX & LEADERBOARD'), findsOneWidget);
        expect(find.text('Inter-Branch Stock Transfer'), findsOneWidget);
      },
    );
  });
}
