import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/auth_session_context.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/tenant_governance_repository.dart';

void main() {
  group('P5.1 Production Gate: Identity, Tenant Isolation & Persistence', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('tmg_p5_1_');
      await Hive.close();
      Hive.init(tempDir.path);
    });
    tearDown(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });
    test('1. Trusted AuthSessionContext prevents caller-crafted executive title spoofing & self-approval', () async {
      final repo = TenantGovernanceRepository(hiveBoxName: 'p51_identity_box');
      await repo.rehydrateFromStorage();
      final initiatorSession = AuthSessionContext(
        uid: 'uid_analyst_101',
        tenantId: 'tenant_doha_01',
        email: 'analyst@qatarcorp.example',
        displayName: 'Tariq Analyst',
        roles: {'initiator'},
        titles: {'ANALYST'},
        tierKey: 'enterprise',
      );
      final cfoSession = AuthSessionContext(
        uid: 'uid_cfo_202',
        tenantId: 'tenant_doha_01',
        email: 'cfo@qatarcorp.example',
        displayName: 'Amina CFO',
        roles: {'approver'},
        titles: {'CFO'},
        tierKey: 'enterprise',
      );
      final ceoSession = AuthSessionContext(
        uid: 'uid_ceo_303',
        tenantId: 'tenant_doha_01',
        email: 'ceo@qatarcorp.example',
        displayName: 'Daniel CEO',
        roles: {'approver'},
        titles: {'CEO'},
        tierKey: 'enterprise',
      );
      final doc = TmgVaultDocument(
        id: 'doc_capex_90k',
        ownerId: initiatorSession.uid,
        scope: 'business',
        title: 'Data Center Expansion USD 85,000',
      );
      final sub = await repo.submitWorkflowWithMatrix(
        session: initiatorSession,
        document: doc,
        amountUsd: 85000.0,
      );
      expect(sub.success, isTrue);
      final wfId = sub.data!.id;
      // Analyst cannot approve (lacks CFO/CEO title in verified AuthSessionContext)
      final spoofAttempt = await repo.approveWorkflowStage(
        session: initiatorSession,
        workflowId: wfId,
      );
      expect(spoofAttempt.success, isFalse);
      // CFO signs off Stage 1
      final cfoSign = await repo.approveWorkflowStage(
        session: cfoSession,
        workflowId: wfId,
      );
      expect(cfoSign.success, isTrue);
      expect(cfoSign.data!.isSatisfied, isFalse);
      // CEO signs off Stage 2 -> Workflow approved
      final ceoSign = await repo.approveWorkflowStage(
        session: ceoSession,
        workflowId: wfId,
      );
      expect(ceoSign.success, isTrue);
      expect(ceoSign.data!.isSatisfied, isTrue);
      expect(repo.workflowsForSession(ceoSession).first.status, 'approved');
    });
    test(
      '2. Strict Multi-Tenant Isolation prevents cross-tenant reads',
      () async {
        final repo = TenantGovernanceRepository(hiveBoxName: 'p51_tenant_box');
        await repo.rehydrateFromStorage();
        final tenantASession = AuthSessionContext(
          uid: 'uid_a1',
          tenantId: 'tenant_qatar_alpha',
          roles: {'administrator'},
          titles: {'CEO'},
          tierKey: 'enterprise',
        );
        final tenantBSession = AuthSessionContext(
          uid: 'uid_b1',
          tenantId: 'tenant_uganda_beta',
          roles: {'administrator'},
          titles: {'CEO'},
          tierKey: 'enterprise',
        );
        final secretDocA = TmgVaultDocument(
          id: 'doc_secret_alpha',
          ownerId: 'uid_a1',
          scope: 'business',
          title: 'Alpha Confidential M&A Term Sheet',
        );
        await repo.createSpace(
          session: tenantASession,
          name: 'Alpha Executive Space',
          department: 'Executive',
        );
        await repo.applySignatureStamp(
          session: tenantASession,
          document: secretDocA,
        );
        await repo.addComment(
          session: tenantASession,
          document: secretDocA,
          versionNumber: 1,
          text: 'Alpha eyes only.',
        );
        // Tenant A sees its records
        expect(repo.spacesForSession(tenantASession).length, 1);
        expect(repo.signaturesForSession(tenantASession).length, 1);
        expect(repo.commentsForSession(tenantASession).length, 1);
        expect(repo.auditTrailForSession(tenantASession).length, 3);
        // Tenant B sees ZERO records from Tenant A
        expect(repo.spacesForSession(tenantBSession), isEmpty);
        expect(repo.signaturesForSession(tenantBSession), isEmpty);
        expect(repo.commentsForSession(tenantBSession), isEmpty);
        expect(repo.workflowsForSession(tenantBSession), isEmpty);
        expect(repo.auditTrailForSession(tenantBSession), isEmpty);
      },
    );
    test('3. Hive Persistence & App Restart Survival: Governance state & SHA-256 audit chain survive restart', () async {
      const boxName = 'p51_restart_box';
      final session = AuthSessionContext(
        uid: 'uid_exec_01',
        tenantId: 'tenant_persist_01',
        displayName: 'Daniel Ssenkubuge',
        roles: {'administrator'},
        titles: {'CFO', 'CEO'},
        tierKey: 'enterprise',
      );
      final doc = TmgVaultDocument(
        id: 'doc_tax_audit_2026',
        ownerId: session.uid,
        scope: 'business',
        title: 'Audited Financial Statements FY2026',
        extractedText: 'Net Assets: USD 12,400,000',
      );
      // Instance 1: Create version, apply retention, sign stamp, add comment, create space
      final repo1 = TenantGovernanceRepository(hiveBoxName: boxName);
      await repo1.rehydrateFromStorage();
      await repo1.createVersion(
        session: session,
        document: doc,
        changeSummary: 'Final audited release',
      );
      await repo1.applyRetentionPolicy(
        session: session,
        document: doc,
        policy: RetentionPolicyTemplate.tax(jurisdiction: 'QA'),
      );
      await repo1.applySignatureStamp(
        session: session,
        document: doc,
        ipAddress: '10.0.0.5',
      );
      await repo1.addComment(
        session: session,
        document: doc,
        versionNumber: 1,
        text: 'Approved for external regulator filing.',
      );
      await repo1.createSpace(
        session: session,
        name: 'Audit & Tax Vault',
        department: 'Finance',
      );
      expect(repo1.verifyAuditChainForSession(session), isTrue);
      final originalAuditCount = repo1.auditTrailForSession(session).length;
      expect(originalAuditCount, 5);
      // Simulate full application restart: close Hive box and instantiate brand-new repository
      await Hive.box<String>(boxName).close();
      final repo2 = TenantGovernanceRepository(hiveBoxName: boxName);
      await repo2.rehydrateFromStorage();
      // Verify all governance state & SHA-256 hash-chained audit trail survived restart intact
      expect(repo2.versionsForDocument(session, doc.id).length, 1);
      expect(repo2.retentionForDocument(session, doc.id)?.retentionYears, 10);
      expect(repo2.signaturesForSession(session).length, 1);
      expect(repo2.commentsForSession(session).length, 1);
      expect(repo2.spacesForSession(session).length, 1);
      expect(repo2.auditTrailForSession(session).length, originalAuditCount);
      expect(repo2.verifyAuditChainForSession(session), isTrue);
    });
    test('4. Firestore Security Rules enforce tenant boundaries & append-only audit log', () {
      final rules = File('firestore.rules').readAsStringSync();
      expect(
        rules,
        contains('match /tenants/{tenantId}/governance_state/{docId}'),
      );
      expect(
        rules,
        contains('match /tenants/{tenantId}/audit_trail/{entryId}'),
      );
      expect(rules, contains('allow update, delete: if false;'));
    });
  });
}
