import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../../firebase_options.dart';
import '../../../services/firebase/firebase_auth_guard.dart';
import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import '../../../services/compliance/enterprise_retention_legal_hold_engine.dart';
import '../../../services/security/audit_log_service.dart';
import '../../platform_v2/domain/platform_v2_models.dart';
import 'document_audit_service.dart';
import 'document_governance_service.dart';

enum PersistenceOutcome { committed, queuedOffline, failed }

class DocumentRepository extends ChangeNotifier {
  static final DocumentRepository instance = DocumentRepository._();
  DocumentRepository._();

  static const String _boxName = 'tmg_enterprise_doc_cloud_v3';
  static const String _draftsBoxName = 'tmg_doc_unsaved_drafts_v2';
  final List<EnterpriseDocument> _documents = <EnterpriseDocument>[];
  bool _hydrated = false;
  static int _idSeq = 0;

  List<EnterpriseDocument> get rawDocuments =>
      List<EnterpriseDocument>.unmodifiable(_documents);

  List<EnterpriseDocument> documentsForTenant(String businessId) {
    final cleanId = businessId.trim();
    if (cleanId.isEmpty) return const <EnterpriseDocument>[];
    return _documents
        .where((d) => d.businessId == cleanId)
        .toList(growable: false);
  }

  EnterpriseDocument? findById(String id) {
    for (final d in _documents) {
      if (d.id == id) return d;
    }
    return null;
  }

  EnterpriseDocument? findByIdForTenant(String businessId, String id) {
    final cleanId = businessId.trim();
    if (cleanId.isEmpty) return null;
    for (final d in _documents) {
      if (d.id == id && d.businessId == cleanId) return d;
    }
    return null;
  }

  @visibleForTesting
  void clearInMemoryCacheForTests() {
    _documents.clear();
  }

  CollectionReference<Map<String, dynamic>> _tenantDocsCollection(
    String businessId,
  ) {
    return FirebaseFirestore.instance
        .collection('businesses')
        .doc(businessId.trim())
        .collection('enterprise_documents');
  }

