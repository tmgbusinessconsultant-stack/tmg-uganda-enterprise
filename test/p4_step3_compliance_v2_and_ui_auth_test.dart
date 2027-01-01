import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/vault/widgets/document_review_governance_sheet.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/enterprise_collaboration_service.dart';
import 'package:tmg_app/services/governance/enterprise_document_governance_service.dart';

import 'helpers/test_app_harness.dart';

void main() {
  group('P4 Step 3: Compliance Exports v2, Activity Timeline & Vault UI Authorization', () {
    test('1. Compliance Export v2 includes Permission Snapshot, External Review History & Unified Timeline', () {
      final gov = EnterpriseDocumentGovernanceService();
      final collab = EnterpriseCollaborationService();
      final doc = TmgVaultDocument(
        id: 'doc_comp_v2',
        ownerId: 'owner_alice',
        scope: 'business',
        title: 'Board Audit Charter 2026',
        extractedText: 'Charter Section 1: Internal Controls',
      );
      gov.createDocumentVersion(
        tierKey: 'enterprise',
        document: doc,
        createdBy: 'owner_alice',
        changeSummary: 'v1 approved draft',
      );
      final invite = collab.createExternalReviewerSession(
        tierKey: 'enterprise',
        document: doc,
        reviewerEmail: 'ext_auditor@pwc.example',
        reviewerName: 'PwC External Auditor',
        grantedBy: 'owner_alice',
        governance: gov,
      );
      collab.addComment(
        tierKey: 'enterprise',
        document: doc,
        versionNumber: 1,
        authorId: 'anon',
        authorName: 'PwC External Auditor',
        text: 'Verified control matrix alignment.',
        magicLinkToken: invite.data!.oneTimeMagicToken,
        governance: gov,
      );
      final permSnapshot = collab.effectivePermissions(
        document: doc,
        actorId: 'anon',
        magicLinkToken: invite.data!.oneTimeMagicToken,
      );
      final jsonStr = EnterpriseCollaborationService.buildComplianceExportJson(
        document: doc,
        governance: gov,
        shareGrants: collab.allGrants,
        comments: collab.allComments,
        permissionSnapshot: permSnapshot,
        exportedBy: 'owner_alice',
      );
      final packet = jsonDecode(jsonStr) as Map<String, dynamic>;
      expect(packet['schemaVersion'], 'tmg_compliance_export_v2');
      expect(packet['auditChainVerified'], isTrue);
      expect(
        (packet['permissionSnapshot'] as Map)['source'],
        'external_magic_link',
      );
      expect((packet['externalReviewerHistory'] as List).length, 1);
      expect((packet['comments'] as List).length, 1);
      expect(
        (packet['activityTimeline'] as List).length,
        greaterThanOrEqualTo(5),
      );
    });
    testWidgets(
      '2. DocumentReviewGovernanceSheet enforces UI controls for Viewer, External Reviewer & Owner',
      (tester) async {
        final gov = EnterpriseDocumentGovernanceService();
        final collab = EnterpriseCollaborationService();
        final doc = TmgVaultDocument(
          id: 'doc_ui_auth_1',
          ownerId: 'owner_alice',
          scope: 'business',
          title: 'Q4 Merger Term Sheet',
          folder: 'Contracts',
        );
        final invite = collab.createExternalReviewerSession(
          tierKey: 'enterprise',
          document: doc,
          reviewerEmail: 'counsel@external.example',
          reviewerName: 'External M&A Counsel',
          grantedBy: 'owner_alice',
          governance: gov,
        );
        // Case A: Unauthorized stranger sees Access Denied
        await tester.pumpWidget(
          wrapTestableWidget(
            DocumentReviewGovernanceSheet(
              document: doc,
              tierKey: 'enterprise',
              actorId: 'random_stranger',
              collaborationService: collab,
              governanceService: gov,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Access Denied'), findsOneWidget);
        // Case B: External reviewer sees Review Banner + Comment button, NO Edit/Share/Delete
        await tester.pumpWidget(
          wrapTestableWidget(
            DocumentReviewGovernanceSheet(
              document: doc,
              tierKey: 'enterprise',
              actorId: 'anon_ext',
              magicLinkToken: invite.data!.oneTimeMagicToken,
              collaborationService: collab,
              governanceService: gov,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('External Reviewer Mode'), findsOneWidget);
        expect(find.textContaining('Comment (0)'), findsOneWidget);
        expect(find.text('Edit'), findsNothing);
        expect(find.text('Share'), findsNothing);
        expect(find.text('Delete'), findsNothing);
        // Case C: Owner sees Edit, Share, Delete & Comment controls
        await tester.pumpWidget(
          wrapTestableWidget(
            DocumentReviewGovernanceSheet(
              document: doc,
              tierKey: 'enterprise',
              actorId: 'owner_alice',
              collaborationService: collab,
              governanceService: gov,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Edit'), findsOneWidget);
        expect(find.text('Share'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
      },
    );
  });
}
