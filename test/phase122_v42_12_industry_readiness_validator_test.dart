import 'package:tmg_app/services/governance/enterprise_task_approval_engine.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_blueprint_editions_card.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/assets/enterprise_asset_lifecycle_engine.dart';
import 'package:tmg_app/services/backup/enterprise_disaster_recovery_engine.dart';
import 'package:tmg_app/services/crm/enterprise_crm_pipeline_engine.dart';
import 'package:tmg_app/services/hr/enterprise_hr_workforce_engine.dart';
import 'package:tmg_app/services/platform_core/enterprise_architecture_core.dart';
import 'package:tmg_app/services/platform_core/enterprise_blueprint_and_editions.dart';
import 'package:tmg_app/services/procurement/enterprise_procurement_intelligence_service.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_v430_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseEditionCatalog.resetForTesting();
    EnterpriseMetadataRegistry.resetForTesting();
    EnterpriseAccountingEngine.resetForTesting();
    EnterpriseAssetLifecycleEngine.resetForTesting();
    EnterpriseHrWorkforceEngine.resetForTesting();
    EnterpriseCrmPipelineEngine.resetForTesting();
    EnterpriseProcurementIntelligenceService.resetForTesting();
    EnterpriseDisasterRecoveryEngine.resetForTesting();
  });
  group('v4.3.0: 12-Industry Blueprints, EnterpriseCapability Enum & 4-Layer Readiness 2.0', () {
    test('1. Blueprint provisioning raises Layer 1 (Blueprint) to 100% without faking Operational/Adoption readiness', () async {
      const bizId = 'biz_v43_chem_honest';
      await IndustryBlueprintRegistry.applyBlueprintToBusiness(
        businessId: bizId,
        industryCode: 'CHEMICAL_PROCESS_ENERGY',
        bossName: 'Director Tariq',
      );
      final midReport = IndustryReadinessScoreEngine.evaluateSector(
        businessId: bizId,
        industryCode: 'CHEMICAL_PROCESS_ENERGY',
      );
      expect(midReport.blueprintReadinessPercent, 100);
      expect(midReport.operationalReadinessPercent, 0);
      expect(midReport.adoptionReadinessPercent, 0);
      expect(midReport.isLaunchReady, isFalse);
      expect(midReport.overallScorePercent, lessThan(60));
    });
    test('2. Full Operational, Compliance & Adoption execution brings sector to >= 95% Launch Ready', () async {
      const bizId = 'biz_v43_chem_full';
      await IndustryBlueprintRegistry.applyBlueprintToBusiness(
        businessId: bizId,
        industryCode: 'CHEMICAL_PROCESS_ENERGY',
        bossName: 'Director Tariq',
      );
      // Operational Layer: Asset + HR Training + Operational Task
      await EnterpriseTaskApprovalEngine.assignTask(
        businessId: bizId,
        title: 'Verify PTW & LOTO Checklist',
        assigneeName: 'Lead Process Engineer',
        dueAtUtc: DateTime.now().toUtc().add(const Duration(days: 1)),
        assignedBy: 'Director Tariq',
        actor: EnterpriseGovernanceActor.verified(
          userId: 'usr_tariq',
          name: 'Director Tariq',
          role: 'BOSS',
          businessId: bizId,
        ),
      );
      await EnterpriseAssetLifecycleEngine.registerAsset(
        businessId: bizId,
        assetTag: 'PV-101',
        name: 'High-Pressure Reactor Vessel',
        category: 'Pressure Vessels',
        purchaseCost: 85000,
        warrantyExpiryUtc: DateTime.now().toUtc().add(
          const Duration(days: 365),
        ),
        nextMaintenanceUtc: DateTime.now().toUtc().add(
          const Duration(days: 60),
        ),
        registeredBy: 'Director Tariq',
        postCapitalizationToGl: false,
      );
      await EnterpriseHrWorkforceEngine.recordWorkforceEvent(
        businessId: bizId,
        workerId: 'ENG-01',
        workerName: 'Lead Process Engineer',
        recordType: 'TRAINING_CERT',
        title: 'NEBOSH PTW & LOTO Certification',
      );
      // Compliance Layer: E-Sign Document + DR Drill
      final docs = EnterpriseDocumentCenterService.documentsForBusiness(bizId);
      final user = TmgUserContext(
        userId: '${bizId}_BOSS',
        userName: 'Director Tariq',
        roleCode: 'BOSS',
        businessId: bizId,
        branchId: 'MAIN',
        authorizationLease: TmgAuthorizationLease.issue(
          userId: '${bizId}_BOSS',
          businessId: bizId,
          roleCode: 'BOSS',
          branchId: 'MAIN',
        ),
        permissions: Set<DocumentPermission>.from(DocumentPermission.values),
      );
      await EnterpriseDocumentCenterService.approveAndSign(
        user: user,
        documentId: docs.first.id,
      );
      final snap =
          await EnterpriseDisasterRecoveryEngine.capturePointInTimeSnapshot(
            businessId: bizId,
            label: 'Plant DR Checkpoint',
            statePayload: const {'assets': 1},
            triggeredBy: 'Director Tariq',
          );
      await EnterpriseDisasterRecoveryEngine.runRecoveryDrill(
        businessId: bizId,
        snapshot: snap,
        executedBy: 'Director Tariq',
      );
      // Adoption Layer: GL Journal + GRN + CRM Deal
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'GL-CHEM-01',
        description: 'Plant Capitalization',
        postedBy: 'Accountant',
        lines: const [
          JournalLine(accountCode: '1000', debit: 50000),
          JournalLine(accountCode: '3000', credit: 50000),
        ],
      );
      final po =
          EnterpriseProcurementIntelligenceService.createDirectRequisition(
            businessId: bizId,
            requestedBy: 'Procurement',
            supplierId: 'SUP-CHEM-1',
            supplierName: 'Qatar Industrial Gases',
            currencyCode: 'QAR',
            items: const [
              OrderItem(
                name: 'Safety Relief Valve',
                qty: 4,
                expectedPrice: 1200,
              ),
            ],
          );
      await EnterpriseProcurementIntelligenceService.recordGoodsReceivedNote(
        requisition: po,
        receivedQuantity: 4,
        receivedBy: 'Storekeeper',
        postToGeneralLedger: false,
      );
      await EnterpriseCrmPipelineEngine.createLead(
        businessId: bizId,
        leadName: 'Operations VP',
        companyName: 'Ras Laffan Energy Partner',
        dealValue: 120000,
        currencyCode: 'QAR',
        ownerName: 'Director Tariq',
      );
      final fullReport = IndustryReadinessScoreEngine.evaluateSector(
        businessId: bizId,
        industryCode: 'CHEMICAL_PROCESS_ENERGY',
      );
      expect(fullReport.blueprintReadinessPercent, 100);
      expect(fullReport.operationalReadinessPercent, 100);
      expect(fullReport.complianceReadinessPercent, 100);
      expect(fullReport.adoptionReadinessPercent, 100);
      expect(fullReport.overallScorePercent, 100);
      expect(fullReport.isLaunchReady, isTrue);
      expect(
        IndustryReadinessScoreEngine.evaluateAll12Sectors(bizId).length,
        12,
      );
    });
    testWidgets(
      '3. EnterpriseBlueprintEditionsCard displays 4-Layer Readiness 2.0 breakdown',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseBlueprintEditionsCard(
                  businessId: 'biz_v43_ui',
                  bossName: 'Director Tariq',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('industry_readiness_score_panel')),
          findsOneWidget,
        );
        expect(find.textContaining('Blueprint 27%'), findsOneWidget);
        expect(find.textContaining('Operational '), findsOneWidget);
      },
    );
  });
}