  Future<void> ensureHydrated() async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final rawDocs = box.get('documents');
      final rawAudits = box.get('audits');
      if (rawDocs is String && rawDocs.isNotEmpty) {
        final decoded = jsonDecode(rawDocs) as List<dynamic>;
        _documents
          ..clear()
          ..addAll(
            decoded
                .whereType<Map<dynamic, dynamic>>()
                .map(
                  (m) =>
                      EnterpriseDocument.fromJson(Map<String, dynamic>.from(m)),
                )
                .where((d) => d.businessId.trim().isNotEmpty),
          );
      }
      if (rawAudits is String && rawAudits.isNotEmpty) {
        DocumentAuditService.instance.loadFromJsonList(
          jsonDecode(rawAudits) as List<dynamic>,
        );
      }
    } on Exception catch (err) {
      debugPrint('DocumentRepository hydration fallback: $err');
    }
  }

  Future<void> upsertDocument(EnterpriseDocument doc) async {
    if (doc.businessId.trim().isEmpty) {
      throw StateError(
        'EnterpriseDocument must have an explicit tenant businessId.',
      );
    }
    final idx = _documents.indexWhere(
      (d) => d.id == doc.id && d.businessId == doc.businessId,
    );
    if (idx >= 0) {
      _documents[idx] = doc;
    } else {
      _documents.insert(0, doc);
    }
    await saveAndSync(doc);
  }

  static bool simulatePersistenceFailureForTest = false;

  PersistenceOutcome _lastPersistenceOutcome = PersistenceOutcome.queuedOffline;
  PersistenceOutcome get lastPersistenceOutcome => _lastPersistenceOutcome;

  Future<PersistenceOutcome> saveAndSync([
    EnterpriseDocument? changedDoc,
    bool throwOnLocalFailure = true,
  ]) async {
    try {
      if (simulatePersistenceFailureForTest) {
        throw StateError('Simulated local persistence failure');
      }
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.put(
        'documents',
        jsonEncode(_documents.map((d) => d.toJson()).toList()),
      );
      await box.put(
        'audits',
        jsonEncode(DocumentAuditService.instance.toJsonList()),
      );
    } catch (err) {
      _lastPersistenceOutcome = PersistenceOutcome.failed;
      debugPrint('DocumentRepository local persist error: $err');
      if (throwOnLocalFailure) {
        throw StateError('Document persistence failed: $err');
      }
      return PersistenceOutcome.failed;
    }

    var outcome = PersistenceOutcome.queuedOffline;
    if (changedDoc != null &&
        changedDoc.businessId.trim().isNotEmpty &&
        DefaultFirebaseOptions.isConfigured &&
        Firebase.apps.isNotEmpty) {
      try {
        final hasActor = await FirebaseAuthGuard.hasActiveLocalActor(
          businessId: changedDoc.businessId,
        );
        if (hasActor) {
          await _tenantDocsCollection(changedDoc.businessId)
              .doc(changedDoc.id)
              .set({
                ...changedDoc.toJson(),
                'branchId':
                    (changedDoc.branchId == null ||
                        changedDoc.branchId!.trim().isEmpty)
                    ? 'ALL'
                    : changedDoc.branchId!.trim(),
                'serverUpdatedAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
          outcome = PersistenceOutcome.committed;
        }
      } on Exception catch (err) {
        debugPrint('DocumentRepository offline queue: $err');
        outcome = PersistenceOutcome.queuedOffline;
      }
    }
    _lastPersistenceOutcome = outcome;
    notifyListeners();
    return outcome;
  }

  Future<void> saveRecoveryDraft({
    required String businessId,
    required String documentId,
    required String deltaJson,
    required String plainText,
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return;
    try {
      final box = Hive.isBoxOpen(_draftsBoxName)
          ? Hive.box(_draftsBoxName)
          : await Hive.openBox(_draftsBoxName);
      await box.put(
        '${cleanBiz}_$documentId',
        jsonEncode({
          'businessId': cleanBiz,
          'deltaJson': deltaJson,
          'plainText': plainText,
          'savedAtUtc': DateTime.now().toUtc().toIso8601String(),
        }),
      );
    } on Exception catch (err) {
      debugPrint('Draft autosave warning: $err');
    }
  }

  Future<Map<String, String>?> getRecoveryDraft({
    required String businessId,
    required String documentId,
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return null;
    try {
      final box = Hive.isBoxOpen(_draftsBoxName)
          ? Hive.box(_draftsBoxName)
          : await Hive.openBox(_draftsBoxName);
      final raw = box.get('${cleanBiz}_$documentId');
      if (raw is String && raw.isNotEmpty) {
        final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        if ((map['businessId'] ?? '') != cleanBiz) return null;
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

  Future<void> clearRecoveryDraft({
    required String businessId,
    required String documentId,
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return;
    try {
      final box = Hive.isBoxOpen(_draftsBoxName)
          ? Hive.box(_draftsBoxName)
          : await Hive.openBox(_draftsBoxName);
      await box.delete('${cleanBiz}_$documentId');
    } on Exception catch (err) {
      debugPrint('Draft clear warning: $err');
    }
  }

  Future<bool> acquireEditLock(
    TmgUserContext user,
    String documentId, {
    Duration lockTimeout = const Duration(minutes: 15),
  }) async {
    final doc = findByIdForTenant(user.businessId, documentId);
    if (doc == null) return false;
    if (doc.isLockedByOther(user.userId, lockTimeout: lockTimeout)) {
      return false;
    }

    if (DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty) {
      try {
        final hasActor = await FirebaseAuthGuard.hasActiveLocalActor(
          businessId: user.businessId,
        );
        if (hasActor) {
          final docRef = _tenantDocsCollection(user.businessId).doc(documentId);
          final acquired = await FirebaseFirestore.instance
              .runTransaction<bool>((tx) async {
                final snap = await tx.get(docRef);
                if (snap.exists) {
                  final data = snap.data() ?? <String, dynamic>{};
                  if ((data['businessId'] ?? user.businessId) !=
                      user.businessId) {
                    return false;
                  }
                  final currentHolder = (data['editingBy'] ?? '').toString();
                  final serverTs = data['editingSinceServer'];
                  DateTime? lockedSinceUtc;
                  if (serverTs is Timestamp) {
                    lockedSinceUtc = serverTs.toDate().toUtc();
                  } else if (data['editingSinceUtc'] != null) {
                    lockedSinceUtc = DateTime.tryParse(
                      data['editingSinceUtc'].toString(),
                    )?.toUtc();
                  }
                  if (currentHolder.isNotEmpty &&
                      currentHolder != user.userId &&
                      lockedSinceUtc != null &&
                      DateTime.now().toUtc().difference(lockedSinceUtc) <
                          lockTimeout) {
                    return false;
                  }
                }
                tx.set(docRef, {
                  'businessId': user.businessId,
                  'editingBy': user.userId,
                  'editingSinceUtc': DateTime.now().toUtc().toIso8601String(),
                  'editingSinceServer': FieldValue.serverTimestamp(),
                }, SetOptions(merge: true));
                return true;
              });
          if (!acquired) return false;
        }
      } on Exception catch (err) {
        debugPrint('Offline lock fallback: $err');
      }
    }

    doc.editingBy = user.userId;
    doc.editingSinceUtc = DateTime.now().toUtc();
    await saveAndSync(doc);
    return true;
  }

  Future<void> releaseEditLock(TmgUserContext user, String documentId) async {
    final doc = findByIdForTenant(user.businessId, documentId);
    if (doc == null) return;
    if (doc.editingBy == user.userId) {
      doc.editingBy = null;
      doc.editingSinceUtc = null;
      if (DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty) {
        try {
          final hasActor = await FirebaseAuthGuard.hasActiveLocalActor(
            businessId: user.businessId,
          );
          if (hasActor) {
            await _tenantDocsCollection(user.businessId).doc(documentId).set({
              'editingBy': null,
              'editingSinceUtc': null,
              'editingSinceServer': FieldValue.delete(),
            }, SetOptions(merge: true));
          }
        } on Exception catch (err) {
          debugPrint('Offline unlock queue: $err');
        }
      }
      await saveAndSync(doc);
    }
  }

  /// Seeds starter SOP documents strictly scoped to [user.businessId] if that
  /// tenant has no documents yet. Never writes to any shared or hardcoded tenant ID.
  void seedTenantStarterKnowledgeBase(TmgUserContext user) {
    final cleanBiz = user.businessId.trim();
    if (cleanBiz.isEmpty) return;
    if (_documents.any((d) => d.businessId == cleanBiz)) return;
    final nowUtc = DateTime.now().toUtc();
    _documents.addAll([
      EnterpriseDocument(
        id: 'doc_sop_pos${cleanBiz}001',
        title:
            'Standard Operating Procedure: POS Checkout & Shift Reconciliation',
        category: 'Operations',
        documentType: 'SOP',
        description: 'Mandatory cashier checkout, credit threshold approval, and end-of-shift cash count SOP.',
        contentPlainText:
            'POS CHECKOUT & SHIFT RECONCILIATION SOP\n\n'
            '1. Scan item barcodes or select branch items.\n'
            '2. Credit sales above the configured approval limit require a Supervisor or Owner PIN.\n'
            '3. At shift close, count physical drawer cash and reconcile against expected system cash.',
        ownerId: user.userId,
        businessId: cleanBiz,
        branchId: 'ALL',
        createdBy: user.userName,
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
            editorName: user.userName,
            changeSummary: 'Initial approved baseline',
            timestampUtc: nowUtc.subtract(const Duration(days: 5)),
          ),
        ],
      ),
      EnterpriseDocument(
        id: 'doc_hr_conduct${cleanBiz}_002',
        title: 'Employee Code of Conduct & PIN Security Policy',
        category: 'HR',
        documentType: 'Policy',
        description: 'Branch PIN confidentiality, anti-fraud rules, and attendance compliance policy.',
        contentPlainText:
            'EMPLOYEE CODE OF CONDUCT & PIN SECURITY\n\n'
            '1. Never share your personal branch PIN.\n'
            '2. Every stock adjustment must include an accurate audit reason.\n'
            '3. Report low stock or damaged goods immediately via TMG.',
        ownerId: user.userId,
        businessId: cleanBiz,
        branchId: 'ALL',
        createdBy: user.userName,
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
    String? documentNumber,
    String? contentDeltaJson,
    String? contentPlainText,
    String? content,
    String? templateId,
    String? documentType,
    OrganizationDocumentLocale localeSettings =
        const OrganizationDocumentLocale(),
    String description = '',
    List tags = const [],
    DocumentClassification classification = DocumentClassification.internal,
    String priority = 'Normal',
    bool autoApprove = false,
    String? aiSlug,
    int? qualityScore,
    String? qualityGate,
    bool? aiSourceLive,
  }) {
    if (user.businessId.trim().isEmpty) {
      return (
        error: 'A valid tenant businessId is required to create documents.',
        document: null,
      );
    }
    if (!user.hasPermission(DocumentPermission.createDocuments)) {
      return (
        error: 'Permission denied: ${user.roleCode} cannot create documents.',
        document: null,
      );
    }
    final resolvedPlain =
        (contentPlainText ??
                content ??
                (contentDeltaJson != null
                    ? DocumentMigrationEngine.deltaJsonToPlainText(
                        contentDeltaJson,
                      )
                    : ''))
            .trim();
    if (title.trim().isEmpty || resolvedPlain.isEmpty) {
      return (
        error: 'Document title and content are required.',
        document: null,
      );
    }
    final resolvedDelta =
        (contentDeltaJson != null && contentDeltaJson.trim().isNotEmpty)
        ? contentDeltaJson
        : DocumentMigrationEngine.plainTextToDeltaJson(resolvedPlain);
    final nowUtc = DateTime.now().toUtc();
    final canAutoApprove =
        autoApprove &&
        qualityGate != 'Draft Only' &&
        user.hasPermission(DocumentPermission.approveDocuments);
    final status = canAutoApprove
        ? DocumentWorkflowStatus.approved
        : DocumentWorkflowStatus.draft;
    final resolvedBranch =
        (user.branchId == null || user.branchId!.trim().isEmpty)
        ? 'ALL'
        : user.branchId!.trim();
    final doc = EnterpriseDocument(
      id: 'doc_${user.businessId}_${nowUtc.microsecondsSinceEpoch}_${++_idSeq}',
      documentNumber: documentNumber,
      title: title.trim(),
      category: category.trim().isEmpty ? 'General' : category.trim(),
      documentType: documentType ?? category,
      aiSlug: aiSlug,
      qualityScore: qualityScore,
      qualityGate: qualityGate,
      aiSourceLive: aiSourceLive,
      description: description.trim(),
      contentDeltaJson: resolvedDelta,
      contentPlainText: resolvedPlain,
      templateId: templateId,
      ownerId: user.userId,
      businessId: user.businessId.trim(),
      branchId: resolvedBranch,
      createdBy: user.userName,
      createdAtUtc: nowUtc,
      updatedAtUtc: nowUtc,
      approvedAtUtc: canAutoApprove ? nowUtc : null,
      tags: tags.isEmpty ? [category] : tags,
      version: 'v1.0',
      revisionNumber: 1,
      documentStatus: status,
      classification: classification,
      priority: priority,
      localeSettings: localeSettings,
      versions: [
        DocumentVersion(
          versionLabel: 'v1.0',
          contentDeltaJson: resolvedDelta,
          contentPlainText: resolvedPlain,
          editorName: user.userName,
          changeSummary: templateId != null
              ? 'Created from template ($templateId)'
              : 'Initial document created',
          timestampUtc: nowUtc,
        ),
      ],
    );
    _documents.insert(0, doc);
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'Created',
      details:
          'Created ${doc.title} (${doc.version}) [${doc.classification.label}]',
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
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
    if (!user.hasPermission(DocumentPermission.editDocuments)) {
      return 'Permission denied: ${user.roleCode} cannot edit documents.';
    }
    final doc = findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    final govState = DocumentGovernanceService.instance
        .recordFor(doc.id)
        .lifecycleState;
    if (govState == DocumentLifecycleState.legalHold ||
        EnterpriseRetentionLegalHoldEngine.isRecordUnderHold(
          user.businessId,
          doc.id,
        ) ||
        EnterpriseRetentionLegalHoldEngine.isRecordUnderHold(
          user.businessId,
          doc.documentNumber,
        )) {
      return 'Compliance Block: Document is under LEGAL HOLD and cannot be modified.';
    }
    if (doc.documentStatus == DocumentWorkflowStatus.published ||
        doc.documentStatus == DocumentWorkflowStatus.superseded) {
      return 'Lifecycle Lock: ${doc.documentStatus.label} records are immutable; create a new controlled revision instead.';
    }
    if (doc.isLockedByOther(user.userId)) {
      return 'Document is currently locked for editing by another user.';
    }
    final resolvedPlain =
        (updatedPlainText ??
                updatedContent ??
                (updatedDeltaJson != null
                    ? DocumentMigrationEngine.deltaJsonToPlainText(
                        updatedDeltaJson,
                      )
                    : ''))
            .trim();
    final resolvedDelta =
        (updatedDeltaJson != null && updatedDeltaJson.trim().isNotEmpty)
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
        changeSummary: changeSummary.trim().isEmpty
            ? 'Updated document content'
            : changeSummary.trim(),
        timestampUtc: doc.updatedAtUtc,
      ),
    );
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'Edited',
      details: 'Saved $nextVersion: ${changeSummary.trim()}',
    );
    clearRecoveryDraft(businessId: user.businessId, documentId: documentId);
    saveAndSync(doc);
    return null;
  }

  String? restoreVersion({
    required TmgUserContext user,
    required String documentId,
    required DocumentVersion versionToRestore,
  }) {
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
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
    final doc = findByIdForTenant(user.businessId, documentId)!;
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'Restored',
      details:
          'Restored content from ${versionToRestore.versionLabel} into ${doc.version}',
    );
    saveAndSync(doc);
    return null;
  }

  void toggleStar(TmgUserContext user, String documentId) {
    final doc = findByIdForTenant(user.businessId, documentId);
    if (doc == null) return;
    doc.isStarred = !doc.isStarred;
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: doc.isStarred ? 'Starred' : 'Unstarred',
      details:
          '${doc.isStarred ? "Starred" : "Unstarred"} ${doc.documentNumber}',
    );
    saveAndSync(doc);
  }

  void togglePin(TmgUserContext user, String documentId) {
    final doc = findByIdForTenant(user.businessId, documentId);
    if (doc == null) return;
    doc.isPinned = !doc.isPinned;
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: doc.isPinned ? 'Pinned' : 'Unpinned',
      details: '${doc.isPinned ? "Pinned" : "Unpinned"} ${doc.documentNumber}',
    );
    saveAndSync(doc);
  }

  String? moveToRecycleBin({
    required TmgUserContext user,
    required String documentId,
  }) {
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
    final doc = findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    final govState = DocumentGovernanceService.instance
        .recordFor(doc.id)
        .lifecycleState;
    if (govState == DocumentLifecycleState.legalHold ||
        EnterpriseRetentionLegalHoldEngine.isRecordUnderHold(
          user.businessId,
          doc.id,
        ) ||
        EnterpriseRetentionLegalHoldEngine.isRecordUnderHold(
          user.businessId,
          doc.documentNumber,
        )) {
      return 'Compliance Block: Document is under LEGAL HOLD and cannot be deleted.';
    }
    if (!user.hasPermission(DocumentPermission.deleteDocuments)) {
      return 'Permission denied: ${user.roleCode} cannot delete documents.';
    }
    if (doc.documentStatus == DocumentWorkflowStatus.published) {
      return 'Compliance Block: Published controlled records must be archived or superseded rather than deleted.';
    }
    doc.isDeleted = true;
    doc.deletedAtUtc = DateTime.now().toUtc();
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'SoftDeleted',
      details:
          'Moved ${doc.documentNumber} ${doc.title} (${doc.version}) to Recycle Bin',
    );
    AuditLogService.record(
      businessId: user.businessId,
      actorName: user.userName,
      actorRole: user.roleCode,
      action: 'DOCUMENT_SOFT_DELETED',
      details: 'Moved ${doc.documentNumber} (${doc.id}) to Recycle Bin',
    );
    saveAndSync(doc);
    return null;
  }

  String? restoreFromRecycleBin({
    required TmgUserContext user,
    required String documentId,
  }) {
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
    if (!user.hasPermission(DocumentPermission.deleteDocuments)) {
      return 'Permission denied: ${user.roleCode} cannot restore deleted documents.';
    }
    final doc = findByIdForTenant(user.businessId, documentId);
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

  Future<String?> saveNewVersionAsync({
    required TmgUserContext user,
    required String documentId,
    String? updatedDeltaJson,
    String? updatedPlainText,
    String? updatedContent,
    required String changeSummary,
    bool majorBump = false,
  }) async {
    final err = saveNewVersion(
      user: user,
      documentId: documentId,
      updatedDeltaJson: updatedDeltaJson,
      updatedPlainText: updatedPlainText,
      updatedContent: updatedContent,
      changeSummary: changeSummary,
      majorBump: majorBump,
    );
    if (err != null) return err;
    final doc = findByIdForTenant(user.businessId, documentId);
    final outcome = await saveAndSync(doc, false);
    if (outcome == PersistenceOutcome.failed) {
      return 'Persistence failure: revision could not be saved.';
    }
    return null;
  }

  Future<String?> restoreVersionAsync({
    required TmgUserContext user,
    required String documentId,
    required DocumentVersion versionToRestore,
  }) async {
    final err = restoreVersion(
      user: user,
      documentId: documentId,
      versionToRestore: versionToRestore,
    );
    if (err != null) return err;
    final doc = findByIdForTenant(user.businessId, documentId);
    final outcome = await saveAndSync(doc, false);
    if (outcome == PersistenceOutcome.failed) {
      return 'Persistence failure: restored version could not be saved.';
    }
    return null;
  }
}
