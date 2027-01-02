import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/supplier_model.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/backup/backup_service.dart';
import 'package:tmg_app/services/backup/restore_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  group('v3.24 Enterprise Hive Persistence & Cold-Restart Recovery', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v324_persist_');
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
    test('1. Procurement PR/PO, Assets & Maintenance, CRM Leads & Governance Approvals survive cold restart', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;
      store.allSuppliers.add(
        SupplierModel(
          id: 'sup_persist_01',
          businessId: biz.id,
          name: 'Kampala Steel & Roofings',
          phone: '+256772101010',
        ),
      );
      final pr = ProcurementEngine.createPurchaseRequest(
        store: store,
        branchId: branchId,
        supplierId: 'sup_persist_01',
        items: const [
          OrderItem(
            name: 'Steel Bars 12mm',
            qty: 30,
            unit: 'pcs',
            expectedPrice: 42000,
          ),
        ],
      );
      ProcurementEngine.approveRequisition(store: store, requisitionId: pr.id);
      final po = ProcurementEngine.issuePurchaseOrder(
        store: store,
        requisitionId: pr.id,
      );
      expect(po, isNotNull);
      final asset = AssetMaintenanceEngine.registerAsset(
        store: store,
        branchId: branchId,
        name: 'Isuzu Elf Delivery Truck',
        category: AssetCategory.vehicle,
        serialOrPlate: 'UBF 412K',
        purchaseCost: 48000000,
      );
      final ticket = AssetMaintenanceEngine.openMaintenanceTicket(
        store: store,
        assetId: asset.id,
        issueDescription: 'Brake pads & engine oil service',
      );
      expect(ticket, isNotNull);
      final lead = CrmPipelineEngine.createLead(
        store: store,
        branchId: branchId,
        contactName: 'Jinja Builders Co.',
        phone: '0772654321',
        estimatedValue: 7200000,
      );
      CrmPipelineEngine.advanceStage(
        store: store,
        opportunityId: lead.id,
        nextStage: CrmLeadStage.quoteSent,
      );
      final apr = ApprovalWorkflowEngine.submitApprovalRequest(
        store: store,
        branchId: branchId,
        domain: ApprovalDomain.expense,
        title: 'Warehouse Solar Inverter Upgrade',
        amount: 2400000,
      );
      ProcurementEngine.clearForTest();
      AssetMaintenanceEngine.clearForTest();
      CrmPipelineEngine.clearForTest();
      ApprovalWorkflowEngine.clearForTest();
      expect(ProcurementEngine.requisitionsForBusiness(biz.id), isEmpty);
      expect(AssetMaintenanceEngine.assetsForBusiness(biz.id), isEmpty);
      expect(AssetMaintenanceEngine.ticketsForBusiness(biz.id), isEmpty);
      expect(CrmPipelineEngine.opportunitiesForBusiness(biz.id), isEmpty);
      expect(ApprovalWorkflowEngine.requestsForBusiness(biz.id), isEmpty);
      await EnterprisePersistenceService.initializeAndHydrate();
      final restoredPrs = ProcurementEngine.requisitionsForBusiness(biz.id);
      expect(restoredPrs.length, equals(1));
      expect(restoredPrs.first.id, equals(pr.id));
      expect(restoredPrs.first.linkedOrderId, equals(po!.id));
      expect(restoredPrs.first.stage, equals(ProcurementStage.poIssued));
      final restoredAssets = AssetMaintenanceEngine.assetsForBusiness(biz.id);
      expect(restoredAssets.length, equals(1));
      expect(restoredAssets.first.name, equals('Isuzu Elf Delivery Truck'));
      expect(
        restoredAssets.first.status,
        equals(AssetOperationalStatus.underMaintenance),
      );
      final restoredTickets = AssetMaintenanceEngine.ticketsForBusiness(biz.id);
      expect(restoredTickets.length, equals(1));
      expect(restoredTickets.first.id, equals(ticket!.id));
      final restoredLeads = CrmPipelineEngine.opportunitiesForBusiness(biz.id);
      expect(restoredLeads.length, equals(1));
      expect(restoredLeads.first.contactName, equals('Jinja Builders Co.'));
      expect(restoredLeads.first.stage, equals(CrmLeadStage.quoteSent));
      final restoredAprs = ApprovalWorkflowEngine.requestsForBusiness(biz.id);
      expect(restoredAprs.length, equals(1));
      expect(restoredAprs.first.id, equals(apr.id));
      expect(
        restoredAprs.first.title,
        equals('Warehouse Solar Inverter Upgrade'),
      );
    });
    test('2. v3.25 Disaster Recovery: Encrypted Backup -> Total Wipe (Memory + Hive) -> Restore -> 100% Recovery', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;
      store.allSuppliers.add(
        SupplierModel(
          id: 'sup_dr_01',
          businessId: biz.id,
          name: 'East Africa Hardware Supply',
          phone: '+256772777888',
        ),
      );
      final pr = ProcurementEngine.createPurchaseRequest(
        store: store,
        branchId: branchId,
        supplierId: 'sup_dr_01',
        items: const [
          OrderItem(
            name: 'Galvanized Pipes 2-inch',
            qty: 15,
            unit: 'pcs',
            expectedPrice: 55000,
          ),
        ],
      );
      ProcurementEngine.approveRequisition(store: store, requisitionId: pr.id);
      final po = ProcurementEngine.issuePurchaseOrder(
        store: store,
        requisitionId: pr.id,
      );
      final asset = AssetMaintenanceEngine.registerAsset(
        store: store,
        branchId: branchId,
        name: 'Solar Water Pump Station B',
        category: AssetCategory.pumpOrBorehole,
        purchaseCost: 12000000,
      );
      final ticket = AssetMaintenanceEngine.openMaintenanceTicket(
        store: store,
        assetId: asset.id,
        issueDescription: 'Pressure valve calibration',
      );
      final lead = CrmPipelineEngine.createLead(
        store: store,
        branchId: branchId,
        contactName: 'Mukono Municipal Water',
        phone: '0701555666',
        estimatedValue: 18500000,
      );
      final apr = ApprovalWorkflowEngine.submitApprovalRequest(
        store: store,
        branchId: branchId,
        domain: ApprovalDomain.purchaseOrder,
        title: 'Bulk Pipe Procurement Sign-Off',
        amount: 825000,
      );
      final sealedBackup = await BackupService.createEncryptedBackupFileContent(
        store,
      );
      expect(sealedBackup, contains('checksum'));
      await EnterprisePersistenceService.clearAllBoxesForTest();
      ProcurementEngine.clearForTest();
      AssetMaintenanceEngine.clearForTest();
      CrmPipelineEngine.clearForTest();
      ApprovalWorkflowEngine.clearForTest();
      expect(ProcurementEngine.requisitionsForBusiness(biz.id), isEmpty);
      expect(AssetMaintenanceEngine.assetsForBusiness(biz.id), isEmpty);
      expect(CrmPipelineEngine.opportunitiesForBusiness(biz.id), isEmpty);
      expect(ApprovalWorkflowEngine.requestsForBusiness(biz.id), isEmpty);
      final restoreErr = await RestoreService.restoreFromBackup(
        store: store,
        rawBackupContent: sealedBackup,
      );
      expect(restoreErr, isNull);
      expect(
        ProcurementEngine.requisitionsForBusiness(biz.id).first.linkedOrderId,
        equals(po!.id),
      );
      expect(
        AssetMaintenanceEngine.assetsForBusiness(biz.id).first.id,
        equals(asset.id),
      );
      expect(
        AssetMaintenanceEngine.ticketsForBusiness(biz.id).first.id,
        equals(ticket!.id),
      );
      expect(
        CrmPipelineEngine.opportunitiesForBusiness(biz.id).first.id,
        equals(lead.id),
      );
      expect(
        ApprovalWorkflowEngine.requestsForBusiness(biz.id).first.id,
        equals(apr.id),
      );
    });
  });
}
