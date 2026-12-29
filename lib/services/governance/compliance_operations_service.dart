import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../models/auth_session_context.dart';
import '../../models/document_governance_models.dart';
import '../../models/personal_finance_models.dart';
import 'tenant_governance_repository.dart';

class GovernanceInputValidator {
  static const int maxTitleLength = 160;
  static const int maxSpaceNameLength = 80;
  static const int maxFolderLength = 60;
  static const int maxCommentLength = 2000;

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  static String? validateEmail(String email) {
    final clean = email.trim();
    if (clean.isEmpty) return 'Email address is required.';
    if (clean.length > 254 || !_emailRegex.hasMatch(clean)) {
      return 'Invalid email address format.';
    }
    return null;
  }

  static String? validateName(
    String value, {
    required String fieldName,
    int maxLength = maxSpaceNameLength,
  }) {
    final clean = value.trim();
    if (clean.isEmpty) return '$fieldName cannot be empty.';
    if (clean.length > maxLength) {
      return '$fieldName exceeds maximum length ($maxLength characters).';
    }
    return null;
  }

  static String? validateComment(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return 'Comment cannot be empty.';
    if (clean.length > maxCommentLength) {
      return 'Comment exceeds maximum length ($maxCommentLength characters).';
    }
    return null;
  }
}

class RetentionSweepReport {
  final String tenantId;
  final DateTime executedAt;
  final List<TmgVaultDocument> updatedDocuments;
  final int autoArchivedCount;
  final int dispositionEligibleCount;
  final int activeLockedCount;

  const RetentionSweepReport({
    required this.tenantId,
    required this.executedAt,
    required this.updatedDocuments,
    required this.autoArchivedCount,
    required this.dispositionEligibleCount,
    required this.activeLockedCount,
  });
}

class ComplianceBundleArtifact {
  final String fileName;
  final Uint8List zipBytes;
  final String bundleSha256;
  final Map<String, String> fileHashes;

  const ComplianceBundleArtifact({
    required this.fileName,
    required this.zipBytes,
    required this.bundleSha256,
    required this.fileHashes,
  });
}

class ComplianceOperationsService {
  /// Operational retention lifecycle job: auto-archives expired records and identifies disposition-ready documents.
  static Future<RetentionSweepReport> runRetentionLifecycleSweep({
    required AuthSessionContext session,
    required TenantGovernanceRepository repository,
    required List<TmgVaultDocument> tenantDocuments,
    DateTime? atTime,
  }) async {
    final now = atTime ?? DateTime.now();
    final updatedDocs = <TmgVaultDocument>[];
    int autoArchived = 0;
    int dispositionEligible = 0;
    int activeLocked = 0;

    for (final doc in tenantDocuments) {
      if (doc.tenantId != null &&
          doc.tenantId!.isNotEmpty &&
          doc.tenantId != session.tenantId) {
        continue;
      }

      final policy = repository.retentionForDocument(session, doc.id);
      if (policy == null) {
        updatedDocs.add(doc);
        continue;
      }

      final stillLocked = policy.isLockedAt(doc.createdAt, now: now);
      if (stillLocked) {
        activeLocked++;
        updatedDocs.add(doc);
      } else {
        dispositionEligible++;
        if (policy.autoArchive && doc.workflowStatus != 'archived') {
          autoArchived++;
          updatedDocs.add(
            doc.copyWith(workflowStatus: 'archived', updatedAt: now),
          );
        } else {
          updatedDocs.add(doc);
        }
      }
    }

    repository.appendOperationalAudit(
      session: session,
      entityId: session.tenantId,
      entityType: 'retention_job',
      action: 'RetentionLifecycleSweepExecuted',
      metadata: {
        'autoArchivedCount': autoArchived,
        'dispositionEligibleCount': dispositionEligible,
        'activeLockedCount': activeLocked,
      },
    );

    return RetentionSweepReport(
      tenantId: session.tenantId,
      executedAt: now,
      updatedDocuments: updatedDocs,
      autoArchivedCount: autoArchived,
      dispositionEligibleCount: dispositionEligible,
      activeLockedCount: activeLocked,
    );
  }

