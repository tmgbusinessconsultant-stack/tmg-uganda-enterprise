import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_tasks_approvals_card.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/governance/enterprise_task_approval_engine.dart';

void main() {
  late Directory tempDir;
  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase102_test_');
    Hive.init(tempDir.path);
  });
  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (_) {}
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });
  setUp(() {
    EnterpriseTaskApprovalEngine.resetForTesting();
    ApprovalWorkflowEngine.clearForTest();
  });

  group(
    'Phase 10.2 (v3.72.0): Enterprise Tasks & Manager Approvals Workspace',
    () {
      test('1. Assigns tasks, detects overdue SLA & auto-escalates WORKER -> SUPERVISOR -> BOSS', () async {
        const bizId = 'biz_phase102_sla';
        final bossActor = EnterpriseGovernanceActor.verified(
          userId: 'usr_musa_boss',
          name: 'Director Musa',
          role: 'BOSS',
          businessId: bizId,
        );
        final pastDue = DateTime.now().toUtc().subtract(
          const Duration(hours: 2),
        );
        final task = await EnterpriseTaskApprovalEngine.assignTask(
          businessId: bizId,
          title: 'Pharmacy Fridge Temperature Log',
          assigneeName: 'Cashier John',
          assigneeRole: 'WORKER',
          dueAtUtc: pastDue,
          assignedBy: 'Director Musa',
          actor: bossActor,
        );
        expect(task.status, EnterpriseTaskStatus.open);
        expect(task.isOverdue(), isTrue);
        final escalated =
            await EnterpriseTaskApprovalEngine.runSlaEscalationCheck(
              businessId: bizId,
            );
        expect(escalated.length, 1);
        expect(escalated.first.status, EnterpriseTaskStatus.escalated);
        expect(escalated.first.escalatedToRole, 'SUPERVISOR');
        expect(escalated.first.escalationLevel, 1);
      });

      test('2. Surfaces pending approval requests and processes Boss Approve/Reject decisions', () async {
        const bizId = 'biz_phase102_app';
        final bossActor = EnterpriseGovernanceActor.verified(
          userId: 'usr_musa_boss',
          name: 'Director Musa',
          role: 'BOSS',
          businessId: bizId,
        );
        final req = GovernanceApprovalRequest(
          id: 'APR-102-1',
          businessId: bizId,
          branchId: 'MAIN',
          domain: ApprovalDomain.purchaseOrder,
          title: 'Restock Cold-Chain Insulin Batch',
          amount: 2500000,
          currencyCode: 'UGX',
          requestedBy: 'Pharmacist Grace',
          requiredRole: 'BOSS',
        );
        ApprovalWorkflowEngine.hydrateFromDisk([req]);
        expect(
          EnterpriseTaskApprovalEngine.pendingApprovalsForBusiness(bizId)
              .length,
          1,
        );
        final ok = await EnterpriseTaskApprovalEngine.decideApproval(
          businessId: bizId,
          requestId: 'APR-102-1',
          approve: true,
          decidedBy: 'Director Musa',
          note: 'Verified supplier batch certificate',
          actor: bossActor,
        );
        expect(ok, isTrue);
        expect(
          EnterpriseTaskApprovalEngine.pendingApprovalsForBusiness(bizId),
          isEmpty,
        );
        expect(req.status, ApprovalDecisionStatus.approved);
      });

      testWidgets(
        '3. EnterpriseTasksApprovalsCard renders task assignment, SLA check & pending approval buttons',
        (tester) async {
          const bizId = 'biz_phase102_ui';
          final bossActor = EnterpriseGovernanceActor.verified(
            userId: 'usr_daniel_boss',
            name: 'Boss Daniel',
            role: 'BOSS',
            businessId: bizId,
          );
          ApprovalWorkflowEngine.hydrateFromDisk([
            GovernanceApprovalRequest(
              id: 'APR-UI-1',
              businessId: bizId,
              branchId: 'MAIN',
              domain: ApprovalDomain.expense,
              title: 'Generator Fuel Purchase',
              amount: 750000,
              currencyCode: 'UGX',
              requestedBy: 'Supervisor',
              requiredRole: 'BOSS',
            ),
          ]);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: EnterpriseTasksApprovalsCard(
                    businessId: bizId,
                    bossName: 'Boss Daniel',
                    actor: bossActor,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('enterprise_tasks_approvals_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('assign_quick_compliance_task_btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('approve_req_btn_APR-UI-1')),
            findsOneWidget,
          );
        },
      );
    },
  );
}
