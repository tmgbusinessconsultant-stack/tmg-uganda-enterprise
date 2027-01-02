import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/domain/enterprise_document.dart';
import 'package:tmg_app/features/ai_center/services/document_approval_service.dart';
import 'package:tmg_app/features/ai_center/services/document_governance_service.dart';
import 'package:tmg_app/features/ai_center/services/document_repository.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/services/compliance/enterprise_retention_legal_hold_engine.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_doc_ctrl_gov_');
    Hive.init(dir.path);
  });

  setUp(() {
    EnterpriseRetentionLegalHoldEngine.resetForTesting();
  });

  group(
    'Aconex / SharePoint Enterprise Document Control & Records Governance',
    () {
      test('1. Full controlled lifecycle (Draft -> In Review -> Approved -> Published -> Transmitted & Acknowledged) with SOD', () {
        const bizId = 'biz_doc_ctrl_01';
        final controller = TmgUserContext.verified(
          userId: 'usr_dc_01',
          userName: 'Huda Document Controller',
          roleCode: 'DOCUMENT_CONTROLLER',
          businessId: bizId,
        );
        final compliance = TmgUserContext.verified(
          userId: 'usr_co_01',
          userName: 'Tariq Compliance Officer',
          roleCode: 'COMPLIANCE_OFFICER',
          businessId: bizId,
        );
        final auditor = TmgUserContext.verified(
          userId: 'usr_aud_01',
          userName: 'Salma Internal Auditor',
          roleCode: 'AUDITOR',
          businessId: bizId,
        );

        // Auditor cannot create documents
        final auditorAttempt = DocumentRepository.instance.createDocument(
          user: auditor,
          title: 'Unauthorized Policy',
          category: 'Compliance',
          contentPlainText: 'Should fail',
        );
        expect(auditorAttempt.error, isNotNull);

        // Document Controller creates controlled record with register number
        final created = DocumentRepository.instance.createDocument(
          user: controller,
          title: 'Standard Operating Procedure - Cold Chain QA',
          category: 'Quality Assurance',
          documentNumber: 'SOP-QA-2027-001',
          contentPlainText:
              'All cold-chain deliveries must log temperature every 2 hours.',
        );
        expect(created.error, isNull);
        final doc = created.document!;
        expect(doc.documentNumber, 'SOP-QA-2027-001');
        expect(doc.documentStatus, DocumentWorkflowStatus.draft);

        // Submit for review
        expect(
          DocumentApprovalService.instance.submitForApproval(
            user: controller,
            documentId: doc.id,
          ),
          isNull,
        );
        expect(doc.documentStatus, DocumentWorkflowStatus.inReview);

        // Separation of Duties: Compliance Officer approves
        expect(
          DocumentApprovalService.instance.decideApproval(
            user: compliance,
            documentId: doc.id,
            approve: true,
            reviewNote: 'Verified against ISO-9001',
          ),
          isNull,
        );
        expect(doc.documentStatus, DocumentWorkflowStatus.approved);

        // Document Controller publishes controlled record
        expect(
          DocumentApprovalService.instance.publishDocument(
            user: controller,
            documentId: doc.id,
          ),
          isNull,
        );
        expect(doc.documentStatus, DocumentWorkflowStatus.published);

        // Published records are immutable against direct overwrite or trash
        final editPublished = DocumentRepository.instance.saveNewVersion(
          user: controller,
          documentId: doc.id,
          updatedPlainText: 'Tampered content',
          changeSummary: 'Direct overwrite attempt',
        );
        expect(editPublished, contains('Lifecycle Lock'));

        final deletePublished = DocumentRepository.instance.moveToRecycleBin(
          user: TmgUserContext.verified(
            userId: 'usr_boss_01',
            userName: 'Executive Owner',
            roleCode: 'BOSS',
            businessId: bizId,
          ),
          documentId: doc.id,
        );
        expect(deletePublished, contains('Published controlled records'));

        // Formal Transmittal & Recipient Acknowledgment
        expect(
          DocumentApprovalService.instance.issueTransmittal(
            user: controller,
            documentId: doc.id,
            recipientIds: [auditor.userId],
            purpose: 'Mandatory Audit Distribution',
          ),
          isNull,
        );
        expect(doc.transmittals.length, 1);
        final txId = doc.transmittals.first['transmittalId'] as String;
        expect(
          DocumentApprovalService.instance.acknowledgeTransmittal(
            user: auditor,
            documentId: doc.id,
            transmittalId: txId,
          ),
          isNull,
        );
        expect(
          (doc.transmittals.first['acknowledgedBy'] as List),
          contains(auditor.userId),
        );
      });

      test('2. Legal Hold blocks edits & deletion across repository mutations and persists across Hive reload', () async {
        const bizId = 'biz_hold_01';
        final controller = TmgUserContext.verified(
          userId: 'usr_dc_02',
          userName: 'Huda Controller',
          roleCode: 'DOCUMENT_CONTROLLER',
          businessId: bizId,
        );
        final compliance = TmgUserContext.verified(
          userId: 'usr_co_02',
          userName: 'Tariq Compliance',
          roleCode: 'COMPLIANCE_OFFICER',
          businessId: bizId,
        );

        final created = DocumentRepository.instance.createDocument(
          user: controller,
          title: 'Tax Ledger Evidence FY2026',
          category: 'Finance',
          documentNumber: 'FIN-TAX-2026-09',
          contentPlainText: 'Audited tax ledger summary.',
        );
        final doc = created.document!;

        // Non-compliance role cannot place Legal Hold in DocumentGovernanceService
        final deniedHold = DocumentGovernanceService.instance.setLifecycleState(
          user: controller,
          document: doc,
          newState: DocumentLifecycleState.legalHold,
        );
        expect(deniedHold, contains('Permission denied'));

        // Compliance Officer places scoped Legal Hold
        expect(
          DocumentGovernanceService.instance.setLifecycleState(
            user: compliance,
            document: doc,
            newState: DocumentLifecycleState.legalHold,
          ),
          isNull,
        );
        await EnterpriseRetentionLegalHoldEngine.placeLegalHold(
          businessId: bizId,
          caseReference: 'CASE-AUDIT-2027',
          recordReference: doc.documentNumber,
          reason: 'Statutory tax investigation',
          placedBy: compliance.userName,
        );

        // Edit & soft-delete are both blocked while Legal Hold is active
        expect(
          DocumentRepository.instance.saveNewVersion(
            user: controller,
            documentId: doc.id,
            updatedPlainText: 'Modified text',
            changeSummary: 'Attempted edit under hold',
          ),
          contains('LEGAL HOLD'),
        );
        expect(
          DocumentRepository.instance.moveToRecycleBin(
            user: compliance,
            documentId: doc.id,
          ),
          contains('LEGAL HOLD'),
        );

        // Reload retention holds from Hive disk and verify hold persists
        EnterpriseRetentionLegalHoldEngine.resetForTesting();
        await EnterpriseRetentionLegalHoldEngine.hydrateFromDisk();
        expect(
          EnterpriseRetentionLegalHoldEngine.isRecordUnderHold(
            bizId,
            doc.documentNumber,
          ),
          isTrue,
        );
      });
    },
  );
}
