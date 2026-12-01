import 'package:firebase_core/firebase_core.dart';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import '../../../firebase_options.dart';
import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import 'document_audit_service.dart';

class DocumentRepository extends ChangeNotifier {
  static final DocumentRepository instance = DocumentRepository._();
  DocumentRepository._() {
    _seedInitialKnowledgeBase();
  }

  static const String _boxName = 'tmg_enterprise_doc_cloud_v2';
  static const String _draftsBoxName = 'tmg_doc_unsaved_drafts_v1';
  final List<EnterpriseDocument> _documents = <EnterpriseDocument>[];
  bool _hydrated = false;

  List<EnterpriseDocument> get rawDocuments => List<EnterpriseDocument>.unmodifiable(_documents);

  EnterpriseDocument? findById(String id) {
    for (final d in _documents) {
      if (d.id == id) return d;
    }
    return null;
  }

  Future<void> ensureHydrated() async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box(_boxName) : await Hive.openBox(_boxName);
      final rawDocs = box.get('documents');
      final rawAudits = box.get('audits');
      if (rawDocs is String && rawDocs.isNotEmpty) {
        final decoded = jsonDecode(rawDocs) as List<dynamic>;
        _documents
          ..clear()
          ..addAll(
            decoded
                .whereType<Map<dynamic, dynamic>>()
                .map((m) => EnterpriseDocument.fromJson(Map<String, dynamic>.from(m))),
          );
      }
      if (rawAudits is String && rawAudits.isNotEmpty) {
        DocumentAuditService.instance.loadFromJsonList(jsonDecode(rawAudits) as List<dynamic>);
      }
    } on Exception catch (err) {
      debugPrint('DocumentRepository hydration fallback: $err');
    }
  }

  Future<void> upsertDocument(EnterpriseDocument doc) async {
    final idx = _documents.indexWhere((d) => d.id == doc.id);
    if (idx >= 0) { _documents[idx] = doc; } else { _documents.insert(0, doc); }
    await saveAndSync(doc);
  }

  Future<void> saveAndSync([EnterpriseDocument? changedDoc]) async {
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box(_boxName) : await Hive.openBox(_boxName);
      await box.put('documents', jsonEncode(_documents.map((d) => d.toJson()).toList()));
      await box.put('audits', jsonEncode(DocumentAuditService.instance.toJsonList()));
    } on Exception catch (err) {
      debugPrint('DocumentRepository local persist warning: $err');
    }

    if (changedDoc != null && (DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty)) {
      try {
        await FirebaseFirestore.instance
            .collection('enterprise_documents')
            .doc(changedDoc.id)
            .set({
          ...changedDoc.toJson(),
          'serverUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } on Exception catch (err) {
        debugPrint('DocumentRepository offline queue: $err');
      }
    }
    notifyListeners();
  }

  Future<void> saveRecoveryDraft({
    required String documentId,
    required String deltaJson,
    required String plainText,
  }) async {
    try {
      final box = Hive.isBoxOpen(_draftsBoxName) ? Hive.box(_draftsBoxName) : await Hive.openBox(_draftsBoxName);
      await box.put(
        documentId,
        jsonEncode({
          'deltaJson': deltaJson,
          'plainText': plainText,
          'savedAtUtc': DateTime.now().toUtc().toIso8601String(),
        }),
      );
    } on Exception catch (err) {
      debugPrint('Draft autosave warning: $err');
    }
  }

  Future<Map<String, String>?> getRecoveryDraft(String documentId) async {
    try {
      final box = Hive.isBoxOpen(_draftsBoxName) ? Hive.box(_draftsBoxName) : await Hive.openBox(_draftsBoxName);
      final raw = box.get(documentId);
      if (raw is String && raw.isNotEmpty) {
        final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        return {
          'deltaJson': (map['deltaJson'] ?? '').toString(),
          'plainText': (map['plainText'] ?? '').toString(),
          'savedAtUtc': (map['savedAtUtc'] ?? '').toString(),
        };
      }
    } on Exception catch (err) {
      debugPrint('Draft read warning: $err');
    }
    return null;
  }

  Future<void> clearRecoveryDraft(String documentId) async {
    try {
      final box = Hive.isBoxOpen(_draftsBoxName) ? Hive.box(_draftsBoxName) : await Hive.openBox(_draftsBoxName);
      await box.delete(documentId);
    } on Exception catch (err) {
      debugPrint('Draft clear warning: $err');
    }
  }

  Future<bool> acquireEditLock(
    TmgUserContext user,
    String documentId, {
    Duration lockTimeout = const Duration(minutes: 15),
  }) async {
    final doc = findById(documentId);
    if (doc == null) return false;
    if (doc.isLockedByOther(user.userId, lockTimeout: lockTimeout)) return false;

    if ((DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty)) {
      try {
        final docRef = FirebaseFirestore.instance.collection('enterprise_documents').doc(documentId);
        final acquired = await FirebaseFirestore.instance.runTransaction<bool>((tx) async {
          final snap = await tx.get(docRef);
          if (snap.exists) {
            final data = snap.data() ?? <String, dynamic>{};
            final currentHolder = (data['editingBy'] ?? '').toString();
            final serverTs = data['editingSinceServer'];
            DateTime? lockedSinceUtc;
            if (serverTs is Timestamp) {
              lockedSinceUtc = serverTs.toDate().toUtc();
            } else if (data['editingSinceUtc'] != null) {
              lockedSinceUtc = DateTime.tryParse(data['editingSinceUtc'].toString())?.toUtc();
            }
            if (currentHolder.isNotEmpty &&
                currentHolder != user.userId &&
                lockedSinceUtc != null &&
                DateTime.now().toUtc().difference(lockedSinceUtc) < lockTimeout) {
              return false;
            }
          }
          tx.set(
            docRef,
            {
              'editingBy': user.userId,
              'editingSinceUtc': DateTime.now().toUtc().toIso8601String(),
              'editingSinceServer': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
          return true;
        });
        if (!acquired) return false;
      } on Exception catch (err) {
        debugPrint('Offline lock fallback: $err');
      }
    }

    doc.editingBy = user.userId;
    doc.editingSinceUtc = DateTime.now().toUtc();
    await saveAndSync();
    return true;
  }

  Future<void> releaseEditLock(TmgUserContext user, String documentId) async {
    final doc = findById(documentId);
    if (doc == null) return;
    if (doc.editingBy == user.userId) {
      doc.editingBy = null;
      doc.editingSinceUtc = null;
      if ((DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty)) {
        try {
          await FirebaseFirestore.instance.collection('enterprise_documents').doc(documentId).set({
            'editingBy': null,
            'editingSinceUtc': null,
            'editingSinceServer': FieldValue.delete(),
          }, SetOptions(merge: true));
        } on Exception catch (err) {
          debugPrint('Offline unlock queue: $err');
        }
      }
      await saveAndSync();
    }
  }

  void _seedInitialKnowledgeBase() {
    if (_documents.isNotEmpty) return;
    final nowUtc = DateTime.now().toUtc();
    _documents.addAll([
      EnterpriseDocument(
        id: 'doc_sop_pos_001',
        title: 'Standard Operating Procedure: POS Checkout & Shift Reconciliation',
        category: 'Operations',
        documentType: 'SOP',
        description: 'Mandatory cashier checkout, credit threshold approval, and end-of-shift cash count SOP.',
        contentPlainText: 'POS CHECKOUT & SHIFT RECONCILIATION SOP\n\n'
            '1. Scan item barcodes or select branch items.\n'
            '2. Credit sales above the configured approval limit require a Supervisor or Owner PIN.\n'
            '3. At shift close, count physical drawer cash and reconcile against expected system cash.',
        ownerId: 'boss_default',
        businessId: 'biz_001',
        createdBy: 'TMG Consulting',
        createdAtUtc: nowUtc.subtract(const Duration(days: 5)),
        updatedAtUtc: nowUtc.subtract(const Duration(days: 5)),
        approvedAtUtc: nowUtc.subtract(const Duration(days: 5)),
        tags: ['SOP', 'POS', 'Shift Close', 'Compliance'],
        version: 'v1.0',
        documentStatus: DocumentWorkflowStatus.approved,
        classification: DocumentClassification.internal,
        isPinned: true,
        versions: [
          DocumentVersion(
            versionLabel: 'v1.0',
            contentPlainText: 'POS CHECKOUT & SHIFT RECONCILIATION SOP\n\nInitial approved SOP.',
            editorName: 'TMG Consulting',
            changeSummary: 'Initial approved baseline',
            timestampUtc: nowUtc.subtract(const Duration(days: 5)),
          ),
        ],
      ),
      EnterpriseDocument(
        id: 'doc_hr_conduct_002',
        title: 'Employee Code of Conduct & PIN Security Policy',
        category: 'HR',
        documentType: 'Policy',
        description: 'Branch PIN confidentiality, anti-fraud rules, and attendance compliance policy.',
        contentPlainText: 'EMPLOYEE CODE OF CONDUCT & PIN SECURITY\n\n'
            '1. Never share your personal branch PIN.\n'
            '2. Every stock adjustment must include an accurate audit reason.\n'
            '3. Report low stock or damaged goods immediately via TMG.',
        ownerId: 'boss_default',
        businessId: 'biz_001',
        createdBy: 'TMG Consulting',
        createdAtUtc: nowUtc.subtract(const Duration(days: 3)),
        updatedAtUtc: nowUtc.subtract(const Duration(days: 3)),
        approvedAtUtc: nowUtc.subtract(const Duration(days: 3)),
        tags: ['HR', 'Policy', 'Security', 'PIN'],
        version: 'v1.0',
        documentStatus: DocumentWorkflowStatus.approved,
        classification: DocumentClassification.internal,
      ),
    ]);
  }
({String? error, EnterpriseDocument? document}) createDocument({
required TmgUserContext user,
required String title,
required String category,
String? contentDeltaJson,
String? contentPlainText,
String? content,
String? templateId,
String? documentType,
OrganizationDocumentLocale localeSettings = const OrganizationDocumentLocale(),
String description = '',
List tags = const [],
DocumentClassification classification = DocumentClassification.internal,
String priority = 'Normal',
bool autoApprove = false,
}) {
if (!user.hasPermission(DocumentPermission.createDocuments)) {
return (error: 'Permission denied: ${user.roleCode} cannot create documents.', document: null);
}
final resolvedPlain = (contentPlainText ?? content ??
(contentDeltaJson != null ? DocumentMigrationEngine.deltaJsonToPlainText(contentDeltaJson) : ''))
.trim();
if (title.trim().isEmpty || resolvedPlain.isEmpty) {
return (error: 'Document title and content are required.', document: null);
}
final resolvedDelta = (contentDeltaJson != null && contentDeltaJson.trim().isNotEmpty)
? contentDeltaJson
: DocumentMigrationEngine.plainTextToDeltaJson(resolvedPlain);
final nowUtc = DateTime.now().toUtc();
final canApprove = autoApprove && user.hasPermission(DocumentPermission.approveDocuments);
final doc = EnterpriseDocument(
id: 'doc_${nowUtc.microsecondsSinceEpoch}',
title: title.trim(),
category: category.trim().isEmpty ? 'Executive' : category.trim(),
description: description.trim(),
contentDeltaJson: resolvedDelta,
contentPlainText: resolvedPlain,
templateId: templateId,
documentType: documentType ?? category.trim(),
localeSettings: localeSettings,
ownerId: user.userId,
businessId: user.businessId,
branchId: user.branchId,
createdBy: user.userName,
createdAtUtc: nowUtc,
updatedAtUtc: nowUtc,
approvedAtUtc: canApprove ? nowUtc : null,
tags: tags,
version: 'v1.0',
revisionNumber: 1,
documentStatus: canApprove ? DocumentWorkflowStatus.approved : DocumentWorkflowStatus.draft,
classification: classification,
priority: priority,
versions: [
DocumentVersion(
versionLabel: 'v1.0',
contentDeltaJson: resolvedDelta,
contentPlainText: resolvedPlain,
editorName: user.userName,
changeSummary: 'Initial version created',
timestampUtc: nowUtc,
),
],
);
_documents.insert(0, doc);
DocumentAuditService.instance.record(
user: user,
document: doc,
action: 'Created',
details: 'Created ${doc.title} (${doc.version}) [${doc.classification.label}] in ${doc.category}',
);
saveAndSync(doc);
return (error: null, document: doc);
}
String? saveNewVersion({
required TmgUserContext user,
required String documentId,
String? updatedDeltaJson,
String? updatedPlainText,
String? updatedContent,
required String changeSummary,
bool majorBump = false,
}) {
if (!user.hasPermission(DocumentPermission.editDocuments)) {
return 'Permission denied: ${user.roleCode} cannot edit documents.';
}
final doc = findById(documentId);
if (doc == null) return 'Document not found.';
if (doc.isLockedByOther(user.userId)) {
return 'Document is currently locked for editing by another user.';
}
final resolvedPlain = (updatedPlainText ?? updatedContent ??
(updatedDeltaJson != null ? DocumentMigrationEngine.deltaJsonToPlainText(updatedDeltaJson) : ''))
.trim();
final resolvedDelta = (updatedDeltaJson != null && updatedDeltaJson.trim().isNotEmpty)
? updatedDeltaJson
: DocumentMigrationEngine.plainTextToDeltaJson(resolvedPlain);
final parts = doc.version.replaceFirst('v', '').split('.');
final major = int.tryParse(parts.isNotEmpty ? parts[0] : '1') ?? 1;
final minor = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
final nextVersion = majorBump ? 'v${major + 1}.0' : 'v$major.${minor + 1}';
doc.contentDeltaJson = resolvedDelta;
doc.contentPlainText = resolvedPlain;
doc.version = nextVersion;
doc.revisionNumber += 1;
doc.updatedAtUtc = DateTime.now().toUtc();
doc.versions.insert(
0,
DocumentVersion(
versionLabel: nextVersion,
contentDeltaJson: resolvedDelta,
contentPlainText: resolvedPlain,
editorName: user.userName,
changeSummary: changeSummary.trim().isEmpty ? 'Updated document content' : changeSummary.trim(),
timestampUtc: doc.updatedAtUtc,
),
);
DocumentAuditService.instance.record(
user: user,
document: doc,
action: 'Edited',
details: 'Saved $nextVersion: ${changeSummary.trim()}',
);
clearRecoveryDraft(documentId);
saveAndSync(doc);
return null;
}
String? restoreVersion({
required TmgUserContext user,
required String documentId,
required DocumentVersion versionToRestore,
}) {
if (!user.hasPermission(DocumentPermission.editDocuments)) {
return 'Permission denied: ${user.roleCode} cannot restore versions.';
}
final err = saveNewVersion(
user: user,
documentId: documentId,
updatedDeltaJson: versionToRestore.contentDeltaJson,
updatedPlainText: versionToRestore.contentPlainText,
changeSummary: 'Restored from ${versionToRestore.versionLabel}',
);
if (err != null) return err;
final doc = findById(documentId)!;
DocumentAuditService.instance.record(
user: user,
document: doc,
action: 'Restored',
details: 'Restored content from ${versionToRestore.versionLabel} into ${doc.version}',
);
saveAndSync(doc);
return null;
}
void toggleStar(TmgUserContext user, String documentId) {
final doc = findById(documentId);
if (doc == null) return;
doc.isStarred = !doc.isStarred;
saveAndSync(doc);
}
void togglePin(TmgUserContext user, String documentId) {
final doc = findById(documentId);
if (doc == null) return;
doc.isPinned = !doc.isPinned;
saveAndSync(doc);
}
String? moveToRecycleBin({
required TmgUserContext user,
required String documentId,
}) {
if (!user.hasPermission(DocumentPermission.deleteDocuments)) {
return 'Permission denied: ${user.roleCode} cannot delete documents.';
}
final doc = findById(documentId);
if (doc == null) return 'Document not found.';
doc.isDeleted = true;
doc.deletedAtUtc = DateTime.now().toUtc();
DocumentAuditService.instance.record(
user: user,
document: doc,
action: 'SoftDeleted',
details: 'Moved ${doc.title} (${doc.version}) to Recycle Bin',
);
saveAndSync(doc);
return null;
}
String? restoreFromRecycleBin({
required TmgUserContext user,
required String documentId,
}) {
if (!user.hasPermission(DocumentPermission.deleteDocuments)) {
return 'Permission denied: ${user.roleCode} cannot restore deleted documents.';
}
final doc = findById(documentId);
if (doc == null) return 'Document not found.';
doc.isDeleted = false;
doc.deletedAtUtc = null;
DocumentAuditService.instance.record(
user: user,
document: doc,
action: 'RestoredFromTrash',
details: 'Restored ${doc.title} (${doc.version}) from Recycle Bin',
);
saveAndSync(doc);
return null;
}
}