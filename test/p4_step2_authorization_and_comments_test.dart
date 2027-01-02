import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/enterprise_collaboration_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/enterprise_collaboration_service.dart';
import 'package:tmg_app/services/governance/enterprise_document_governance_service.dart';

void main() {
  group(
    'P4 Step 2: Permission Engine, External Magic Links & Document Comments',
    () {
      test('1. Centralized PermissionCheckResult & effectivePermissions() provenance', () {
        final collab = EnterpriseCollaborationService();
        final doc = TmgVaultDocument(
          id: 'doc_perm_1',
          ownerId: 'owner_alice',
          scope: 'business',
          title: 'Treasury Policy 2026',
        );
        // Unshared user has zero access
        final stranger = collab.checkAccess(
          document: doc,
          actorId: 'stranger_bob',
        );
        expect(stranger.canView, isFalse);
        expect(stranger.canEdit, isFalse);
        expect(stranger.source, 'none');
        // Owner has full access with source == 'owner'
        final ownerEff = collab.effectivePermissions(
          document: doc,
          actorId: 'owner_alice',
        );
        expect(ownerEff['source'], 'owner');
        expect(ownerEff['canDelete'], isTrue);
        // Administrator role override
        final adminEff = collab.effectivePermissions(
          document: doc,
          actorId: 'admin_dana',
          actorRole: WorkflowRole.administrator,
        );
        expect(adminEff['source'], 'administrator_role');
        expect(adminEff['canShare'], isTrue);
        // Grant Viewer -> Commenter -> Editor and verify exact boundaries
        collab.shareDocument(
          tierKey: 'business',
          document: doc,
          recipientId: 'viewer_sam',
          recipientName: 'Sam Viewer',
          grantedBy: 'owner_alice',
          accessLevel: ShareAccessLevel.viewer,
        );
        final viewerCheck = collab.checkAccess(
          document: doc,
          actorId: 'viewer_sam',
        );
        expect(viewerCheck.canView, isTrue);
        expect(viewerCheck.canComment, isFalse);
        expect(viewerCheck.canEdit, isFalse);
        expect(viewerCheck.source, 'share_grant');
        collab.shareDocument(
          tierKey: 'business',
          document: doc,
          recipientId: 'editor_lee',
          recipientName: 'Lee Editor',
          grantedBy: 'owner_alice',
          accessLevel: ShareAccessLevel.editor,
        );
        final editorCheck = collab.checkAccess(
          document: doc,
          actorId: 'editor_lee',
        );
        expect(editorCheck.canEdit, isTrue);
        expect(editorCheck.canShare, isFalse);
        expect(editorCheck.canDelete, isFalse);
      });
      test('2. External Reviewer Magic Link: SHA-256 token hash only & hard-blocked mutations', () {
        final gov = EnterpriseDocumentGovernanceService();
        final collab = EnterpriseCollaborationService();
        final doc = TmgVaultDocument(
          id: 'doc_ext_1',
          ownerId: 'owner_alice',
          scope: 'business',
          title: 'SOC2 Type II Evidence Package',
        );
        final invite = collab.createExternalReviewerSession(
          tierKey: 'enterprise',
          document: doc,
          reviewerEmail: 'auditor@deloitte.example',
          reviewerName: 'External Lead Auditor',
          grantedBy: 'owner_alice',
          validFor: const Duration(hours: 24),
          governance: gov,
        );
        expect(invite.success, isTrue);
        final rawToken = invite.data!.oneTimeMagicToken;
        // Raw token is NEVER stored on the grant; only its SHA-256 hash
        expect(invite.data!.grant.magicTokenHash, isNotNull);
        expect(invite.data!.grant.magicTokenHash, isNot(contains(rawToken)));
        // Valid magic token resolves external reviewer permissions (view + comment only)
        final extAccess = collab.checkAccess(
          document: doc,
          actorId: 'anonymous_session',
          magicLinkToken: rawToken,
        );
        expect(extAccess.canView, isTrue);
        expect(extAccess.canComment, isTrue);
        expect(extAccess.isExternalReviewer, isTrue);
        expect(extAccess.source, 'external_magic_link');
        // Service-level hard blocks on all mutating / governance actions for external reviewer
        expect(
          collab
              .updateDocumentAuthorized(
                tierKey: 'enterprise',
                document: doc,
                actorId: 'anonymous_session',
                magicLinkToken: rawToken,
                newTitle: 'Tampered Title',
              )
              .success,
          isFalse,
        );
        expect(
          collab
              .createVersionAuthorized(
                tierKey: 'enterprise',
                document: doc,
                actorId: 'anonymous_session',
                magicLinkToken: rawToken,
                governance: gov,
              )
              .success,
          isFalse,
        );
        expect(
          collab
              .applySignatureAuthorized(
                tierKey: 'enterprise',
                document: doc,
                actorId: 'anonymous_session',
                signerName: 'External Auditor',
                magicLinkToken: rawToken,
                governance: gov,
              )
              .success,
          isFalse,
        );
        expect(
          collab
              .submitWorkflowAuthorized(
                tierKey: 'enterprise',
                document: doc,
                actorId: 'anonymous_session',
                magicLinkToken: rawToken,
                governance: gov,
              )
              .success,
          isFalse,
        );
        expect(
          collab
              .deleteDocumentAuthorized(
                document: doc,
                actorId: 'anonymous_session',
                magicLinkToken: rawToken,
                governance: gov,
              )
              .success,
          isFalse,
        );
      });
      test(
        '3. Version-Bound Document Comments & Full Hash-Chained Audit Trail',
        () {
          final gov = EnterpriseDocumentGovernanceService();
          final collab = EnterpriseCollaborationService();
          final doc = TmgVaultDocument(
            id: 'doc_cmt_1',
            ownerId: 'owner_alice',
            scope: 'business',
            title: 'Vendor SLA v1',
          );
          final invite = collab.createExternalReviewerSession(
            tierKey: 'business',
            document: doc,
            reviewerEmail: 'counsel@partner.example',
            reviewerName: 'Partner Counsel',
            grantedBy: 'owner_alice',
            governance: gov,
          );
          // External reviewer posts a comment bound to version 1
          final c1 = collab.addComment(
            tierKey: 'business',
            document: doc,
            versionNumber: 1,
            authorId: 'anonymous_session',
            authorName: 'Partner Counsel',
            text: 'Please clarify the 99.9% uptime credit cap in Section 4.',
            magicLinkToken: invite.data!.oneTimeMagicToken,
            governance: gov,
          );
          expect(c1.success, isTrue);
          expect(c1.data!.isExternal, isTrue);
          expect(c1.data!.versionNumber, 1);
          // Author edits own comment
          final edited = collab.editComment(
            tierKey: 'business',
            commentId: c1.data!.id,
            actorId: 'counsel@partner.example',
            newText:
                'Please clarify the 99.95% uptime credit cap in Section 4.',
            governance: gov,
          );
          expect(edited.success, isTrue);
          expect(edited.data!.text, contains('99.95%'));
          // Owner deletes comment cleanly (soft delete preserving audit trail)
          final deleted = collab.deleteComment(
            tierKey: 'business',
            commentId: c1.data!.id,
            actorId: 'owner_alice',
            actorRole: WorkflowRole.administrator,
            governance: gov,
          );
          expect(deleted.success, isTrue);
          expect(collab.activeCommentsForDocument(doc.id), isEmpty);
          expect(gov.verifyAuditChain(), isTrue);
        },
      );
    },
  );
}
