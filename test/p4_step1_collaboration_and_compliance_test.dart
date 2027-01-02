import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/enterprise_collaboration_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/enterprise_collaboration_service.dart';
import 'package:tmg_app/services/governance/enterprise_document_governance_service.dart';

void main() {
  group('P4 Step 1: Version Diff, Scoped Sharing & Compliance Export', () {
    test('1. Redline Version Comparison computes exact added, removed & unchanged lines', () {
      final v1 = DocumentVersion(
        id: 'v1',
        documentId: 'doc_msa_1',
        versionNumber: 1,
        title: 'Vendor MSA Draft',
        extractedText: 'Clause 1: Scope of Work\nClause 2: Payment Net 30\nClause 3: Confidentiality',
        createdBy: 'legal_1',
      );
      final v2 = DocumentVersion(
        id: 'v2',
        documentId: 'doc_msa_1',
        versionNumber: 2,
        title: 'Vendor MSA Final',
        extractedText: 'Clause 1: Scope of Work\nClause 2: Payment Net 15\nClause 3: Confidentiality\nClause 4: Governing Law Qatar',
        createdBy: 'legal_2',
      );
      final diff = EnterpriseCollaborationService.compareVersions(
        older: v1,
        newer: v2,
      );
      expect(diff.titleChanged, isTrue);
      expect(diff.unchangedCount, 2);
      expect(diff.removedCount, 1);
      expect(diff.addedCount, 2);
      expect(
        diff.lines.any(
          (l) => l.operation == 'removed' && l.text.contains('Net 30'),
        ),
        isTrue,
      );
      expect(
        diff.lines.any(
          (l) =>
              l.operation == 'added' && l.text.contains('Governing Law Qatar'),
        ),
        isTrue,
      );
    });
    test(
      '2. Scoped Document Sharing, Time-Boxed External Reviewers & Revocation',
      () {
        final gov = EnterpriseDocumentGovernanceService();
        final collab = EnterpriseCollaborationService();
        final doc = TmgVaultDocument(
          id: 'doc_audit_pack',
          ownerId: 'biz_01',
          scope: 'business',
          title: 'FY2026 External Audit Pack',
        );
        // External reviewer blocked on Personal Free
        final blocked = collab.shareDocument(
          tierKey: 'personal_free',
          document: doc,
          recipientId: 'auditor@kpmg.example',
          recipientName: 'External Auditor',
          grantedBy: 'cfo_1',
          granterRole: WorkflowRole.administrator,
          accessLevel: ShareAccessLevel.externalReviewer,
          isExternalReviewer: true,
          governance: gov,
        );
        expect(blocked.success, isFalse);
        // Allowed on Business with 7-day expiration
        final shared = collab.shareDocument(
          tierKey: 'business',
          document: doc,
          recipientId: 'auditor@kpmg.example',
          recipientName: 'External Auditor',
          grantedBy: 'cfo_1',
          granterRole: WorkflowRole.administrator,
          accessLevel: ShareAccessLevel.externalReviewer,
          isExternalReviewer: true,
          validFor: const Duration(days: 7),
          governance: gov,
        );
        expect(shared.success, isTrue);
        expect(collab.activeGrantsForDocument(doc.id).length, 1);
        // Expired after 8 days
        final futureTime = DateTime.now().add(const Duration(days: 8));
        expect(
          collab.activeGrantsForDocument(doc.id, atTime: futureTime),
          isEmpty,
        );
        // Explicit revocation immediately invalidates active grant
        final revoked = collab.revokeShareGrant(
          tierKey: 'business',
          grantId: shared.data!.id,
          revokedBy: 'cfo_1',
          governance: gov,
        );
        expect(revoked.success, isTrue);
        expect(collab.activeGrantsForDocument(doc.id), isEmpty);
        expect(gov.verifyAuditChain(), isTrue);
      },
    );
    test('3. Verifiable JSON Compliance Export Packet includes SHA-256 integrity seal', () {
      final gov = EnterpriseDocumentGovernanceService();
      final collab = EnterpriseCollaborationService();
      final doc = TmgVaultDocument(
        id: 'doc_iso_policy',
        ownerId: 'biz_01',
        scope: 'business',
        title: 'ISO 9001 Quality Manual',
        extractedText: 'Section 1: Quality Management System',
      );
      gov.createDocumentVersion(
        tierKey: 'enterprise',
        document: doc,
        createdBy: 'quality_mgr',
        changeSummary: 'Baseline release',
      );
      gov.applyRetentionPolicy(
        tierKey: 'enterprise',
        document: doc,
        policy: RetentionPolicyTemplate.contracts(jurisdiction: 'QA'),
        appliedBy: 'compliance_officer',
      );
      gov.applySignatureStamp(
        tierKey: 'enterprise',
        document: doc,
        signerId: 'ceo_1',
        signerName: 'Daniel Ssenkubuge',
      );
      final grant = collab.shareDocument(
        tierKey: 'enterprise',
        document: doc,
        recipientId: 'iso_assessor@example.com',
        recipientName: 'ISO Lead Assessor',
        grantedBy: 'compliance_officer',
        granterRole: WorkflowRole.administrator,
        accessLevel: ShareAccessLevel.externalReviewer,
        isExternalReviewer: true,
        governance: gov,
      );
      final exportJson =
          EnterpriseCollaborationService.buildComplianceExportJson(
            document: doc,
            governance: gov,
            shareGrants: [grant.data!],
            exportedBy: 'compliance_officer',
          );
      final parsed = jsonDecode(exportJson) as Map<String, dynamic>;
      expect(parsed['schemaVersion'], 'tmg_compliance_export_v2');
      expect(parsed['auditChainVerified'], isTrue);
      expect((parsed['packetSha256'] as String).length, 64);
      expect((parsed['versions'] as List).length, 1);
      expect((parsed['signatures'] as List).length, 1);
      expect((parsed['shareGrants'] as List).length, 1);
      expect((parsed['auditTrail'] as List).length, 4);
    });
  });
}
