import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/supplier_model.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/firebase/enterprise_cloud_sync_service.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  group('v3.27 Multi-Device Enterprise Cloud Sync Queue & Merge', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v327_sync_');
      Hive.init(dir.path);
      await EnterprisePersistenceService.initializeAndHydrate();
    });
    setUp(() async {
      await EnterprisePersistenceService.clearAllBoxesForTest();
      ProcurementEngine.clearForTest();
      AssetMaintenanceEngine.clearForTest();
      CrmPipelineEngine.clearForTest();
      ApprovalWorkflowEngine.clearForTest();
    });
    test('1. Offline mutations enqueue into enterprise_sync_queue and safely defer when offline', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;
      store.allSuppliers.add(
        SupplierModel(
          id: 'sup_sync_01',
          businessId: biz.id,
          name: 'Nile Hardware Wholesale',
          phone: '+256772333444',
        ),
      );
      ProcurementEngine.createPurchaseRequest(
        store: store,
        branchId: branchId,
        supplierId: 'sup_sync_01',
        items: const [
          OrderItem(name: 'Cement 50kg', qty: 25, expectedPrice: 30000),
        ],
      );
      CrmPipelineEngine.createLead(
        store: store,
        branchId: branchId,
        contactName: 'Bugolobi Plaza Ltd',
        phone: '0701999111',
        estimatedValue: 5400000,
      );
      expect(
        EnterpriseCloudSyncService.pendingCountForBusiness(biz.id),
        equals(2),
      );
      final report = await EnterpriseCloudSyncService.pushPendingForBusiness(
        businessId: biz.id,
        actorName: biz.bossName,
      );
      expect(report.syncedToCloud, isFalse);
      expect(report.remainingQueued, equals(2));
    });
    test('2. Multi-Device Merge imports Device B Procurement, Assets, Maintenance, CRM & Approvals into Hive', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;
      final remotePr = ProcurementRequisition(
        id: 'PR-REMOTE-001',
        businessId: biz.id,
        branchId: branchId,
        requestedBy: 'Manager Tablet',
        supplierId: 'sup_rem_01',
        supplierName: 'Roofings Uganda',
        currencyCode: biz.currencyCode,
        items: const [
          OrderItem(name: 'Iron Sheets 3m', qty: 40, expectedPrice: 35000),
        ],
        stage: ProcurementStage.poIssued,
        linkedOrderId: 'PO-REMOTE-001',
      );
      final remoteAsset = EnterpriseAsset(
        id: 'ast_remote_01',
        assetCode: 'AST-009',
        businessId: biz.id,
        branchId: branchId,
        name: 'Caterpillar Generator #3',
        category: AssetCategory.generator,
        purchaseCost: 22000000,
      );
      final remoteTicket = MaintenanceTicket(
        id: 'MNT-REMOTE-001',
        businessId: biz.id,
        branchId: branchId,
        assetId: remoteAsset.id,
        assetName: remoteAsset.name,
        issueDescription: 'Coolant flush from field technician',
      );
      final remoteLead = CrmOpportunity(
        id: 'CRM-REMOTE-001',
        businessId: biz.id,
        branchId: branchId,
        contactName: 'Ntinda Apartments Project',
        phone: '0772444555',
        estimatedValue: 11000000,
        stage: CrmLeadStage.quoteSent,
      );
      final remoteApr = GovernanceApprovalRequest(
        id: 'APR-REMOTE-001',
        businessId: biz.id,
        branchId: branchId,
        domain: ApprovalDomain.purchaseOrder,
        title: 'PO-REMOTE-001 Sign-Off',
        amount: 1400000,
        currencyCode: biz.currencyCode,
        requestedBy: 'Manager Tablet',
        requiredRole: 'BOSS',
      );
      final merged = EnterpriseCloudSyncService.mergeRemoteEnterpriseSnapshot(
        businessId: biz.id,
        procurement: [remotePr.toMap()],
        assets: [remoteAsset.toMap()],
        maintenance: [remoteTicket.toMap()],
        crm: [remoteLead.toMap()],
        approvals: [remoteApr.toMap()],
      );
      expect(merged, equals(5));
      ProcurementEngine.clearForTest();
      AssetMaintenanceEngine.clearForTest();
      CrmPipelineEngine.clearForTest();
      ApprovalWorkflowEngine.clearForTest();
      await EnterprisePersistenceService.initializeAndHydrate();
      expect(
        ProcurementEngine.requisitionsForBusiness(biz.id).first.id,
        equals('PR-REMOTE-001'),
      );
      expect(
        AssetMaintenanceEngine.assetsForBusiness(biz.id).first.id,
        equals('ast_remote_01'),
      );
      expect(
        AssetMaintenanceEngine.ticketsForBusiness(biz.id).first.id,
        equals('MNT-REMOTE-001'),
      );
      expect(
        CrmPipelineEngine.opportunitiesForBusiness(biz.id).first.id,
        equals('CRM-REMOTE-001'),
      );
      expect(
        ApprovalWorkflowEngine.requestsForBusiness(biz.id).first.id,
        equals('APR-REMOTE-001'),
      );
    });
    test('3. v3.31 Realtime Sync Pipeline auto-merges incoming domain batch, persists to Hive, notifies UI & logs audit', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;
      bool uiNotified = false;
      EnterpriseRealtimeSyncEvent? receivedEvent;
      final sub = EnterpriseCloudSyncService.realtimeUpdatesStream.listen((
        evt,
      ) {
        receivedEvent = evt;
      });
      await EnterpriseCloudSyncService.startRealtimeListeners(
        businessId: biz.id,
        onMerged: () => uiNotified = true,
      );
      expect(EnterpriseCloudSyncService.listeningBusinessId, equals(biz.id));
      final incomingPo = ProcurementRequisition(
        id: 'PR-LIVE-888',
        businessId: biz.id,
        branchId: branchId,
        requestedBy: 'Branch B Cashier',
        supplierId: 'sup_live_01',
        supplierName: 'Kikuubo Bulk Distributors',
        currencyCode: biz.currencyCode,
        items: const [
          OrderItem(name: 'Cooking Oil 20L', qty: 12, expectedPrice: 98000),
        ],
        stage: ProcurementStage.poIssued,
        linkedOrderId: 'PO-LIVE-888',
      );
      final merged =
          EnterpriseCloudSyncService.processIncomingRealtimeDomainBatch(
            businessId: biz.id,
            domain: 'procurement',
            records: [incomingPo.toMap()],
            onMerged: () => uiNotified = true,
          );
      await Future.delayed(const Duration(milliseconds: 20));
      expect(merged, equals(1));
      expect(uiNotified, isTrue);
      expect(receivedEvent, isNotNull);
      expect(receivedEvent!.domain, equals('procurement'));
      expect(EnterpriseCloudSyncService.realtimeMergeEventsCount, equals(1));
      expect(
        EnterpriseCloudSyncService.pendingCountForBusiness(biz.id),
        equals(0),
      );
      expect(
        ProcurementEngine.requisitionsForBusiness(biz.id).first.linkedOrderId,
        equals('PO-LIVE-888'),
      );
      await sub.cancel();
      await EnterpriseCloudSyncService.stopRealtimeListeners();
      expect(EnterpriseCloudSyncService.activeListenerCount, equals(0));
    });
  });
}
