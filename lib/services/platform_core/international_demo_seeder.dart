import '../../features/ai_center/domain/document_permissions.dart';
import '../../features/ai_center/services/enterprise_document_center_service.dart';
import '../accounting/enterprise_accounting_engine.dart';
import '../assets/enterprise_asset_lifecycle_engine.dart';
import '../backup/enterprise_disaster_recovery_engine.dart';
import '../crm/enterprise_crm_pipeline_engine.dart';
import '../governance/enterprise_task_approval_engine.dart';
import '../hr/enterprise_hr_workforce_engine.dart';
import 'customer_success_adoption_engine.dart';
import 'enterprise_blueprint_and_editions.dart';

/// Seeds a single, consistent International Enterprise Demo dataset across all modules
class InternationalDemoSeeder {
  static bool _seeded = false;

  static Future<void> ensureSeeded({
    required String businessId,
    String businessName = 'TMG International Enterprise Demo',
    String currencyCode = 'QAR',
  }) async {
    final cleanBiz = businessId.trim();
    if (_seeded &&
        EnterpriseAccountingEngine.entriesForBusiness(cleanBiz).isNotEmpty) {
      return;
    }
    _seeded = true;

    final t0 = DateTime.now().toUtc().subtract(const Duration(minutes: 28));
    CustomerSuccessAdoptionEngine.recordTenantCreated(
      cleanBiz,
      createdAtUtc: t0,
    );

    await IndustryBlueprintRegistry.applyBlueprintToBusiness(
      businessId: cleanBiz,
      industryCode: 'RETAIL_HYPERMARKET',
      bossName: 'Executive Director',
    );

    if (EnterpriseAccountingEngine.entriesForBusiness(cleanBiz).isEmpty) {
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: cleanBiz,
        reference: 'GL-DEMO-001',
        description: 'International Branch Operating Revenue',
        postedBy: 'Financial Controller',
        lines: const [
          JournalLine(accountCode: '1000', debit: 145000),
          JournalLine(accountCode: '4000', credit: 145000),
        ],
      );
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: cleanBiz,
        reference: 'GL-DEMO-002',
        description: 'Inventory & Operating Cost Allocation',
        postedBy: 'Financial Controller',
        lines: const [
          JournalLine(accountCode: '5000', debit: 62000),
          JournalLine(accountCode: '1000', credit: 62000),
        ],
      );
    }

    if (EnterpriseHrWorkforceEngine.attendanceFor(cleanBiz).isEmpty) {
      await EnterpriseHrWorkforceEngine.clockIn(
        businessId: cleanBiz,
        workerId: 'EMP-101',
        workerName: 'Operations Supervisor',
      );
    }

    if (EnterpriseCrmPipelineEngine.dealsForBusiness(cleanBiz).isEmpty) {
      await EnterpriseCrmPipelineEngine.createLead(
        businessId: cleanBiz,
        leadName: 'Regional Supply Director',
        companyName: 'Global Corporate Account',
        dealValue: 85000,
        currencyCode: currencyCode,
        ownerName: 'Executive Director',
      );
    }

    if (EnterpriseAssetLifecycleEngine.assetsForBusiness(cleanBiz).isEmpty) {
      await EnterpriseAssetLifecycleEngine.registerAsset(
        businessId: cleanBiz,
        assetTag: 'POS-HQ-01',
        name: 'Enterprise Checkout & Cold-Chain Unit',
        category: 'POS Hardware',
        purchaseCost: 24000,
        warrantyExpiryUtc: DateTime.now().toUtc().add(
          const Duration(days: 365),
        ),
        nextMaintenanceUtc: DateTime.now().toUtc().add(
          const Duration(days: 60),
        ),
        registeredBy: 'Executive Director',
        postCapitalizationToGl: false,
      );
    }

    final docs = EnterpriseDocumentCenterService.documentsForBusiness(cleanBiz);
    if (docs.isNotEmpty &&
        EnterpriseDocumentCenterService.summarizeBusiness(cleanBiz)
                .signedCount ==
            0) {
      final user = TmgUserContext(
        userId: '${cleanBiz}_BOSS',
        userName: 'Executive Director',
        roleCode: 'BOSS',
        businessId: cleanBiz,
        branchId: 'MAIN',
        permissions: Set<DocumentPermission>.from(DocumentPermission.values),
      );
      await EnterpriseDocumentCenterService.approveAndSign(
        user: user,
        documentId: docs.first.id,
      );
    }

    if (EnterpriseTaskApprovalEngine.tasksForBusiness(cleanBiz).isEmpty) {
      final t = await EnterpriseTaskApprovalEngine.assignTask(
        businessId: cleanBiz,
        title: 'Daily Branch Audit & Inventory Verification',
        assigneeName: 'Operations Supervisor',
        dueAtUtc: DateTime.now().toUtc().add(const Duration(hours: 4)),
        assignedBy: 'Executive Director',
        actor: EnterpriseGovernanceActor.systemAutomation(
          businessId: cleanBiz,
          workflowId: 'demo_seed_audit',
          initiatingActorName: 'Executive Director',
        ),
      );
      await EnterpriseTaskApprovalEngine.completeTask(
        businessId: cleanBiz,
        taskId: t.id,
        completedBy: 'Operations Supervisor',
      );
    }

    if (EnterpriseDisasterRecoveryEngine.drillsFor(cleanBiz).isEmpty) {
      final snap =
          await EnterpriseDisasterRecoveryEngine.capturePointInTimeSnapshot(
            businessId: cleanBiz,
            label: 'International Cloud PIT Snapshot',
            statePayload: {'businessId': cleanBiz, 'currency': currencyCode},
            triggeredBy: 'System Admin',
          );
      await EnterpriseDisasterRecoveryEngine.runRecoveryDrill(
        businessId: cleanBiz,
        snapshot: snap,
        executedBy: 'System Admin',
      );
    }

    CustomerSuccessAdoptionEngine.recordMilestone(
      cleanBiz,
      employeeAtUtc: t0.add(const Duration(minutes: 9)),
      documentSignedAtUtc: t0.add(const Duration(minutes: 15)),
      transactionAtUtc: t0.add(const Duration(minutes: 21)),
      dashboardViewedAtUtc: t0.add(const Duration(minutes: 26)),
    );
  }
}