  /// Generates a downloadable, SHA-256 sealed ZIP Audit Evidence Package for external auditors.
  static ComplianceBundleArtifact buildDownloadableAuditZip({
    required AuthSessionContext session,
    required TmgVaultDocument document,
    required TenantGovernanceRepository repository,
  }) {
    final chainValid = repository.verifyAuditChainForSession(session);
    final retention = repository.retentionForDocument(session, document.id);
    final versions = repository.versionsForDocument(session, document.id);
    final sigs = repository
        .signaturesForSession(session)
        .where((s) => s.documentId == document.id)
        .toList();
    final grants = repository
        .shareGrantsForSession(session)
        .where((g) => g.documentId == document.id)
        .toList();
    final comments = repository
        .commentsForSession(session)
        .where((c) => c.documentId == document.id)
        .toList();
    final auditTrail = repository
        .auditTrailForSession(session)
        .where((a) => a.entityId == document.id)
        .toList();

    final packetMap = <String, dynamic>{
      'schemaVersion': 'tmg_compliance_export_v2',
      'tenantId': session.tenantId,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'exportedBy': session.uid,
      'auditChainVerified': chainValid,
      'document': document.toMap(),
      'retentionPolicy': retention?.toMap(),
      'signatures': sigs.map((s) => s.toMap()).toList(),
      'versions': versions.map((v) => v.toMap()).toList(),
      'shareGrants': grants.map((g) => g.toMap()).toList(),
      'comments': comments.map((c) => c.toMap()).toList(),
      'auditTrail': auditTrail.map((a) => a.toMap()).toList(),
    };

    final packetJson = const JsonEncoder.withIndent('  ').convert(packetMap);
    final certText = [
      'TMG ENTERPRISE GOVERNANCE - AUDIT INTEGRITY CERTIFICATE',
      'Tenant ID: ${session.tenantId}',
      'Document ID: ${document.id}',
      'Document Title: ${document.title}',
      'Exported By: ${session.uid} (${session.email})',
      'Generated At (UTC): ${DateTime.now().toUtc().toIso8601String()}',
      'SHA-256 Audit Chain Verified: $chainValid',
      'Total Audit Entries: ${auditTrail.length}',
      'Total Signatures: ${sigs.length}',
      'Total Versions: ${versions.length}',
    ].join('\n');

    final docText = document.extractedText.isNotEmpty
        ? document.extractedText
        : 'Title: ${document.title}\nFolder: ${document.folder}';

    final fileContents = <String, List<int>>{
      'compliance_packet_v2.json': utf8.encode(packetJson),
      'audit_chain_certificate.txt': utf8.encode(certText),
      'document_snapshot.txt': utf8.encode(docText),
    };

    final fileHashes = <String, String>{};
    final archive = Archive();

    fileContents.forEach((name, bytes) {
      fileHashes[name] = GovernanceSha256.hexDigest(utf8.decode(bytes));
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    });

    final manifestJson = const JsonEncoder.withIndent('  ').convert({
      'bundleFormat': 'tmg_audit_zip_v1',
      'tenantId': session.tenantId,
      'documentId': document.id,
      'fileSha256Manifest': fileHashes,
    });
    final manifestBytes = utf8.encode(manifestJson);
    archive.addFile(
      ArchiveFile('manifest_sha256.json', manifestBytes.length, manifestBytes),
    );

    final encoded = ZipEncoder().encode(archive) ?? <int>[];
    final zipBytes = Uint8List.fromList(encoded);
    final bundleHash = GovernanceSha256.hexDigest(base64Encode(zipBytes));

    return ComplianceBundleArtifact(
      fileName: 'tmg_audit_bundle_${document.id}.zip',
      zipBytes: zipBytes,
      bundleSha256: bundleHash,
      fileHashes: fileHashes,
    );
  }
}
