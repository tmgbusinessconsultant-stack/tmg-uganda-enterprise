import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_workflow_automation_card.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/governance/enterprise_task_approval_engine.dart';
import 'package:tmg_app/services/governance/enterprise_workflow_automation_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase106_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (e) {
      // Ignore close error on Windows
    }
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (e) {
      // Ignore temp folder lock on Windows
    }
  });

  setUp(() {
    EnterpriseWorkflowAutomationEngine.resetForTesting();
    EnterpriseTaskApprovalEngine.resetForTesting();
    ApprovalWorkflowEngine.clearForTest();
  });

  group('Phase 10.6 (v3.76.0): Cross-Module Workflow Automation Engine', () {
    test('1. Executes Low Stock -> Auto Task, PO Threshold -> Director Approval & Doc Revision -> Review Task', () async {
      const bizId = 'biz_phase106_wf';

      final stockExec = await EnterpriseWorkflowAutomationEngine.triggerLowStock(
        businessId: bizId,
        itemName: 'Insulin Pen Box',
        remainingQty: 2,
        triggeredBy: 'Inventory Monitor',
      );
      expect(stockExec, isNotNull);
      expect(EnterpriseTaskApprovalEngine.tasksForBusiness(bizId).length, 1);

      final poExec = await EnterpriseWorkflowAutomationEngine.triggerPoThreshold(
        businessId: bizId,
        supplierName: 'Qatar Pharma Supply',
        amount: 15000,
        currencyCode: 'QAR',
        requestedBy: 'Store Manager',
      );
      expect(poExec, isNotNull);
      expect(EnterpriseTaskApprovalEngine.pendingApprovalsForBusiness(bizId).length, 1);

      final docExec = await EnterpriseWorkflowAutomationEngine.triggerDocumentRevisionReview(
        businessId: bizId,
        documentTitle: 'Controlled Drug License SOP',
        versionLabel: 'v1.1',
        editorName: 'Pharmacist Amina',
      );
      expect(docExec, isNotNull);
      expect(EnterpriseTaskApprovalEngine.tasksForBusiness(bizId).length, 2);
    });

    test('2. Generates 5-document Compliance Pack on New Branch creation & respects rule toggles', () async {
      const bizId = 'biz_phase106_branch';
      final branchExec = await EnterpriseWorkflowAutomationEngine.triggerNewBranchCompliancePack(
        businessId: bizId,
        branchId: 'BR_WEST_BAY',
        branchName: 'West Bay Tower',
        bossName: 'Director Tariq',
      );
      expect(branchExec, isNotNull);
      final docs = EnterpriseDocumentCenterService.documentsForBusiness(bizId);
      expect(docs.where((d) => d.title.startsWith('West Bay Tower')).length, 5);

      // Pause low-stock rule -> should return null
      EnterpriseWorkflowAutomationEngine.setRuleEnabled(WorkflowTriggerType.lowStockAlert, false);
      final skipped = await EnterpriseWorkflowAutomationEngine.triggerLowStock(
        businessId: bizId,
        itemName: 'Sugar',
        remainingQty: 1,
        triggeredBy: 'System',
      );
      expect(skipped, isNull);
    });
    testWidgets('3. EnterpriseWorkflowAutomationCard renders rules & 1-tap triggers', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: EnterpriseWorkflowAutomationCard(
                businessId: 'biz_phase106_ui',
                bossName: 'Boss Tariq',
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(const Key('enterprise_workflow_automation_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('trigger_low_stock_wf_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('trigger_branch_pack_wf_btn')), findsOneWidget);
    });
  });
}