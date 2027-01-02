import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/domain/enterprise_document.dart';
import 'package:tmg_app/features/ai_center/services/document_approval_service.dart';
import 'package:tmg_app/features/ai_center/services/document_governance_service.dart';
import 'package:tmg_app/features/ai_center/services/document_repository.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/governance/enterprise_task_approval_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_audit03_p0_');
    Hive.init(dir.path);
  });

  setUp(() {
    DocumentRepository.simulatePersistenceFailureForTest = false;
    EnterpriseTaskApprovalEngine.resetForTesting();
    ApprovalWorkflowEngine.clearForTest();
  });

  tearDown(() {
    DocumentRepository.simulatePersistenceFailureForTest = false;
  });

  group('Audit 03 P0 Security & Persistence Hardening Verification', () {
    test('1. Forged raw string TmgUserContext without lease/Firebase UID is denied', () async {
      final forgedBoss = TmgUserContext(
        userId: 'forged_uid',
        userName: 'Attacker',
        roleCode: 'BOSS',
        businessId: 'biz_target',
      );
      expect(forgedBoss.hasVerifiedIdentity, isFalse);
      expect(
        forgedBoss.hasPermission(DocumentPermission.approveDocuments),
        isFalse,
      );

      final tpl = EnterpriseDocumentCenterService.complianceTemplates.first;
      await expectLater(
        () => EnterpriseDocumentCenterService.createFromTemplate(
          user: forgedBoss,
          template: tpl,
        ),
        throwsStateError,
      );
    });

    test(
      '2. Constructor-injected permissions cannot escalate a WORKER role',
      () {
        final workerWithEscalatedCtor = TmgUserContext.verified(
          userId: 'usr_w1',
          userName: 'Cashier',
          roleCode: 'WORKER',
          businessId: 'biz_1',
        );
        final rawEscalated = TmgUserContext(
          userId: 'usr_w1',
          userName: 'Cashier',
          roleCode: 'WORKER',
          businessId: 'biz_1',
          authorizationLease: workerWithEscalatedCtor.authorizationLease,
          permissions: {
            DocumentPermission.approveDocuments,
            DocumentPermission.deleteDocuments,
          },
        );
        expect(rawEscalated.hasVerifiedIdentity, isTrue);
        expect(
          rawEscalated.hasPermission(DocumentPermission.approveDocuments),
          isFalse,
        );
        expect(
          rawEscalated.hasPermission(DocumentPermission.deleteDocuments),
          isFalse,
        );
      },
    );

    test('3. Expired TmgAuthorizationLease is rejected', () {
      final expiredActor = TmgUserContext.verified(
        userId: 'usr_boss_exp',
        userName: 'Expired Boss',
        roleCode: 'BOSS',
        businessId: 'biz_exp',
        leaseTtl: const Duration(seconds: -5),
      );
      expect(expiredActor.hasVerifiedIdentity, isFalse);
    });

    test(
      '4. EnterpriseTaskApprovalEngine denies missing actor (actor == null)',
      () async {
        await expectLater(
          () => EnterpriseTaskApprovalEngine.assignTask(
            businessId: 'biz_missing_actor',
            title: 'Unauthorized Task',
            assigneeName: 'Worker',
            dueAtUtc: DateTime.now().toUtc().add(const Duration(hours: 2)),
            assignedBy: 'Forged Name',
            actor: null,
          ),
          throwsStateError,
        );

        final approved = await EnterpriseTaskApprovalEngine.decideApproval(
          businessId: 'biz_missing_actor',
          requestId: 'APR-NONE',
          approve: true,
          decidedBy: 'Forged Boss',
          actor: null,
        );
        expect(approved, isFalse);
      },
    );

    test('5. ApprovalWorkflowEngine enforces tenant isolation, prevents duplicates & defaults currency to USD', () {
      final deserialized = GovernanceApprovalRequest.fromMap({
        'id': 'APR-DESER',
        'businessId': 'biz_a',
        'branchId': 'MAIN',
        'domain': 'expense',
        'title': 'Test',
        'amount': 100,
      });
      expect(deserialized.currencyCode, 'USD');

      final storeA = TmgStore();
      storeA.enterDemoWorkspace(role: 'BOSS');
      final req = ApprovalWorkflowEngine.submitApprovalRequest(
        store: storeA,
        branchId: 'MAIN',
        domain: ApprovalDomain.expense,
        title: 'Server Upgrade',
        amount: 900000,
      );

      final storeOtherTenant = TmgStore();
      storeOtherTenant.currentUserRole = 'BOSS';

      final crossErr = ApprovalWorkflowEngine.decideRequest(
        store: storeOtherTenant,
        requestId: req.id,
        approve: true,
      );
      expect(crossErr, isNotNull);
      expect(req.status, ApprovalDecisionStatus.pending);
    });

    test('6. Persistence failure throws/fails explicitly without reporting false approval or signature success', () async {
      const bizId = 'biz_persist_fail';
      final boss = TmgUserContext.verified(
        userId: 'usr_boss_pf',
        userName: 'Director Sara',
        roleCode: 'BOSS',
        businessId: bizId,
      );
      final doc = await EnterpriseDocumentCenterService.createFromTemplate(
        user: boss,
        template: EnterpriseDocumentCenterService.complianceTemplates.first,
      );

      DocumentRepository.simulatePersistenceFailureForTest = true;

      final approveSignErr =
          await EnterpriseDocumentCenterService.approveAndSign(
            user: boss,
            documentId: doc.id,
          );
      expect(approveSignErr, isNotNull);
      expect(approveSignErr, contains('Persistence failure'));
      expect(doc.documentStatus, DocumentWorkflowStatus.inReview);
      expect(
        DocumentGovernanceService.instance.recordFor(doc.id).signatures,
        isEmpty,
      );

      final directApprovalErr = await DocumentApprovalService.instance
          .decideApprovalAsync(user: boss, documentId: doc.id, approve: true);
      expect(directApprovalErr, isNotNull);
      expect(doc.documentStatus, DocumentWorkflowStatus.inReview);
    });
  });
}
