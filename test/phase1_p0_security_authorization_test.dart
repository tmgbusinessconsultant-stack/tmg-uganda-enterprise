import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/domain/enterprise_document.dart';
import 'package:tmg_app/features/ai_center/services/document_governance_service.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_document_center_card.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/governance/enterprise_task_approval_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase1_p0_security_');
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

  TmgUserContext actorCtx({
    required String bizId,
    required String role,
    required String name,
  }) {
    return TmgUserContext.verified(
      userId: '${bizId}_${role}_${name.toLowerCase().replaceAll(' ', '_')}',
      userName: name,
      roleCode: role,
      businessId: bizId,
    );
  }

  group('TMG-EP02 Phase 1 P0 Security & Authorization Regression Suite', () {
    test('TMG-007/008/009: Worker and cross-tenant actors cannot create, revise, restore, or approve+sign documents', () async {
      const bizA = 'biz_sec_doc_a';
      const bizB = 'biz_sec_doc_b';
      final bossA = actorCtx(bizId: bizA, role: 'BOSS', name: 'Boss A');
      final workerA = actorCtx(
        bizId: bizA,
        role: 'WORKER',
        name: 'Cashier Bob',
      );
      final bossB = actorCtx(bizId: bizB, role: 'BOSS', name: 'Boss B');
      final tpl = EnterpriseDocumentCenterService.complianceTemplates.first;

      await expectLater(
        () => EnterpriseDocumentCenterService.createFromTemplate(
          user: workerA,
          template: tpl,
        ),
        throwsStateError,
      );

      final doc = await EnterpriseDocumentCenterService.createFromTemplate(
        user: bossA,
        template: tpl,
      );

      await expectLater(
        () => EnterpriseDocumentCenterService.commitRevision(
          user: workerA,
          documentId: doc.id,
          updatedPlainText: 'Tampered content',
          changeSummary: 'Unauthorized edit',
        ),
        throwsStateError,
      );
      await expectLater(
        () => EnterpriseDocumentCenterService.restoreVersion(
          user: workerA,
          documentId: doc.id,
          targetVersionLabel: 'v1.0',
        ),
        throwsStateError,
      );

      final workerErr = await EnterpriseDocumentCenterService.approveAndSign(
        user: workerA,
        documentId: doc.id,
      );
      expect(workerErr, isNotNull);
      expect(doc.documentStatus, DocumentWorkflowStatus.inReview);

      final crossTenantErr =
          await EnterpriseDocumentCenterService.approveAndSign(
            user: bossB,
            documentId: doc.id,
          );
      expect(crossTenantErr, isNotNull);
      expect(doc.documentStatus, DocumentWorkflowStatus.inReview);
    });

    test('TMG-010: Direct signDocument rejects unauthorized roles, unverified actors, and legalHold docs', () async {
      const bizId = 'biz_sec_sign';
      final boss = actorCtx(bizId: bizId, role: 'BOSS', name: 'Boss Alice');
      final supervisor = actorCtx(
        bizId: bizId,
        role: 'SUPERVISOR',
        name: 'Sup Tom',
      );
      final unverified = TmgUserContext(
        userId: '',
        userName: '',
        roleCode: 'BOSS',
        businessId: bizId,
        permissions: TmgUserContext.permissionsForRole('BOSS'),
      );

      final doc = await EnterpriseDocumentCenterService.createFromTemplate(
        user: boss,
        template: EnterpriseDocumentCenterService.complianceTemplates.first,
      );

      final supSignErr = DocumentGovernanceService.instance.signDocument(
        user: supervisor,
        document: doc,
        captureType: SignatureCaptureType.typed,
      );
      expect(supSignErr, isNotNull);

      final unverifiedErr = DocumentGovernanceService.instance.signDocument(
        user: unverified,
        document: doc,
        captureType: SignatureCaptureType.typed,
      );
      expect(unverifiedErr, isNotNull);

      DocumentGovernanceService.instance.recordFor(doc.id).lifecycleState =
          DocumentLifecycleState.legalHold;
      final holdErr = DocumentGovernanceService.instance.signDocument(
        user: boss,
        document: doc,
        captureType: SignatureCaptureType.typed,
      );
      expect(holdErr, isNotNull);
    });

    test('TMG-011/012: Task/Approval engine denies worker escalation, self-approval, duplicate approval & completes verified task', () async {
      const bizId = 'biz_sec_approval';
      final workerActor = EnterpriseGovernanceActor.verified(
        userId: 'u_worker_1',
        name: 'Cashier Jane',
        role: 'WORKER',
        businessId: bizId,
      );
      final managerActor = EnterpriseGovernanceActor.verified(
        userId: 'u_mgr_1',
        name: 'Manager Kato',
        role: 'MANAGER',
        businessId: bizId,
      );
      final bossActor = EnterpriseGovernanceActor.verified(
        userId: 'u_boss_1',
        name: 'Director Amina',
        role: 'BOSS',
        businessId: bizId,
      );

      await expectLater(
        () => EnterpriseTaskApprovalEngine.assignTask(
          businessId: bizId,
          title: 'Unauthorized Task',
          assigneeName: 'Staff',
          dueAtUtc: DateTime.now().toUtc().add(const Duration(hours: 2)),
          assignedBy: 'Cashier Jane',
          actor: workerActor,
        ),
        throwsStateError,
      );

      final req = GovernanceApprovalRequest(
        id: 'APR-SEC-1',
        businessId: bizId,
        branchId: 'MAIN',
        domain: ApprovalDomain.purchaseOrder,
        title: 'Urgent Generator Overhaul',
        amount: 4500000,
        currencyCode: 'UGX',
        requestedBy: 'Manager Kato',
        requiredRole: 'BOSS',
      );
      ApprovalWorkflowEngine.hydrateFromDisk([req]);

      final selfApproveOk = await EnterpriseTaskApprovalEngine.decideApproval(
        businessId: bizId,
        requestId: 'APR-SEC-1',
        approve: true,
        decidedBy: 'Manager Kato',
        actor: managerActor,
      );
      expect(selfApproveOk, isFalse);
      expect(req.status, ApprovalDecisionStatus.pending);

      final workerApproveOk = await EnterpriseTaskApprovalEngine.decideApproval(
        businessId: bizId,
        requestId: 'APR-SEC-1',
        approve: true,
        decidedBy: 'Cashier Jane',
        actor: workerActor,
      );
      expect(workerApproveOk, isFalse);

      final bossApproveOk = await EnterpriseTaskApprovalEngine.decideApproval(
        businessId: bizId,
        requestId: 'APR-SEC-1',
        approve: true,
        decidedBy: 'Director Amina',
        actor: bossActor,
      );
      expect(bossApproveOk, isTrue);
      expect(req.status, ApprovalDecisionStatus.approved);
      expect(req.decidedBy, 'Director Amina');

      final duplicateOk = await EnterpriseTaskApprovalEngine.decideApproval(
        businessId: bizId,
        requestId: 'APR-SEC-1',
        approve: false,
        decidedBy: 'Director Amina',
        actor: bossActor,
      );
      expect(duplicateOk, isFalse);
      expect(req.status, ApprovalDecisionStatus.approved);

      final task = await EnterpriseTaskApprovalEngine.assignTask(
        businessId: bizId,
        title: 'Stock Reconciliation',
        assigneeName: 'Manager Kato',
        assigneeRole: 'MANAGER',
        dueAtUtc: DateTime.now().toUtc().add(const Duration(hours: 3)),
        assignedBy: 'Director Amina',
        actor: bossActor,
      );
      final completed = await EnterpriseTaskApprovalEngine.completeTask(
        businessId: bizId,
        taskId: task.id,
        completedBy: 'Manager Kato',
        actor: managerActor,
      );
      expect(completed?.status, EnterpriseTaskStatus.completed);
    });

    testWidgets(
      'TMG-006 UI: Unauthenticated card defaults to read-only viewer and hides Approve & E-Sign',
      (tester) async {
        const bizId = 'biz_sec_card_readonly';
        final boss = actorCtx(bizId: bizId, role: 'BOSS', name: 'Owner Sarah');
        final tpl = EnterpriseDocumentCenterService.complianceTemplates.first;
        final doc = await tester.runAsync(
          () => EnterpriseDocumentCenterService.createFromTemplate(
            user: boss,
            template: tpl,
          ),
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseDocumentCenterCard(
                  businessId: bizId,
                  bossName: 'Owner Sarah',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Read-Only Mode'), findsOneWidget);
        expect(
          find.byKey(ValueKey('approve_sign_doc_btn_${doc!.id}')),
          findsNothing,
        );
        expect(find.byKey(ValueKey('revise_doc_btn_${doc.id}')), findsNothing);
      },
    );
  });
}
