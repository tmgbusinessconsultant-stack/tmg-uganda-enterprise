import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/auth_session_context.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/compliance_operations_service.dart';
import 'package:tmg_app/services/governance/magic_link_delivery_service.dart';
import 'package:tmg_app/services/governance/tenant_governance_repository.dart';

void main() {
  group('P5.3 Operational Maturity: ZIP Evidence Bundles, Retention Sweep & Input Validation', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('tmg_p5_3_');
      await Hive.close();
      Hive.init(tempDir.path);
    });
    tearDown(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });
    test('1. Downloadable ZIP Audit Evidence Bundle packages JSON v2, Certificate & SHA-256 Manifest', () async {
      final repo = TenantGovernanceRepository(hiveBoxName: 'p53_zip_box');
      await repo.rehydrateFromStorage();
      final session = AuthSessionContext(
        uid: 'uid_compliance_01',
        tenantId: 'tenant_qatar_01',
        email: 'compliance@qatarcorp.example',
        displayName: 'Tariq Compliance',
        roles: {'administrator'},
        tierKey: 'enterprise',
      );
      final doc = TmgVaultDocument(
        id: 'doc_iso_audit_2026',
        ownerId: session.uid,
        scope: 'business',
        tenantId: session.tenantId,
        title: 'ISO 9001 Surveillance Audit Report',
        extractedText:
            'Zero non-conformities identified during Q4 surveillance audit.',
      );
      await repo.createVersion(
        session: session,
        document: doc,
        changeSummary: 'Final report',
      );
      await repo.applySignatureStamp(session: session, document: doc);
      final bundle = ComplianceOperationsService.buildDownloadableAuditZip(
        session: session,
        document: doc,
        repository: repo,
      );
      expect(bundle.fileName, 'tmg_audit_bundle_doc_iso_audit_2026.zip');
      expect(bundle.zipBytes, isNotEmpty);
      expect(bundle.bundleSha256.length, 64);
      // Decode ZIP archive and verify all 4 internal artifacts
      final archive = ZipDecoder().decodeBytes(bundle.zipBytes);
      final names = archive.files.map((f) => f.name).toList();
      expect(
        names,
        containsAll([
          'compliance_packet_v2.json',
          'audit_chain_certificate.txt',
          'document_snapshot.txt',
          'manifest_sha256.json',
        ]),
      );
      final manifestFile = archive.files.firstWhere(
        (f) => f.name == 'manifest_sha256.json',
      );
      final manifest = jsonDecode(
        utf8.decode(List<int>.from(manifestFile.content as List)),
      ) as Map<String, dynamic>;
      expect(manifest['tenantId'], 'tenant_qatar_01');
      expect((manifest['fileSha256Manifest'] as Map).length, 3);
    });
    test('2. Operational Retention Lifecycle Sweep auto-archives expired records while respecting Legal Hold', () async {
      final repo = TenantGovernanceRepository(hiveBoxName: 'p53_retention_box');
      await repo.rehydrateFromStorage();
      final session = AuthSessionContext(
        uid: 'uid_records_mgr',
        tenantId: 'tenant_uganda_01',
        roles: {'administrator'},
        tierKey: 'enterprise',
      );
      // Created in 2020 with 5-year Uganda tax retention -> expired by 2026
      final expiredTaxDoc = TmgVaultDocument(
        id: 'doc_tax_2020',
        ownerId: session.uid,
        scope: 'business',
        tenantId: session.tenantId,
        title: 'URA Tax Filing 2020',
        createdAt: DateTime(2020, 4, 1),
      );
      // Created in 2020 with Legal Hold enabled -> remains locked despite age
      final legalHoldDoc = TmgVaultDocument(
        id: 'doc_litigation_2020',
        ownerId: session.uid,
        scope: 'business',
        tenantId: session.tenantId,
        title: 'Supplier Arbitration File 2020',
        createdAt: DateTime(2020, 4, 1),
      );
      await repo.applyRetentionPolicy(
        session: session,
        document: expiredTaxDoc,
        policy: RetentionPolicyTemplate.tax(jurisdiction: 'UG'),
      );
      await repo.applyRetentionPolicy(
        session: session,
        document: legalHoldDoc,
        policy: RetentionPolicyTemplate.tax(jurisdiction: 'UG')
            .copyWith(legalHoldEnabled: true),
      );
      final sweep =
          await ComplianceOperationsService.runRetentionLifecycleSweep(
            session: session,
            repository: repo,
            tenantDocuments: [expiredTaxDoc, legalHoldDoc],
            atTime: DateTime(2026, 6, 1),
          );
      expect(sweep.autoArchivedCount, 1);
      expect(sweep.dispositionEligibleCount, 1);
      expect(sweep.activeLockedCount, 1);
      expect(
        sweep.updatedDocuments
            .firstWhere((d) => d.id == 'doc_tax_2020')
            .workflowStatus,
        'archived',
      );
      expect(
        sweep.updatedDocuments
            .firstWhere((d) => d.id == 'doc_litigation_2020')
            .workflowStatus,
        isNot('archived'),
      );
      expect(repo.verifyAuditChainForSession(session), isTrue);
    });
    test('3. Input Validation Guardrails reject invalid emails, oversized space names & oversized comments', () async {
      final repo = TenantGovernanceRepository(hiveBoxName: 'p53_val_box');
      await repo.rehydrateFromStorage();
      final outbox = OutboxMagicLinkMailProvider();
      final session = AuthSessionContext(
        uid: 'uid_admin',
        tenantId: 'tenant_qatar_01',
        roles: {'administrator'},
        tierKey: 'enterprise',
      );
      final doc = TmgVaultDocument(
        id: 'doc_val_1',
        ownerId: session.uid,
        scope: 'business',
        tenantId: session.tenantId,
        title: 'Validation Policy',
      );
      // Invalid email rejected
      final badEmail = await repo.issueExternalMagicLink(
        session: session,
        document: doc,
        reviewerEmail: 'not-an-email',
        reviewerName: 'Bad Reviewer',
        mailProvider: outbox,
      );
      expect(badEmail.success, isFalse);
      // Oversized space name (>80 chars) rejected
      final badSpace = await repo.createSpace(
        session: session,
        name: 'S' * 100,
        department: 'Finance',
      );
      expect(badSpace.success, isFalse);
      // Oversized comment (>2000 chars) rejected
      final badComment = await repo.addComment(
        session: session,
        document: doc,
        versionNumber: 1,
        text: 'C' * 2500,
      );
      expect(badComment.success, isFalse);
    });
  });
}
