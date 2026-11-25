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
  final List<EnterpriseDocument> _documents = [];
  bool _hydrated = false;

  List<EnterpriseDocument> get rawDocuments => List.unmodifiable(_documents);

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
    } catch (_) {}
  }

  Future<void> saveAndSync([EnterpriseDocument? changedDoc]) async {
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box(_boxName) : await Hive.openBox(_boxName);
      await box.put('documents', jsonEncode(_documents.map((d) => d.toJson()).toList()));
      await box.put('audits', jsonEncode(DocumentAuditService.instance.toJsonList()));
    } catch (_) {}

    if (changedDoc != null && DefaultFirebaseOptions.isConfigured) {
      try {
        await FirebaseFirestore.instance
            .collection('enterprise_documents')
            .doc(changedDoc.id)
            .set(changedDoc.toJson(), SetOptions(merge: true));
      } catch (_) {}
    }
    notifyListeners();
  }

  void _seedInitialKnowledgeBase() {
    if (_documents.isNotEmpty) return;
    final now = DateTime.now();
    _documents.addAll([
      EnterpriseDocument(
        id: 'doc_sop_pos_001',
        title: 'Standard Operating Procedure: POS Checkout & Shift Reconciliation',
        category: 'Operations',
        description: 'Mandatory cashier checkout, credit threshold approval, and end-of-shift cash count SOP.',
        content: '# POS CHECKOUT & SHIFT RECONCILIATION SOP\n\n'
            '1. Scan item barcodes or select branch items.\n'
            '2. Credit sales above the configured approval limit require a Supervisor or Owner 4-digit PIN.\n'
            '3. At shift close, count physical drawer cash and reconcile against expected system cash.',
        ownerId: 'boss_default',
        businessId: 'biz_001',
        createdBy: 'TMG Consulting',
        createdAt: now.subtract(const Duration(days: 5)),
        updatedAt: now.subtract(const Duration(days: 5)),
        tags: ['SOP', 'POS', 'Shift Close', 'Compliance'],
        version: 'v1.0',
        documentStatus: DocumentWorkflowStatus.approved,
        classification: DocumentClassification.internal,
        isPinned: true,
        versions: [
          DocumentVersion(
            versionLabel: 'v1.0',
            content: '# POS CHECKOUT & SHIFT RECONCILIATION SOP\n\nInitial approved SOP.',
            editorName: 'TMG Consulting',
            changeSummary: 'Initial approved baseline',
            timestamp: now.subtract(const Duration(days: 5)),
          ),
        ],
      ),
      EnterpriseDocument(
        id: 'doc_hr_conduct_002',
        title: 'Employee Code of Conduct & PIN Security Policy',
        category: 'HR',
        description: 'Branch PIN confidentiality, anti-fraud rules, and attendance compliance policy.',
        content: '# EMPLOYEE CODE OF CONDUCT & PIN SECURITY\n\n'
            '1. Never share your personal 4-digit branch PIN.\n'
            '2. Every stock adjustment must include an accurate audit reason.\n'
            '3. Report low stock or damaged goods immediately via TMG.',
        ownerId: 'boss_default',
        businessId: 'biz_001',
        createdBy: 'TMG Consulting',
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now.subtract(const Duration(days: 3)),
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
    required String content,
    String description = '',
    List<String> tags = const [],
    DocumentClassification classification = DocumentClassification.internal,
    String priority = 'Normal',
    bool autoApprove = false,
  }) {
    if (!user.hasPermission(DocumentPermission.createDocuments)) {
      return (error: 'Permission denied: ${user.roleCode} cannot create documents.', document: null);
    }
if (title.trim().isEmpty || content.trim().isEmpty) {
return (error: 'Document title and content are required.', document: null);
}
final now = DateTime.now();
final canApprove = autoApprove && user.hasPermission(DocumentPermission.approveDocuments);
final doc = EnterpriseDocument(
id: 'doc_${now.microsecondsSinceEpoch}',
title: title.trim(),
category: category.trim().isEmpty ? 'Executive' : category.trim(),
description: description.trim(),
content: content.trim(),
ownerId: user.userId,
businessId: user.businessId,
branchId: user.branchId,
createdBy: user.userName,
createdAt: now,
updatedAt: now,
tags: tags,
version: 'v1.0',
documentStatus: canApprove ? DocumentWorkflowStatus.approved : DocumentWorkflowStatus.draft,
classification: classification,
priority: priority,
versions: [
DocumentVersion(
versionLabel: 'v1.0',
content: content.trim(),
editorName: user.userName,
changeSummary: 'Initial version created',
timestamp: now,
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
required String updatedContent,
required String changeSummary,
bool majorBump = false,
}) {
if (!user.hasPermission(DocumentPermission.editDocuments)) {
return 'Permission denied: ${user.roleCode} cannot edit documents.';
}
final doc = findById(documentId);
if (doc == null) return 'Document not found.';
final parts = doc.version.replaceFirst('v', '').split('.');
final major = int.tryParse(parts.isNotEmpty ? parts[0] : '1') ?? 1;
final minor = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
final nextVersion = majorBump ? 'v${major + 1}.0' : 'v$major.${minor + 1}';
doc.content = updatedContent.trim();
doc.version = nextVersion;
doc.updatedAt = DateTime.now();
doc.versions.insert(
0,
DocumentVersion(
versionLabel: nextVersion,
content: doc.content,
editorName: user.userName,
changeSummary: changeSummary.trim().isEmpty ? 'Updated document content' : changeSummary.trim(),
timestamp: doc.updatedAt,
),
);
DocumentAuditService.instance.record(
user: user,
document: doc,
action: 'Edited',
details: 'Saved $nextVersion: ${changeSummary.trim()}',
);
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
updatedContent: versionToRestore.content,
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
doc.deletedAt = DateTime.now();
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
doc.deletedAt = null;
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