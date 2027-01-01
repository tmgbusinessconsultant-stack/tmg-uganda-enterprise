import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/enterprise_document_governance_service.dart';

void main() {
  tearDown(() {
    RetentionPolicyTemplate.resetToDefaults();
  });
  group('P3.5 Enterprise Compliance Hardening', () {
    test(
      '1. Tamper-Evident SHA-256 Hash-Chained Audit Log detects tampering',
      () {
        final gov = EnterpriseDocumentGovernanceService();
        final doc = TmgVaultDocument(
          id: 'doc_audit_01',
          ownerId: 'biz_01',
          scope: 'business',
          title: 'Board Resolution 2026',
        );
        gov.recordAudit(
          tierKey: 'enterprise',
          entityId: doc.id,
          entityType: 'document',
          action: 'DocumentCreated',
          performedBy: 'director_1',
        );
        gov.applySignatureStamp(
          tierKey: 'enterprise',
          document: doc,
          signerId: 'director_1',
          signerName: 'Daniel Ssenkubuge',
        );
        expect(gov.auditLog.length, 2);
        expect(gov.auditLog.first.previousHash, AuditEntry.genesisHash);
        expect(gov.auditLog[1].previousHash, gov.auditLog[0].entryHash);
        expect(gov.verifyAuditChain(), isTrue);
        // Simulate forged entry with broken hash
        final forged = AuditEntry(
          id: gov.auditLog[1].id,
          entityId: doc.id,
          entityType: 'document',
          action: 'DocumentDeleted',
          performedBy: 'attacker',
          timestamp: gov.auditLog[1].timestamp,
          previousHash: gov.auditLog[0].entryHash,
          entryHash: gov
              .auditLog[1]
              .entryHash, // stale hash does not match forged action
        );
        expect(forged.hasValidHash(), isFalse);
      },
    );
    test('2. Role-Based Workflow Permissions & Self-Approval Segregation of Duties', () {
      final gov = EnterpriseDocumentGovernanceService();
      final doc = TmgVaultDocument(
        id: 'doc_sop_02',
        ownerId: 'biz_01',
        scope: 'business',
        title: 'Treasury Payment SOP',
      );
      final sub = gov.submitForApproval(
        tierKey: 'business',
        document: doc,
        submittedBy: 'alice_initiator',
        actorRole: WorkflowRole.initiator,
      );
      expect(sub.success, isTrue);
      // Initiator cannot move to in_review or approve
      final badReview = gov.transitionWorkflow(
        tierKey: 'business',
        workflowId: sub.data!.id,
        nextStatus: 'in_review',
        actorId: 'alice_initiator',
        actorRole: WorkflowRole.initiator,
      );
      expect(badReview.success, isFalse);
      // Reviewer moves to in_review
      final goodReview = gov.transitionWorkflow(
        tierKey: 'business',
        workflowId: sub.data!.id,
        nextStatus: 'in_review',
        actorId: 'bob_reviewer',
        actorRole: WorkflowRole.reviewer,
      );
      expect(goodReview.success, isTrue);
      // Self-approval blocked even if submitter holds Approver role
      final selfApprove = gov.transitionWorkflow(
        tierKey: 'business',
        workflowId: sub.data!.id,
        nextStatus: 'approved',
        actorId: 'alice_initiator',
        actorRole: WorkflowRole.approver,
      );
      expect(selfApprove.success, isFalse);
      expect(selfApprove.error, contains('Segregation of duties'));
      // Independent Approver succeeds
      final approved = gov.transitionWorkflow(
        tierKey: 'business',
        workflowId: sub.data!.id,
        nextStatus: 'approved',
        actorId: 'carol_cfo',
        actorRole: WorkflowRole.approver,
      );
      expect(approved.success, isTrue);
      expect(approved.data!.approvedBy, 'carol_cfo');
    });
    test('3. Configurable Jurisdiction Retention Templates (QA vs UG vs Platform Config)', () {
      // Built-in Qatar (10-year tax) vs Uganda (5-year tax)
      final qaTax = RetentionPolicyTemplate.tax(jurisdiction: 'QA');
      final ugTax = RetentionPolicyTemplate.tax(jurisdiction: 'UG');
      expect(qaTax.retentionYears, 10);
      expect(ugTax.retentionYears, 5);
      // Dynamic platform_config override
      RetentionPolicyTemplate.applyPlatformRetentionConfig({
        'jurisdictions': {
          'QA': {'tax': 12},
        },
      });
      expect(
        RetentionPolicyTemplate.tax(jurisdiction: 'QA').retentionYears,
        12,
      );
    });
    test(
      '4. Immutable Document Versioning & MVP Signature Stamp Classification',
      () {
        final gov = EnterpriseDocumentGovernanceService();
        final v1Doc = TmgVaultDocument(
          id: 'doc_contract_v',
          ownerId: 'biz_01',
          scope: 'business',
          title: 'Master Services Agreement',
          extractedText: 'Clause 1: Payment Net 30.',
        );
        final v1 = gov.createDocumentVersion(
          tierKey: 'business',
          document: v1Doc,
          createdBy: 'legal_1',
          changeSummary: 'Initial draft',
        );
        expect(v1.success, isTrue);
        expect(v1.data!.versionNumber, 1);
        final v2Doc = v1Doc.copyWith(
          extractedText: 'Clause 1: Payment Net 15.',
        );
        final v2 = gov.createDocumentVersion(
          tierKey: 'business',
          document: v2Doc,
          createdBy: 'legal_2',
          changeSummary: 'Updated payment terms to Net 15',
        );
        expect(v2.success, isTrue);
        expect(v2.data!.versionNumber, 2);
        expect(v2.data!.contentHash, isNot(v1.data!.contentHash));
        expect(gov.versionsForDocument(v1Doc.id).length, 2);
        final sig = gov.applySignatureStamp(
          tierKey: 'business',
          document: v2Doc,
          signerId: 'ceo_1',
          signerName: 'Daniel Ssenkubuge',
        );
        expect(sig.success, isTrue);
        expect(
          sig.data!.signatureClassification,
          DocumentSignature.mvpSignatureClassification,
        );
        expect(gov.verifyAuditChain(), isTrue);
      },
    );
  });
}
