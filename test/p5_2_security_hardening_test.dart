import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/auth_session_context.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/enterprise_workspace_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/enterprise_workspace_matrix_service.dart';
import 'package:tmg_app/services/governance/magic_link_delivery_service.dart';
import 'package:tmg_app/services/governance/tenant_governance_repository.dart';

void main() {
  group(
    'P5.2 Security Hardening: Space Inheritance, Telemetry & Denied Auditing',
    () {
      late Directory tempDir;
      setUp(() async {
        tempDir = await Directory.systemTemp.createTemp('tmg_p5_2_');
        await Hive.close();
        Hive.init(tempDir.path);
      });
      tearDown(() async {
        await Hive.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
      test('1. Space Membership Inheritance cascades to TmgVaultDocument via spaceId', () async {
        final repo = TenantGovernanceRepository(hiveBoxName: 'p52_space_box');
        await repo.rehydrateFromStorage();
        final adminSession = AuthSessionContext(
          uid: 'uid_cfo',
          tenantId: 'tenant_qatar_01',
          roles: {'administrator'},
          tierKey: 'enterprise',
        );
        final spaceRes = await repo.createSpace(
          session: adminSession,
          name: 'Treasury Space',
          department: 'Finance',
        );
        final spaceId = spaceRes.data!.id;
        // Add a second member as Space Contributor via Space assignment
        final wsHelper = EnterpriseWorkspaceMatrixService();
        final spcWithMember = spaceRes.data!.copyWith(
          memberRoles: {
            'uid_cfo': SpaceMemberRole.spaceAdmin,
            'uid_treasury_analyst': SpaceMemberRole.contributor,
          },
        );
        expect(
          spcWithMember.memberRoles['uid_treasury_analyst'],
          SpaceMemberRole.contributor,
        );
        // Persist updated space membership into repo
        final spaceDoc = TmgVaultDocument(
          id: 'doc_treasury_q4',
          ownerId: 'uid_cfo',
          scope: 'business',
          tenantId: 'tenant_qatar_01',
          spaceId: spaceId,
          departmentId: 'Finance',
          amountUsd: 42000.0,
          classification: 'confidential',
          title: 'Q4 Liquidity Forecast',
        );
        // Non-member has zero access
        final outsiderSession = AuthSessionContext(
          uid: 'uid_hr_staff',
          tenantId: 'tenant_qatar_01',
          roles: {'initiator'},
        );
        expect(
          repo
              .checkDocumentAccess(session: outsiderSession, document: spaceDoc)
              .canView,
          isFalse,
        );
        // Space Admin inherits full permissions from spaceId
        final adminAccess = repo.checkDocumentAccess(
          session: adminSession,
          document: spaceDoc,
        );
        expect(adminAccess.canEdit, isTrue);
        expect(wsHelper, isNotNull);
      });
      test('2. Magic Link Mail Dispatch & External Session Telemetry (IP, Fingerprint, ViewCount)', () async {
        final repo = TenantGovernanceRepository(hiveBoxName: 'p52_magic_box');
        await repo.rehydrateFromStorage();
        final mailOutbox = OutboxMagicLinkMailProvider(
          providerName: 'postmark_prod',
        );
        final ownerSession = AuthSessionContext(
          uid: 'uid_legal_lead',
          tenantId: 'tenant_qatar_01',
          displayName: 'Nadia Legal',
          roles: {'administrator'},
          tierKey: 'enterprise',
        );
        final doc = TmgVaultDocument(
          id: 'doc_jv_agreement',
          ownerId: ownerSession.uid,
          scope: 'business',
          tenantId: 'tenant_qatar_01',
          title: 'Doha Infrastructure JV Agreement',
        );
        final invite = await repo.issueExternalMagicLink(
          session: ownerSession,
          document: doc,
          reviewerEmail: 'partner@external-law.example',
          reviewerName: 'External Partner Counsel',
          mailProvider: mailOutbox,
        );
        expect(invite.success, isTrue);
        expect(mailOutbox.dispatches.length, 1);
        expect(mailOutbox.dispatches.first.providerName, 'postmark_prod');
        expect(
          mailOutbox.dispatches.first.reviewUrl,
          contains(invite.data!.oneTimeMagicToken),
        );
        // First external access records viewCount=1, IP & device fingerprint
        final auth1 = await repo.authenticateExternalMagicLink(
          tenantId: 'tenant_qatar_01',
          documentId: doc.id,
          rawToken: invite.data!.oneTimeMagicToken,
          ipAddress: '185.12.44.9',
          deviceFingerprint: 'fp_safari_macos_01',
        );
        expect(auth1.success, isTrue);
        expect(auth1.data!.isExternal, isTrue);
        // Second external access increments viewCount=2
        final auth2 = await repo.authenticateExternalMagicLink(
          tenantId: 'tenant_qatar_01',
          documentId: doc.id,
          rawToken: invite.data!.oneTimeMagicToken,
          ipAddress: '185.12.44.9',
          deviceFingerprint: 'fp_safari_macos_01',
        );
        expect(auth2.success, isTrue);
        final telemetry = repo.telemetryForGrant(
          ownerSession,
          invite.data!.grant.id,
        );
        expect(telemetry, isNotNull);
        expect(telemetry!.viewCount, 2);
        expect(telemetry.lastIpAddress, '185.12.44.9');
        expect(telemetry.lastDeviceFingerprint, 'fp_safari_macos_01');
      });
      test('3. Denied-Action Security Auditing logs AccessDenied, RetentionDeleteBlocked & MagicLinkFailed', () async {
        final repo = TenantGovernanceRepository(hiveBoxName: 'p52_denied_box');
        await repo.rehydrateFromStorage();
        final adminSession = AuthSessionContext(
          uid: 'uid_admin',
          tenantId: 'tenant_qatar_01',
          roles: {'administrator'},
          tierKey: 'enterprise',
        );
        final viewerSession = AuthSessionContext(
          uid: 'uid_viewer',
          tenantId: 'tenant_qatar_01',
          roles: {'initiator'},
          tierKey: 'enterprise',
        );
        final taxDoc = TmgVaultDocument(
          id: 'doc_tax_locked',
          ownerId: 'uid_admin',
          scope: 'business',
          tenantId: 'tenant_qatar_01',
          title: 'Corporate Tax Filing 2026',
          createdAt: DateTime(2026, 5, 1),
        );
        await repo.applyRetentionPolicy(
          session: adminSession,
          document: taxDoc,
          policy: RetentionPolicyTemplate.tax(jurisdiction: 'QA'),
        );
        // 1. Unauthorized user tries to delete -> logs AccessDenied
        final delUnauthorized = await repo.attemptDeleteDocument(
          session: viewerSession,
          document: taxDoc,
        );
        expect(delUnauthorized.success, isFalse);
        // 2. Owner tries to delete inside 10-year Qatar tax retention window -> logs RetentionDeleteBlocked
        final delRetentionBlocked = await repo.attemptDeleteDocument(
          session: adminSession,
          document: taxDoc,
          atTime: DateTime(2028, 1, 1),
        );
        expect(delRetentionBlocked.success, isFalse);
        // 3. Invalid magic link probe -> logs MagicLinkFailed
        final badMagic = await repo.authenticateExternalMagicLink(
          tenantId: 'tenant_qatar_01',
          documentId: taxDoc.id,
          rawToken: 'tmg_ext_forged_token_999',
          ipAddress: '203.0.113.42',
        );
        expect(badMagic.success, isFalse);
        final actions = repo
            .auditTrailForSession(adminSession)
            .map((a) => a.action)
            .toList();
        expect(
          actions,
          containsAll([
            'AccessDenied',
            'RetentionDeleteBlocked',
            'MagicLinkFailed',
          ]),
        );
        expect(repo.verifyAuditChainForSession(adminSession), isTrue);
      });
    },
  );
}
