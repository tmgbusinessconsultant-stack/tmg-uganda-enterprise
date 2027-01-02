import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/enterprise_workspace_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/enterprise_document_governance_service.dart';
import 'package:tmg_app/services/governance/enterprise_workspace_matrix_service.dart';

void main() {
  group(
    'P4 Step 4: Collaboration Spaces, Approval Matrix & ISO/SOC2/GDPR Packs',
    () {
      test('1. SharePoint-Style Department Collaboration Spaces & Member Role Management', () {
        final gov = EnterpriseDocumentGovernanceService();
        final ws = EnterpriseWorkspaceMatrixService();
        final created = ws.createCollaborationSpace(
          tierKey: 'business',
          tenantId: 'tenant_qatar_01',
          name: 'Treasury & Procurement Hub',
          department: 'Finance',
          createdBy: 'cfo_admin',
          defaultFolders: const [
            'Budgets',
            'Vendor Contracts',
            'Audit Reports',
          ],
          governance: gov,
        );
        expect(created.success, isTrue);
        expect(created.data!.defaultFolders.length, 3);
        expect(
          created.data!.memberRoles['cfo_admin'],
          SpaceMemberRole.spaceAdmin,
        );
        final unauthorized = ws.assignSpaceMember(
          tierKey: 'business',
          spaceId: created.data!.id,
          actorId: 'random_user',
          targetUserId: 'analyst_1',
          role: SpaceMemberRole.contributor,
          governance: gov,
        );
        expect(unauthorized.success, isFalse);
        final assigned = ws.assignSpaceMember(
          tierKey: 'business',
          spaceId: created.data!.id,
          actorId: 'cfo_admin',
          targetUserId: 'analyst_1',
          role: SpaceMemberRole.contributor,
          governance: gov,
        );
        expect(assigned.success, isTrue);
        expect(
          assigned.data!.memberRoles['analyst_1'],
          SpaceMemberRole.contributor,
        );
        expect(gov.verifyAuditChain(), isTrue);
      });
      test('2. Multi-Stage Amount-Threshold Approval Matrix (Over USD 10k requires CFO + CEO)', () {
        final gov = EnterpriseDocumentGovernanceService();
        final ws = EnterpriseWorkspaceMatrixService();
        final doc = TmgVaultDocument(
          id: 'doc_capex_50k',
          ownerId: 'tenant_qatar_01',
          scope: 'business',
          title: 'Cloud Infrastructure CapEx USD 45,000',
        );
        final sub = gov.submitForApproval(
          tierKey: 'enterprise',
          document: doc,
          submittedBy: 'it_director',
          actorRole: WorkflowRole.initiator,
        );
        expect(sub.success, isTrue);
        final wfId = sub.data!.id;
        final matrix = ws.initializeWorkflowMatrix(
          workflowId: wfId,
          amountUsd: 45000.0,
        );
        expect(matrix.matchedRule.requiredApproverCount, 2);
        expect(matrix.matchedRule.requiredApproverTitles, ['CFO', 'CEO']);
        final step1 = ws.recordMatrixApprovalSignOff(
          tierKey: 'enterprise',
          workflowId: wfId,
          actorId: 'cfo_user',
          actorTitle: 'CFO',
          governance: gov,
        );
        expect(step1.success, isTrue);
        expect(step1.data!.isSatisfied, isFalse);
        expect(step1.data!.missingTitles, ['CEO']);
        expect(
          gov.workflows.firstWhere((w) => w.id == wfId).status,
          'submitted',
        );
        final dup = ws.recordMatrixApprovalSignOff(
          tierKey: 'enterprise',
          workflowId: wfId,
          actorId: 'cfo_user',
          actorTitle: 'CEO',
          governance: gov,
        );
        expect(dup.success, isFalse);
        final step2 = ws.recordMatrixApprovalSignOff(
          tierKey: 'enterprise',
          workflowId: wfId,
          actorId: 'ceo_user',
          actorTitle: 'CEO',
          governance: gov,
        );
        expect(step2.success, isTrue);
        expect(step2.data!.isSatisfied, isTrue);
        expect(
          gov.workflows.firstWhere((w) => w.id == wfId).status,
          'approved',
        );
        expect(gov.verifyAuditChain(), isTrue);
      });
      test(
        '3. Cross-Tenant Compliance Packs (ISO 9001, ISO 45001, SOC2, GDPR)',
        () {
          final gov = EnterpriseDocumentGovernanceService();
          final ws = EnterpriseWorkspaceMatrixService();
          for (final pack in ComplianceStandardPack.allPacks) {
            final res = ws.provisionCompliancePack(
              tierKey: 'enterprise',
              tenantId: 'tenant_global_01',
              pack: pack,
              provisionedBy: 'compliance_lead',
              governance: gov,
            );
            expect(res.success, isTrue);
            expect(res.data!.defaultFolders, pack.requiredFolders);
          }
          expect(
            ws.appliedCompliancePacksForTenant('tenant_global_01'),
            containsAll(['ISO_9001', 'ISO_45001', 'SOC2', 'GDPR']),
          );
          expect(ws.spacesForTenant('tenant_global_01').length, 4);
          expect(gov.verifyAuditChain(), isTrue);
        },
      );
    },
  );
}
