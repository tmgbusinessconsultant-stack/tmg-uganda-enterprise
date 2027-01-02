import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group(
    'Priority 4 & 5: CRM Pipeline & Universal Approval Workflow Engine',
    () {
      setUpAll(() {
        final dir = Directory.systemTemp.createTempSync('tmg_crm_apr_test_');
        Hive.init(dir.path);
      });
      setUp(() {
        CrmPipelineEngine.clearForTest();
        ApprovalWorkflowEngine.clearForTest();
      });
      test('1. Priority 4: CRM Pipeline tracks Lead -> Quote -> Won Customer & calculates conversion rate', () {
        expect(
          BosGovernanceGuard.pillarForRoute('crm_pipeline'),
          equals(BosModule.customers),
        );
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final biz = store.activeBusiness;
        final branchId = biz.branches.first.id;
        final lead1 = CrmPipelineEngine.createLead(
          store: store,
          branchId: branchId,
          contactName: 'Wakiso Timber & Hardware',
          phone: '0772888999',
          companyOrNotes: 'Bulk roofing sheets monthly supply',
          estimatedValue: 4800000,
        );
        final lead2 = CrmPipelineEngine.createLead(
          store: store,
          branchId: branchId,
          contactName: 'Entebbe Safari Lodge',
          phone: '0701222333',
          estimatedValue: 2500000,
        );
        expect(
          CrmPipelineEngine.advanceStage(
            store: store,
            opportunityId: lead1.id,
            nextStage: CrmLeadStage.quoteSent,
          ),
          isNull,
        );
        final customer = CrmPipelineEngine.convertLeadToCustomer(
          store: store,
          opportunityId: lead1.id,
        );
        expect(customer, isNotNull);
        expect(customer!.name, equals('Wakiso Timber & Hardware'));
        expect(lead1.stage, equals(CrmLeadStage.customer));
        CrmPipelineEngine.advanceStage(
          store: store,
          opportunityId: lead2.id,
          nextStage: CrmLeadStage.lost,
          lostReason: 'Budget deferred to next quarter',
        );
        expect(CrmPipelineEngine.conversionRatePercent(biz.id), equals(50.0));
      });
      test('2. Priority 5: ApprovalWorkflowEngine enforces RBAC thresholds across Expense, Credit & PO', () {
        expect(
          BosGovernanceGuard.pillarForRoute('approval_workflow'),
          equals(BosModule.settings),
        );
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'WORKER');
        final biz = store.activeBusiness;
        final branchId = biz.branches.first.id;
        final eval = ApprovalWorkflowEngine.evaluatePolicy(
          store: store,
          domain: ApprovalDomain.expense,
          amount: 850000,
          expenseThreshold: 500000,
        );
        expect(eval.requiresApproval, isTrue);
        expect(eval.requiredRole, equals('BOSS'));
        final req = ApprovalWorkflowEngine.submitApprovalRequest(
          store: store,
          branchId: branchId,
          domain: ApprovalDomain.expense,
          title: 'Generator Bulk Diesel Purchase',
          amount: 850000,
          requiredRole: eval.requiredRole,
        );
        final workerAttempt = ApprovalWorkflowEngine.decideRequest(
          store: store,
          requestId: req.id,
          approve: true,
        );
        expect(workerAttempt, isNotNull);
        expect(req.status, equals(ApprovalDecisionStatus.pending));
        store.enterDemoWorkspace(role: 'BOSS');
        final bossAttempt = ApprovalWorkflowEngine.decideRequest(
          store: store,
          requestId: req.id,
          approve: true,
          note: 'Verified fuel receipt and meter reading',
        );
        expect(bossAttempt, isNull);
        expect(req.status, equals(ApprovalDecisionStatus.approved));
      });
    },
  );
}
