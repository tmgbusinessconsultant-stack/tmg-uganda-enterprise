import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/vault/widgets/enterprise_document_detail_screen.dart';
import 'package:tmg_app/models/auth_session_context.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/tenant_governance_repository.dart';

import 'helpers/test_app_harness.dart';

void main() {
  group(
    'P6.3 Real Vault UX + P6.4 Threaded Comments & Inline Redline Viewer',
    () {
      late Directory tempDir;
      setUp(() async {
        tempDir = await Directory.systemTemp.createTemp('tmg_p6_34_');
        await Hive.close();
        Hive.init(tempDir.path);
      });
      tearDown(() async {
        await Hive.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
      test('1. Threaded Comments (parentCommentId, mentions & resolution) persist in Hive', () async {
        final repo = TenantGovernanceRepository(hiveBoxName: 'p64_threads_box');
        await repo.rehydrateFromStorage();
        final auditorSession = AuthSessionContext(
          uid: 'ext_auditor@kpmg.example',
          tenantId: 'tenant_qatar_01',
          displayName: 'External Auditor',
          isExternal: true,
        );
        final managerSession = AuthSessionContext(
          uid: 'uid_compliance_mgr',
          tenantId: 'tenant_qatar_01',
          displayName: 'Nadia Compliance',
          roles: {'administrator'},
          tierKey: 'enterprise',
        );
        final doc = TmgVaultDocument(
          id: 'doc_soc2_controls',
          ownerId: managerSession.uid,
          scope: 'business',
          tenantId: 'tenant_qatar_01',
          title: 'SOC2 Access Control Matrix',
        );
        final rootRes = await repo.addComment(
          session: auditorSession,
          document: doc,
          versionNumber: 1,
          text: 'Please attach Q4 IAM access review evidence.',
          mentions: ['uid_compliance_mgr'],
        );
        expect(rootRes.success, isTrue);
        final replyRes = await repo.addComment(
          session: managerSession,
          document: doc,
          versionNumber: 1,
          parentCommentId: rootRes.data!.id,
          text: 'Attached in Evidence Folder B.',
        );
        expect(replyRes.success, isTrue);
        expect(replyRes.data!.parentCommentId, rootRes.data!.id);
        final extResolve = await repo.resolveCommentThread(
          session: auditorSession,
          commentId: rootRes.data!.id,
        );
        expect(extResolve.success, isFalse);
        final mgrResolve = await repo.resolveCommentThread(
          session: managerSession,
          commentId: rootRes.data!.id,
        );
        expect(mgrResolve.success, isTrue);
        expect(mgrResolve.data!.resolved, isTrue);
        expect(mgrResolve.data!.resolvedBy, managerSession.uid);
        expect(repo.verifyAuditChainForSession(managerSession), isTrue);
      });
      testWidgets(
        '2. EnterpriseDocumentDetailScreen renders all 7 tabs, inline Redline Diff & Share Dialog',
        (tester) async {
          final repo = TenantGovernanceRepository(inMemoryOnly: true);
          await repo.rehydrateFromStorage();
          final ownerSession = AuthSessionContext(
            uid: 'uid_ceo',
            tenantId: 'tenant_qatar_01',
            displayName: 'Daniel CEO',
            roles: {'administrator'},
            titles: {'CEO'},
            tierKey: 'enterprise',
          );
          final v1Doc = TmgVaultDocument(
            id: 'doc_msa_ui',
            ownerId: ownerSession.uid,
            scope: 'business',
            tenantId: ownerSession.tenantId,
            classification: 'confidential',
            title: 'Enterprise MSA 2026',
            extractedText: 'Clause 1: Scope\nClause 2: Payment Net 30',
          );
          await repo.createVersion(
            session: ownerSession,
            document: v1Doc,
            changeSummary: 'Initial draft',
          );
          final v2Doc = v1Doc.copyWith(
            extractedText: 'Clause 1: Scope\nClause 2: Payment Net 15',
          );
          await repo.createVersion(
            session: ownerSession,
            document: v2Doc,
            changeSummary: 'Updated Net 15',
          );
          await repo.applyRetentionPolicy(
            session: ownerSession,
            document: v2Doc,
            policy: RetentionPolicyTemplate.contracts(jurisdiction: 'QA'),
          );
          await tester.pumpWidget(
            wrapTestableWidget(
              EnterpriseDocumentDetailScreen(
                session: ownerSession,
                document: v2Doc,
                repository: repo,
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Classification: CONFIDENTIAL'), findsOneWidget);
          await tester.tap(find.text('Versions'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.textContaining('Redline Diff: v1 -> v2'), findsOneWidget);
          expect(find.text('- Clause 2: Payment Net 30'), findsOneWidget);
          expect(find.text('+ Clause 2: Payment Net 15'), findsOneWidget);
          await tester.tap(find.text('Comments'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pump();
          await tester.enterText(
            find.byKey(const Key('new_comment_field')),
            'Looks ready for sign-off.',
          );
          await tester.pump();
          await tester.tap(find.byKey(const Key('post_comment_btn')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Looks ready for sign-off.'), findsOneWidget);
          expect(repo.commentsForSession(ownerSession).length, 1);
          await tester.tap(find.byKey(const Key('open_share_dialog_btn')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await tester.enterText(
            find.byKey(const Key('share_email_field')),
            'counsel@partner.example',
          );
          await tester.enterText(
            find.byKey(const Key('share_name_field')),
            'Partner Counsel',
          );
          await tester.tap(find.byKey(const Key('share_submit_btn')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(repo.shareGrantsForSession(ownerSession).length, 1);
        },
      );
    },
  );
}
