import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/enterprise_document_governance_service.dart';
import 'package:tmg_app/services/governance/tmg_dynamic_quota_service.dart';

void main() {
  tearDown(() {
    TmgDynamicQuotaService.resetToDefaults();
  });
  group('P3 Enterprise Governance & Compliance', () {
    test('1. Dynamic pricing_v2 Feature Gates across Personal Free, Premium, Business & Enterprise', () {
      final free = TmgDynamicQuotaService.resolveTier('personal_free');
      expect(free.workflowsEnabled, isFalse);
      expect(free.eSignatureEnabled, isFalse);
      expect(free.retentionPoliciesEnabled, isFalse);
      expect(free.hasAuditTrail, isFalse);
      final premium = TmgDynamicQuotaService.resolveTier('personal_premium');
      expect(premium.workflowsEnabled, isFalse);
      expect(premium.eSignatureEnabled, isFalse);
      expect(premium.retentionPoliciesEnabled, isTrue);
      expect(premium.retentionPolicyLevel, 'basic');
      expect(premium.auditTrailLevel, 'basic');
      final business = TmgDynamicQuotaService.resolveTier('business');
      expect(business.workflowsEnabled, isTrue);
      expect(business.eSignatureEnabled, isTrue);
      expect(business.retentionPoliciesEnabled, isTrue);
      expect(business.hasAuditTrail, isTrue);
      expect(business.legalHoldEnabled, isFalse);
      final enterprise = TmgDynamicQuotaService.resolveTier('enterprise');
      expect(enterprise.workflowsEnabled, isTrue);
      expect(enterprise.eSignatureEnabled, isTrue);
      expect(enterprise.retentionPoliciesEnabled, isTrue);
      expect(enterprise.legalHoldEnabled, isTrue);
      expect(enterprise.hasImmutableAuditLog, isTrue);
      // Verify remote platform_config/pricing_v2 dynamic override
      TmgDynamicQuotaService.applyPlatformPricingConfig({
        'tiers': {
          'personal_premium': {
            'displayName': 'Personal Premium',
            'monthlyPriceUsd': 9,
            'yearlyPriceUsd': 90,
            'maxDocuments': -1,
            'maxScansPerMonth': -1,
            'maxFileSizeMb': 100,
            'aiAssistantEnabled': true,
            'workflowApprovals': true,
            'esignatures': true,
            'retentionPolicies': 'basic',
            'auditTrail': 'basic',
          },
        },
      });
      final overridden = TmgDynamicQuotaService.resolveTier('personal_premium');
      expect(overridden.workflowsEnabled, isTrue);
      expect(overridden.eSignatureEnabled, isTrue);
    });
    test('2. Approval Workflow Lifecycle & Tier Gating (draft -> submitted -> in_review -> approved -> archived)', () {
      final gov = EnterpriseDocumentGovernanceService();
      final doc = TmgVaultDocument(
        id: 'doc_contract_01',
        ownerId: 'biz_001',
        scope: 'business',
        title: 'Vendor MSA 2026',
        folder: 'Contracts',
      );
      // Blocked on Personal Free
      final freeAttempt = gov.submitForApproval(
        tierKey: 'personal_free',
        document: doc,
        submittedBy: 'user_1',
      );
      expect(freeAttempt.success, isFalse);
      expect(freeAttempt.requiredUpgradeTier, 'business');
      // Allowed on Business
      final sub = gov.submitForApproval(
        tierKey: 'business',
        document: doc,
        submittedBy: 'ops_lead',
        comments: 'Ready for legal & executive sign-off',
      );
      expect(sub.success, isTrue);
      expect(sub.data!.status, 'submitted');
      final review = gov.transitionWorkflow(
        tierKey: 'business',
        workflowId: sub.data!.id,
        nextStatus: 'in_review',
        actorId: 'legal_counsel',
      );
      expect(review.success, isTrue);
      expect(review.data!.status, 'in_review');
      final approved = gov.transitionWorkflow(
        tierKey: 'business',
        workflowId: sub.data!.id,
        nextStatus: 'approved',
        actorId: 'ceo_admin',
      );
      expect(approved.success, isTrue);
      expect(approved.data!.status, 'approved');
      expect(approved.data!.approvedBy, 'ceo_admin');
      final archived = gov.transitionWorkflow(
        tierKey: 'business',
        workflowId: sub.data!.id,
        nextStatus: 'archived',
        actorId: 'ceo_admin',
      );
      expect(archived.success, isTrue);
      expect(archived.data!.status, 'archived');
      // Verify immutable audit entries recorded
      final trail = gov.auditTrailForEntity(doc.id);
      expect(trail.map((e) => e.action).toList(), [
        'DocumentSubmitted',
        'WorkflowUpdated',
        'DocumentApproved',
        'WorkflowUpdated',
      ]);
    });
    test('3. MVP Electronic Signature Stamp & Tamper-Evident Hash', () {
      final gov = EnterpriseDocumentGovernanceService();
      final doc = TmgVaultDocument(
        id: 'doc_nda_99',
        ownerId: 'biz_001',
        scope: 'business',
        title: 'Client NDA',
        extractedText:
            'Mutual Non-Disclosure Agreement between TMG and Client.',
      );
      final blocked = gov.applySignatureStamp(
        tierKey: 'personal_premium',
        document: doc,
        signerId: 'u1',
        signerName: 'Daniel Ssenkubuge',
      );
      expect(blocked.success, isFalse);
      final signed = gov.applySignatureStamp(
        tierKey: 'business',
        document: doc,
        signerId: 'u1',
        signerName: 'Daniel Ssenkubuge',
        ipAddress: '192.168.1.10',
      );
      expect(signed.success, isTrue);
      expect(signed.data!.signatureHash, startsWith('SIG-'));
      expect(gov.auditTrailForEntity(doc.id).last.action, 'DocumentSigned');
    });
    test('4. Retention Policies (7-yr Tax, 10-yr HR, 6-yr Contract) & Legal Hold Deletion Lock', () {
      final gov = EnterpriseDocumentGovernanceService();
      final taxDoc = TmgVaultDocument(
        id: 'doc_tax_2026',
        ownerId: 'biz_001',
        scope: 'business',
        title: 'FY2026 Corporate Tax Return',
        folder: 'Tax',
        createdAt: DateTime(2026, 3, 15),
      );
      final applied = gov.applyRetentionPolicy(
        tierKey: 'business',
        document: taxDoc,
        policy: RetentionPolicy.taxDocuments,
        appliedBy: 'cfo_admin',
      );
      expect(applied.success, isTrue);
      // Cannot delete inside 7-year window (e.g., year 2030)
      final delete2030 = gov.canDeleteDocument(
        document: taxDoc,
        atTime: DateTime(2030, 6, 1),
      );
      expect(delete2030.success, isFalse);
      expect(delete2030.error, contains('7-year retention'));
      // Allowed after 7-year window expires (year 2034)
      final delete2034 = gov.canDeleteDocument(
        document: taxDoc,
        atTime: DateTime(2034, 1, 1),
      );
      expect(delete2034.success, isTrue);
      // Legal Hold requires Enterprise tier and blocks deletion indefinitely
      final holdBlockedOnBiz = gov.applyRetentionPolicy(
        tierKey: 'business',
        document: taxDoc,
        policy: RetentionPolicy.hrRecords.copyWith(legalHoldEnabled: true),
        appliedBy: 'cfo_admin',
      );
      expect(holdBlockedOnBiz.success, isFalse);
      final holdAppliedEnterprise = gov.applyRetentionPolicy(
        tierKey: 'enterprise',
        document: taxDoc,
        policy: RetentionPolicy.hrRecords.copyWith(legalHoldEnabled: true),
        appliedBy: 'general_counsel',
      );
      expect(holdAppliedEnterprise.success, isTrue);
      final deleteUnderHold = gov.canDeleteDocument(
        document: taxDoc,
        atTime: DateTime(2050, 1, 1),
      );
      expect(deleteUnderHold.success, isFalse);
      expect(deleteUnderHold.error, contains('Legal Hold'));
    });
  });
}
