import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../../firebase_options.dart';
import '../../../services/firebase/firebase_auth_guard.dart';
import '../../platform_v2/domain/platform_v2_models.dart';
import '../../platform_v2/services/tmg_platform_v2_service.dart';
import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import 'document_audit_service.dart';
import 'document_repository.dart';

class DocumentGovernanceRecord {
  final String documentId;
  DocumentLifecycleState lifecycleState;
  bool signatureRequired;
  String signatureStatus; // pending | signed
  String customWatermarkText;
  final List<DocumentSignatureRecord> signatures;
  final List<DocumentImageAttachment> images;

  DocumentGovernanceRecord({
    required this.documentId,
    this.lifecycleState = DocumentLifecycleState.active,
    this.signatureRequired = false,
    this.signatureStatus = 'pending',
    this.customWatermarkText = '',
    List<DocumentSignatureRecord>? signatures,
    List<DocumentImageAttachment>? images,
  }) : signatures = signatures ?? <DocumentSignatureRecord>[],
       images = images ?? <DocumentImageAttachment>[];

  Map<String, dynamic> toJson() => {
    'documentId': documentId,
    'lifecycleState': lifecycleState.code,
    'signatureRequired': signatureRequired,
    'signatureStatus': signatureStatus,
    'customWatermarkText': customWatermarkText,
    'signatures': signatures.map((s) => s.toJson()).toList(),
    'images': images.map((i) => i.toJson()).toList(),
  };

  factory DocumentGovernanceRecord.fromJson(
    Map<String, dynamic> map,
  ) => DocumentGovernanceRecord(
    documentId: (map['documentId'] ?? '').toString(),
    lifecycleState: DocumentLifecycleState.fromCode(
      (map['lifecycleState'] ?? 'ACTIVE').toString(),
    ),
    signatureRequired: map['signatureRequired'] == true,
    signatureStatus: (map['signatureStatus'] ?? 'pending').toString(),
    customWatermarkText: (map['customWatermarkText'] ?? '').toString(),
    signatures: (map['signatures'] as List? ?? [])
        .whereType<Map>()
        .map(
          (m) => DocumentSignatureRecord.fromJson(Map<String, dynamic>.from(m)),
        )
        .toList(),
    images: (map['images'] as List? ?? [])
        .whereType<Map>()
        .map(
          (m) => DocumentImageAttachment.fromJson(Map<String, dynamic>.from(m)),
        )
        .toList(),
  );
}

class DocumentGovernanceService extends ChangeNotifier {
  static final DocumentGovernanceService instance =
      DocumentGovernanceService.internal();
  DocumentGovernanceService.internal();

  static const String _boxName = 'tmg_doc_governance_p2_v1';
  final Map<String, DocumentGovernanceRecord> _records =
      <String, DocumentGovernanceRecord>{};

  DocumentGovernanceRecord recordFor(String documentId) {
    return _records.putIfAbsent(
      documentId,
      () => DocumentGovernanceRecord(documentId: documentId),
    );
  }

  Future<void> _save(
    DocumentGovernanceRecord rec, {
    required String businessId,
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.put('${cleanBiz}_${rec.documentId}', jsonEncode(rec.toJson()));
    } on Exception catch (e) {
      debugPrint('Governance local persist warning: $e');
    }
    if (DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty) {
      try {
        final hasActor = await FirebaseAuthGuard.hasActiveLocalActor(
          businessId: cleanBiz,
        );
        if (hasActor) {
          await FirebaseFirestore.instance
              .collection('businesses')
              .doc(cleanBiz)
              .collection('enterprise_documents')
              .doc(rec.documentId)
              .set({'governance': rec.toJson()}, SetOptions(merge: true));
        }
      } on Exception catch (e) {
        debugPrint('Governance cloud sync queued: $e');
      }
    }
    notifyListeners();
  }

  String? attachImage({
    required TmgUserContext user,
    required EnterpriseDocument document,
    required String fileName,
    required int fileSizeBytes,
    String contentType = 'image/png',
    String downloadUrl = '',
  }) {
    if (document.businessId.trim().isEmpty ||
        document.businessId != user.businessId) {
      return 'Cross-tenant document access denied.';
    }
    final quotaErr = TmgPlatformV2Service.instance.checkImageStorageQuota(
      fileSizeBytes,
    );
    if (quotaErr != null) return quotaErr;

    final nowUtc = DateTime.now().toUtc();
    final imgId = 'img_${nowUtc.microsecondsSinceEpoch}';
    final storagePath =
        'document_images/${document.businessId}/${document.id}/$fileName';
    final rec = recordFor(document.id);
    rec.images.add(
      DocumentImageAttachment(
        imageId: imgId,
        documentId: document.id,
        storagePath: storagePath,
        downloadUrl: downloadUrl,
        uploadedBy: user.userName,
        uploadedAtUtc: nowUtc,
        fileSizeBytes: fileSizeBytes,
        contentType: contentType,
      ),
    );
    TmgPlatformV2Service.instance.recordImageUploaded(fileSizeBytes);
    DocumentAuditService.instance.record(
      user: user,
      document: document,
      action: 'ImageAttached',
      details: 'Attached $fileName ($fileSizeBytes bytes) to ${document.title}',
    );
    _save(rec, businessId: document.businessId);
    return null;
  }

  String? signDocument({
    required TmgUserContext user,
    required EnterpriseDocument document,
    required SignatureCaptureType captureType,
    String typedValue = '',
  }) {
    if (!user.hasVerifiedIdentity) {
      return 'Signature denied: Unverified signer identity.';
    }
    if (document.businessId.trim().isEmpty ||
        document.businessId.trim() != user.businessId.trim()) {
      return 'Cross-tenant document signature denied.';
    }
    if (!user.hasPermission(DocumentPermission.approveDocuments)) {
      return 'Signature denied: ${user.roleCode} lacks electronic signature authority.';
    }
    if (!TmgPlatformV2Service.instance.featureFlags.eSignatureEnabled) {
      return 'E-Signature is disabled by administrator.';
    }
    final existingRec = recordFor(document.id);
    if (existingRec.lifecycleState == DocumentLifecycleState.legalHold ||
        existingRec.lifecycleState == DocumentLifecycleState.archived) {
      return 'Signature denied: Document is in ${existingRec.lifecycleState.name} state.';
    }
    final nowUtc = DateTime.now().toUtc();
    final sigHash = DocumentSignatureRecord.computeHash(
      documentId: document.id,
      signerUserId: user.userId,
      documentDeltaJson: document.contentDeltaJson,
      signedAtUtc: nowUtc,
    );
    final rec = recordFor(document.id);
    rec.signatureStatus = 'signed';
    rec.signatures.add(
      DocumentSignatureRecord(
        signatureId: 'sig_${nowUtc.microsecondsSinceEpoch}',
        captureType: captureType,
        signerUserId: user.userId,
        signerName: user.userName,
        typedValue: typedValue.isEmpty ? user.userName : typedValue,
        storagePath: captureType == SignatureCaptureType.typed
            ? ''
            : 'signatures/${user.userId}/primary_signature.png',
        signedAtUtc: nowUtc,
        signatureHash: sigHash,
      ),
    );
    DocumentAuditService.instance.record(
      user: user,
      document: document,
      action: 'Signed',
      details:
          'Signed ${document.title} (${captureType.label}) \u2022 Hash: ${sigHash.substring(0, 12)}...',
    );
    if (DocumentRepository.simulatePersistenceFailureForTest) {
      rec.signatures.removeLast();
      rec.signatureStatus = rec.signatures.isEmpty ? 'pending' : 'signed';
      return 'Persistence failure: signature could not be durably saved.';
    }
    DocumentRepository.instance.saveAndSync(document, false);
    _save(rec, businessId: document.businessId);
    return null;
  }

  Future<String?> signDocumentAsync({
    required TmgUserContext user,
    required EnterpriseDocument document,
    required SignatureCaptureType captureType,
    String typedValue = '',
  }) async {
    final err = signDocument(
      user: user,
      document: document,
      captureType: captureType,
      typedValue: typedValue,
    );
    if (err != null) return err;
    final outcome = await DocumentRepository.instance.saveAndSync(
      document,
      false,
    );
    if (outcome == PersistenceOutcome.failed) {
      final rec = recordFor(document.id);
      if (rec.signatures.isNotEmpty) {
        rec.signatures.removeLast();
      }
      rec.signatureStatus = rec.signatures.isEmpty ? 'pending' : 'signed';
      return 'Persistence failure: signature could not be durably saved.';
    }
    return null;
  }

  String? setLifecycleState({
    required TmgUserContext user,
    required EnterpriseDocument document,
    required DocumentLifecycleState newState,
  }) {
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
    if (document.businessId.trim().isEmpty ||
        document.businessId != user.businessId) {
      return 'Cross-tenant document lifecycle update denied.';
    }
    final rec = recordFor(document.id);
    final touchesLegalHold =
        rec.lifecycleState == DocumentLifecycleState.legalHold ||
        newState == DocumentLifecycleState.legalHold;
    if (touchesLegalHold &&
        !const {
          'BOSS',
          'OWNER',
          'ADMIN',
          'COMPLIANCE_OFFICER',
        }.contains(user.roleCode.trim().toUpperCase())) {
      return 'Permission denied: Only Compliance Officer or Owner can place or release Legal Holds.';
    }
    if (rec.lifecycleState == DocumentLifecycleState.legalHold &&
        newState == DocumentLifecycleState.deleted) {
      return 'Compliance Block: Document is under LEGAL HOLD and cannot be deleted.';
    }
    rec.lifecycleState = newState;
    DocumentAuditService.instance.record(
      user: user,
      document: document,
      action: 'LifecycleChanged',
      details: 'Set ${document.title} lifecycle state to ${newState.code}',
    );
    _save(rec, businessId: document.businessId);
    return null;
  }
}
