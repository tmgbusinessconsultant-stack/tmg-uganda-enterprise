import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';

import '../../models/auth_session_context.dart';
import '../../models/document_governance_models.dart';
import '../../models/enterprise_collaboration_models.dart';
import '../../models/enterprise_workspace_models.dart';
import '../../models/personal_finance_models.dart';
import 'enterprise_document_governance_service.dart';

import 'dart:math';

import 'enterprise_workspace_matrix_service.dart';
import 'compliance_operations_service.dart';
import 'magic_link_delivery_service.dart';
import 'tmg_dynamic_quota_service.dart';

/// Tenant-scoped, session-enforced governance & collaboration repository
/// backed by Hive offline persistence and Firestore write-through sync.
class TenantGovernanceRepository {
  static const String defaultBoxName = 'tmg_governance_p5_box';

  final String hiveBoxName;
  final FirebaseFirestore? firestore;
  final bool inMemoryOnly;

  // Tenant-partitioned persisted state maps
  final Map<String, List<DocumentWorkflow>> _workflowsByTenant = {};
  final Map<String, List<DocumentSignature>> _signaturesByTenant = {};
  final Map<String, Map<String, RetentionPolicy>> _retentionByTenant = {};
  final Map<String, Map<String, List<DocumentVersion>>> _versionsByTenant = {};
  final Map<String, List<AuditEntry>> _auditByTenant = {};
  final Map<String, List<DocumentShareGrant>> _grantsByTenant = {};
  final Map<String, List<DocumentComment>> _commentsByTenant = {};
  final Map<String, List<CollaborationSpace>> _spacesByTenant = {};
  final Map<String, Map<String, MultiStageApprovalState>> _matrixByTenant = {};
  final Map<String, Map<String, ExternalSessionTelemetry>> _telemetryByTenant =
      {};
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
  _realtimeSubs = {};

  TenantGovernanceRepository({
    this.hiveBoxName = defaultBoxName,
    this.firestore,
    this.inMemoryOnly = false,
  });

  /// Rehydrates all tenant governance state and hash-chained audit logs from Hive disk storage.
  Future<void> rehydrateFromStorage() async {
    if (inMemoryOnly) return;
    final box = await Hive.openBox<String>(hiveBoxName);
    _workflowsByTenant.clear();
    _signaturesByTenant.clear();
    _retentionByTenant.clear();
    _versionsByTenant.clear();
    _auditByTenant.clear();
    _grantsByTenant.clear();
    _commentsByTenant.clear();
    _spacesByTenant.clear();
    _matrixByTenant.clear();

    for (final key in box.keys) {
      final tenantId = key.toString();
      final raw = box.get(tenantId);
      if (raw == null || raw.isEmpty) continue;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;

      final wfs = (decoded['workflows'] as List? ?? const [])
          .map(
            (e) =>
                DocumentWorkflow.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
      if (wfs.isNotEmpty) _workflowsByTenant[tenantId] = wfs;

      final sigs = (decoded['signatures'] as List? ?? const [])
          .map(
            (e) =>
                DocumentSignature.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
      if (sigs.isNotEmpty) _signaturesByTenant[tenantId] = sigs;

      final retMap = <String, RetentionPolicy>{};
      final rawRet = decoded['retention'] as Map? ?? const {};
      rawRet.forEach((docId, val) {
        if (val is Map) {
          retMap[docId.toString()] = RetentionPolicy.fromMap(
            Map<String, dynamic>.from(val),
          );
        }
      });
      if (retMap.isNotEmpty) _retentionByTenant[tenantId] = retMap;

      final verMap = <String, List<DocumentVersion>>{};
      final rawVer = decoded['versions'] as Map? ?? const {};
      rawVer.forEach((docId, listVal) {
        if (listVal is List) {
          verMap[docId.toString()] = listVal
              .map(
                (v) => DocumentVersion.fromMap(
                  Map<String, dynamic>.from(v as Map),
                ),
              )
              .toList();
        }
      });
      if (verMap.isNotEmpty) _versionsByTenant[tenantId] = verMap;

      final audits = (decoded['auditTrail'] as List? ?? const [])
          .map((e) => AuditEntry.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (audits.isNotEmpty) _auditByTenant[tenantId] = audits;

      final grants = (decoded['shareGrants'] as List? ?? const [])
          .map((e) => _shareGrantFromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (grants.isNotEmpty) _grantsByTenant[tenantId] = grants;

      final comments = (decoded['comments'] as List? ?? const [])
          .map((e) => _commentFromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (comments.isNotEmpty) _commentsByTenant[tenantId] = comments;

      final spaces = (decoded['spaces'] as List? ?? const [])
          .map((e) => _spaceFromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (spaces.isNotEmpty) _spacesByTenant[tenantId] = spaces;

      final matrixMap = <String, MultiStageApprovalState>{};
      final rawMatrix = decoded['approvalMatrix'] as Map? ?? const {};
      rawMatrix.forEach((wfId, val) {
        if (val is Map) {
          matrixMap[wfId.toString()] = _matrixFromMap(
            Map<String, dynamic>.from(val),
          );
        }
      });
      if (matrixMap.isNotEmpty) _matrixByTenant[tenantId] = matrixMap;
    }
  }

  /// Hydrates a remote Firestore governance_state snapshot into memory (and Hive if disk-backed).
  Future<void> applyRemoteGovernanceSnapshot(
    String tenantId,
    Map<String, dynamic> decoded,
  ) async {
    final wfs = (decoded['workflows'] as List? ?? const [])
        .map(
          (e) => DocumentWorkflow.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
    if (wfs.isNotEmpty) _workflowsByTenant[tenantId] = wfs;

    final sigs = (decoded['signatures'] as List? ?? const [])
        .map(
          (e) => DocumentSignature.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
    if (sigs.isNotEmpty) _signaturesByTenant[tenantId] = sigs;

    final grants = (decoded['shareGrants'] as List? ?? const [])
        .map((e) => _shareGrantFromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (grants.isNotEmpty) _grantsByTenant[tenantId] = grants;

    final retMap = <String, RetentionPolicy>{};
    final rawRet = decoded['retention'] as Map? ?? const {};
    rawRet.forEach((docId, val) {
      if (val is Map) {
        retMap[docId.toString()] = RetentionPolicy.fromMap(
          Map<String, dynamic>.from(val),
        );
      }
    });
    if (retMap.isNotEmpty) _retentionByTenant[tenantId] = retMap;

    final verMap = <String, List<DocumentVersion>>{};
    final rawVer = decoded['versions'] as Map? ?? const {};
    rawVer.forEach((docId, listVal) {
      if (listVal is List) {
        verMap[docId.toString()] = listVal
            .map(
              (v) =>
                  DocumentVersion.fromMap(Map<String, dynamic>.from(v as Map)),
            )
            .toList();
      }
    });
    if (verMap.isNotEmpty) _versionsByTenant[tenantId] = verMap;

    final audits = (decoded['auditTrail'] as List? ?? const [])
        .map((e) => AuditEntry.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (audits.isNotEmpty) _auditByTenant[tenantId] = audits;

    final comments = (decoded['comments'] as List? ?? const [])
        .map((e) => _commentFromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (comments.isNotEmpty) _commentsByTenant[tenantId] = comments;

    final spaces = (decoded['spaces'] as List? ?? const [])
        .map((e) => _spaceFromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (spaces.isNotEmpty) _spacesByTenant[tenantId] = spaces;

    final matrixMap = <String, MultiStageApprovalState>{};
    final rawMatrix = decoded['approvalMatrix'] as Map? ?? const {};
    rawMatrix.forEach((wfId, val) {
      if (val is Map) {
        matrixMap[wfId.toString()] = _matrixFromMap(
          Map<String, dynamic>.from(val),
        );
      }
    });
    if (matrixMap.isNotEmpty) _matrixByTenant[tenantId] = matrixMap;

    if (!inMemoryOnly) {
      final box = await Hive.openBox<String>(hiveBoxName);
      await box.put(tenantId, jsonEncode(decoded));
    }
  }

  /// Subscribes to live multi-branch Firestore updates for the active tenant.
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  startRealtimeTenantSync(
    AuthSessionContext session, {
    void Function(String tenantId)? onRemoteUpdate,
  }) {
    if (firestore == null) return null;
    final tenantId = session.tenantId;
    _realtimeSubs[tenantId]?.cancel();
    final sub = firestore!
        .collection('tenants')
        .doc(tenantId)
        .collection('governance_state')
        .doc('current')
        .snapshots()
        .listen((snap) async {
          final data = snap.data();
          if (data == null || data.isEmpty) return;
          await applyRemoteGovernanceSnapshot(tenantId, data);
          onRemoteUpdate?.call(tenantId);
        });
    _realtimeSubs[tenantId] = sub;
    return sub;
  }

  Future<void> stopRealtimeTenantSync(String tenantId) async {
    final sub = _realtimeSubs.remove(tenantId);
    await sub?.cancel();
  }

  Future<void> disposeRealtimeSync() async {
    final subs = _realtimeSubs.values.toList();
    _realtimeSubs.clear();
    for (final s in subs) {
      await s.cancel();
    }
  }

  Future<void> _persistTenant(String tenantId) async {
    if (inMemoryOnly) return;
    final payload = <String, dynamic>{
      'tenantId': tenantId,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'workflows': (_workflowsByTenant[tenantId] ?? const [])
          .map((w) => w.toMap())
          .toList(),
      'signatures': (_signaturesByTenant[tenantId] ?? const [])
          .map((s) => s.toMap())
          .toList(),
      'retention': (_retentionByTenant[tenantId] ?? const {}).map(
        (k, v) => MapEntry(k, v.toMap()),
      ),
      'versions': (_versionsByTenant[tenantId] ?? const {}).map(
        (k, list) => MapEntry(k, list.map((v) => v.toMap()).toList()),
      ),
      'auditTrail': (_auditByTenant[tenantId] ?? const [])
          .map((a) => a.toMap())
          .toList(),
      'shareGrants': (_grantsByTenant[tenantId] ?? const [])
          .map((g) => _shareGrantToStorageMap(g))
          .toList(),
      'comments': (_commentsByTenant[tenantId] ?? const [])
          .map((c) => c.toMap())
          .toList(),
      'spaces': (_spacesByTenant[tenantId] ?? const [])
          .map((s) => s.toMap())
          .toList(),
      'approvalMatrix': (_matrixByTenant[tenantId] ?? const {}).map(
        (k, v) => MapEntry(k, _matrixToMap(v)),
      ),
    };
    final box = await Hive.openBox<String>(hiveBoxName);
    await box.put(tenantId, jsonEncode(payload));
    if (firestore != null) {
      try {
        await firestore!
            .collection('tenants')
            .doc(tenantId)
            .collection('governance_state')
            .doc('current')
            .set(payload, SetOptions(merge: true));
      } catch (_) {
        // Offline-first: local Hive write already committed
      }
    }
  }

  // ---- Automatic Tenant-Isolated Query Methods (Always Scoped to session.tenantId) ----
  List<DocumentWorkflow> workflowsForSession(AuthSessionContext session) =>
      List.unmodifiable(_workflowsByTenant[session.tenantId] ?? const []);
  List<DocumentSignature> signaturesForSession(AuthSessionContext session) =>
      List.unmodifiable(_signaturesByTenant[session.tenantId] ?? const []);
  List<AuditEntry> auditTrailForSession(AuthSessionContext session) =>
      List.unmodifiable(_auditByTenant[session.tenantId] ?? const []);
  List<DocumentShareGrant> shareGrantsForSession(AuthSessionContext session) =>
      List.unmodifiable(_grantsByTenant[session.tenantId] ?? const []);
  List<DocumentComment> commentsForSession(AuthSessionContext session) =>
      List.unmodifiable(_commentsByTenant[session.tenantId] ?? const []);
  List<CollaborationSpace> spacesForSession(AuthSessionContext session) =>
      List.unmodifiable(_spacesByTenant[session.tenantId] ?? const []);
  RetentionPolicy? retentionForDocument(
    AuthSessionContext session,
    String documentId,
  ) => _retentionByTenant[session.tenantId]?[documentId];
  List<DocumentVersion> versionsForDocument(
    AuthSessionContext session,
    String documentId,
  ) => List.unmodifiable(
    _versionsByTenant[session.tenantId]?[documentId] ?? const [],
  );
  MultiStageApprovalState? matrixStateForWorkflow(
    AuthSessionContext session,
    String workflowId,
  ) => _matrixByTenant[session.tenantId]?[workflowId];

  /// Verifies the SHA-256 hash chain strictly within the authenticated tenant boundary.
  bool verifyAuditChainForSession(AuthSessionContext session) {
    final entries = _auditByTenant[session.tenantId] ?? const [];
    String expectedPrev = AuditEntry.genesisHash;
    for (final entry in entries) {
      if (entry.previousHash != expectedPrev) return false;
      if (!entry.hasValidHash()) return false;
      expectedPrev = entry.entryHash;
    }
    return true;
  }

  void appendOperationalAudit({
    required AuthSessionContext session,
    required String entityId,
    required String entityType,
    required String action,
    Map<String, dynamic> metadata = const {},
  }) {
    _appendTenantAudit(
      session: session,
      entityId: entityId,
      entityType: entityType,
      action: action,
      metadata: metadata,
    );
  }

  void _appendTenantAudit({
    required AuthSessionContext session,
    required String entityId,
    required String entityType,
    required String action,
    Map<String, dynamic> metadata = const {},
  }) {
    final spec = TmgDynamicQuotaService.resolveTier(session.tierKey);
    if (!spec.hasAuditTrail &&
        !action.contains('Denied') &&
        !action.contains('Blocked')) {
      return;
    }
    final list = _auditByTenant.putIfAbsent(session.tenantId, () => []);
    final prevHash = list.isEmpty
        ? AuditEntry.genesisHash
        : list.last.entryHash;
    final now = DateTime.now();
    final scopedMeta = <String, dynamic>{
      ...metadata,
      'tenantId': session.tenantId,
    };
    list.add(
      AuditEntry(
        id: 'aud${now.microsecondsSinceEpoch}${list.length}',
        entityId: entityId,
        entityType: entityType,
        action: action,
        performedBy: session.uid,
        timestamp: now,
        metadata: scopedMeta,
        previousHash: prevHash,
      ),
    );
  }

  // ---- Session-Enforced Governance & Collaboration Operations ----
  Future<GovernanceActionResult<DocumentVersion>> createVersion({
    required AuthSessionContext session,
    required TmgVaultDocument document,
    String changeSummary = 'Version snapshot',
  }) async {
    if (session.isExternal) {
      _appendTenantAudit(
        session: session,
        entityId: document.id,
        entityType: 'document',
        action: 'AccessDenied',
        metadata: {'operation': 'createVersion'},
      );
      await _persistTenant(session.tenantId);
      return const GovernanceActionResult<DocumentVersion>(
        success: false,
        error: 'External sessions cannot create document versions.',
      );
    }
    final tenantVersions = _versionsByTenant.putIfAbsent(
      session.tenantId,
      () => {},
    );
    final list = tenantVersions.putIfAbsent(document.id, () => []);
    final nextNum = list.length + 1;
    final version = DocumentVersion(
      id: 'ver${document.id}_v$nextNum',
      documentId: document.id,
      versionNumber: nextNum,
      title: document.title,
      extractedText: document.extractedText,
      createdBy: session.uid,
      changeSummary: changeSummary,
    );
    list.add(version);
    _appendTenantAudit(
      session: session,
      entityId: document.id,
      entityType: 'version',
      action: 'DocumentVersionCreated',
      metadata: {'versionNumber': nextNum, 'contentHash': version.contentHash},
    );
    await _persistTenant(session.tenantId);
    return GovernanceActionResult<DocumentVersion>(
      success: true,
      data: version,
    );
  }

  Future<GovernanceActionResult<DocumentWorkflow>> submitWorkflowWithMatrix({
    required AuthSessionContext session,
    required TmgVaultDocument document,
    required double amountUsd,
    String workflowType = 'approval',
    String comments = '',
  }) async {
    if (session.isExternal) {
      return const GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error: 'External sessions cannot submit workflows.',
      );
    }
    final spec = TmgDynamicQuotaService.resolveTier(session.tierKey);
    if (!spec.workflowsEnabled) {
      return GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error: 'Workflows not enabled on ${spec.displayName}.',
        requiredUpgradeTier: 'business',
      );
    }
    final now = DateTime.now();
    final wfs = _workflowsByTenant.putIfAbsent(session.tenantId, () => []);
    final wf = DocumentWorkflow(
      id: 'wf${now.microsecondsSinceEpoch}_${wfs.length}',
      documentId: document.id,
      workflowType: workflowType,
      status: 'submitted',
      submittedBy: session.uid,
      submittedAt: now,
      comments: comments,
    );
    wfs.add(wf);
    final rule = EnterpriseWorkspaceMatrixService.resolveMatrixRule(amountUsd);
    final matrixState = MultiStageApprovalState(
      workflowId: wf.id,
      amountUsd: amountUsd,
      matchedRule: rule,
    );
    _matrixByTenant.putIfAbsent(session.tenantId, () => {})[wf.id] =
        matrixState;
    _appendTenantAudit(
      session: session,
      entityId: document.id,
      entityType: 'workflow',
      action: 'DocumentSubmitted',
      metadata: {
        'workflowId': wf.id,
        'amountUsd': amountUsd,
        'requiredTitles': rule.requiredApproverTitles,
      },
    );
    await _persistTenant(session.tenantId);
    return GovernanceActionResult<DocumentWorkflow>(success: true, data: wf);
  }

  /// Approves a workflow stage strictly using the session's verified titles & uid (preventing identity spoofing & self-approval).
  Future<GovernanceActionResult<MultiStageApprovalState>> approveWorkflowStage({
    required AuthSessionContext session,
    required String workflowId,
  }) async {
    final wfs = _workflowsByTenant[session.tenantId] ?? [];
    final wfIdx = wfs.indexWhere((w) => w.id == workflowId);
    if (wfIdx == -1) {
      return const GovernanceActionResult<MultiStageApprovalState>(
        success: false,
        error: 'Workflow not found in current tenant.',
      );
    }
    final wf = wfs[wfIdx];
    if (wf.submittedBy == session.uid && !session.hasRole('administrator')) {
      _appendTenantAudit(
        session: session,
        entityId: wf.documentId,
        entityType: 'workflow',
        action: 'PermissionDenied',
        metadata: {'reason': 'self_approval_blocked', 'workflowId': workflowId},
      );
      await _persistTenant(session.tenantId);
      return const GovernanceActionResult<MultiStageApprovalState>(
        success: false,
        error: 'Segregation of duties: submitter cannot self-approve.',
      );
    }
    final matrixMap = _matrixByTenant[session.tenantId];
    final currentMatrix = matrixMap?[workflowId];
    if (currentMatrix == null) {
      return const GovernanceActionResult<MultiStageApprovalState>(
        success: false,
        error: 'Approval matrix not initialized for workflow.',
      );
    }
    if (currentMatrix.approvedByActors.contains(session.uid)) {
      return const GovernanceActionResult<MultiStageApprovalState>(
        success: false,
        error: 'Actor has already signed off on this workflow.',
      );
    }
    final matchingTitles = currentMatrix.missingTitles
        .where((reqTitle) => session.hasTitle(reqTitle))
        .toList();
    if (matchingTitles.isEmpty) {
      _appendTenantAudit(
        session: session,
        entityId: wf.documentId,
        entityType: 'workflow',
        action: 'PermissionDenied',
        metadata: {
          'reason': 'missing_required_executive_title',
          'missingTitles': currentMatrix.missingTitles,
          'sessionTitles': session.titles.toList(),
        },
      );
      await _persistTenant(session.tenantId);
      return GovernanceActionResult<MultiStageApprovalState>(
        success: false,
        error:
            'Session lacks required approval title (${currentMatrix.missingTitles.join(' or ')}).',
      );
    }
    final satisfiedTitle = matchingTitles.first;
    final nextState = MultiStageApprovalState(
      workflowId: workflowId,
      amountUsd: currentMatrix.amountUsd,
      matchedRule: currentMatrix.matchedRule,
      approvedByActors: [...currentMatrix.approvedByActors, session.uid],
      approvedByTitles: [...currentMatrix.approvedByTitles, satisfiedTitle],
    );
    matrixMap![workflowId] = nextState;
    if (nextState.isSatisfied) {
      wfs[wfIdx] = wf.copyWith(
        status: 'approved',
        approvedBy: session.uid,
        approvedAt: DateTime.now(),
      );
    }
    _appendTenantAudit(
      session: session,
      entityId: wf.documentId,
      entityType: 'workflow',
      action: nextState.isSatisfied
          ? 'DocumentApproved'
          : 'MatrixStageApproved',
      metadata: {
        'workflowId': workflowId,
        'title': satisfiedTitle,
        'isSatisfied': nextState.isSatisfied,
      },
    );
    await _persistTenant(session.tenantId);
    return GovernanceActionResult<MultiStageApprovalState>(
      success: true,
      data: nextState,
    );
  }

  Future<GovernanceActionResult<DocumentSignature>> applySignatureStamp({
    required AuthSessionContext session,
    required TmgVaultDocument document,
    String ipAddress = '0.0.0.0',
  }) async {
    final spec = TmgDynamicQuotaService.resolveTier(session.tierKey);
    if (!spec.eSignatureEnabled || session.isExternal) {
      return const GovernanceActionResult<DocumentSignature>(
        success: false,
        error: 'Signature stamp not permitted for current session or tier.',
      );
    }
    final now = DateTime.now();
    final signerLabel = session.displayName.isNotEmpty
        ? session.displayName
        : session.uid;
    final hash = DocumentSignature.computeStampHash(
      documentId: document.id,
      signerId: session.uid,
      signerName: signerLabel,
      signedAt: now,
      contentSnapshot:
          '${session.tenantId}:${document.title}:${document.extractedText}',
    );
    final sigs = _signaturesByTenant.putIfAbsent(session.tenantId, () => []);
    final sig = DocumentSignature(
      id: 'sig${now.microsecondsSinceEpoch}_${sigs.length}',
      documentId: document.id,
      signerId: session.uid,
      signerName: signerLabel,
      signedAt: now,
      signatureHash: hash,
      ipAddress: ipAddress,
    );
    sigs.add(sig);
    _appendTenantAudit(
      session: session,
      entityId: document.id,
      entityType: 'signature',
      action: 'DocumentSigned',
      metadata: {'signatureId': sig.id, 'signatureHash': hash},
    );
    await _persistTenant(session.tenantId);
    return GovernanceActionResult<DocumentSignature>(success: true, data: sig);
  }

  Future<GovernanceActionResult<RetentionPolicy>> applyRetentionPolicy({
    required AuthSessionContext session,
    required TmgVaultDocument document,
    required RetentionPolicy policy,
  }) async {
    final spec = TmgDynamicQuotaService.resolveTier(session.tierKey);
    if (!spec.retentionPoliciesEnabled || session.isExternal) {
      return const GovernanceActionResult<RetentionPolicy>(
        success: false,
        error: 'Retention policies not enabled for current session or tier.',
      );
    }
    _retentionByTenant.putIfAbsent(session.tenantId, () => {})[document.id] =
        policy;
    _appendTenantAudit(
      session: session,
      entityId: document.id,
      entityType: 'retention_policy',
      action: 'RetentionLockApplied',
      metadata: {
        'policyName': policy.name,
        'jurisdiction': policy.jurisdiction,
        'retentionYears': policy.retentionYears,
      },
    );
    await _persistTenant(session.tenantId);
    return GovernanceActionResult<RetentionPolicy>(success: true, data: policy);
  }

  Future<GovernanceActionResult<DocumentComment>> addComment({
    required AuthSessionContext session,
    required TmgVaultDocument document,
    required int versionNumber,
    required String text,
    String? parentCommentId,
    List<String> mentions = const [],
  }) async {
    final commentErr = GovernanceInputValidator.validateComment(text);
    if (commentErr != null) {
      return GovernanceActionResult(success: false, error: commentErr);
    }
    final comments = _commentsByTenant.putIfAbsent(
      session.tenantId,
      () => <DocumentComment>[],
    );
    final now = DateTime.now();
    final comment = DocumentComment(
      id: 'cmt_${now.microsecondsSinceEpoch}_${comments.length}',
      documentId: document.id,
      versionNumber: versionNumber,
      parentCommentId: parentCommentId,
      authorId: session.uid,
      authorName: session.displayName.isNotEmpty
          ? session.displayName
          : session.uid,
      isExternal: session.isExternal,
      text: text.trim(),
      mentions: mentions,
      createdAt: now,
    );
    comments.add(comment);

    _appendTenantAudit(
      session: session,
      entityId: document.id,
      entityType: 'comment',
      action: 'CommentAdded',
      metadata: {
        'commentId': comment.id,
        'versionNumber': versionNumber,
        'parentCommentId': ?parentCommentId,
      },
    );

    await _persistTenant(session.tenantId);
    return GovernanceActionResult(success: true, data: comment);
  }

  Future<GovernanceActionResult<DocumentComment>> resolveCommentThread({
    required AuthSessionContext session,
    required String commentId,
  }) async {
    if (session.isExternal) {
      return const GovernanceActionResult(
        success: false,
        error: 'External reviewers cannot resolve comment threads.',
      );
    }
    final comments = _commentsByTenant[session.tenantId] ?? <DocumentComment>[];
    final idx = comments.indexWhere((c) => c.id == commentId && !c.deleted);
    if (idx == -1) {
      return const GovernanceActionResult(
        success: false,
        error: 'Comment not found in current tenant.',
      );
    }
    final resolved = comments[idx].copyWith(
      resolved: true,
      resolvedBy: session.uid,
      updatedAt: DateTime.now(),
    );
    comments[idx] = resolved;

    _appendTenantAudit(
      session: session,
      entityId: resolved.documentId,
      entityType: 'comment',
      action: 'CommentResolved',
      metadata: {'commentId': commentId, 'resolvedBy': session.uid},
    );

    await _persistTenant(session.tenantId);
    return GovernanceActionResult(success: true, data: resolved);
  }

  Future<GovernanceActionResult<CollaborationSpace>> createSpace({
    required AuthSessionContext session,
    required String name,
    required String department,
    List<String> defaultFolders = const ['General', 'Policies', 'Records'],
  }) async {
    final nameErr = GovernanceInputValidator.validateName(
      name,
      fieldName: 'Space name',
    );
    if (nameErr != null) {
      return GovernanceActionResult(success: false, error: nameErr);
    }
    final spaces = _spacesByTenant.putIfAbsent(session.tenantId, () => []);
    final space = CollaborationSpace(
      id: 'spc${DateTime.now().microsecondsSinceEpoch}_${spaces.length}',
      tenantId: session.tenantId,
      name: name.trim(),
      department: department.trim(),
      defaultFolders: defaultFolders,
      memberRoles: {session.uid: SpaceMemberRole.spaceAdmin},
    );
    spaces.add(space);
    _appendTenantAudit(
      session: session,
      entityId: space.id,
      entityType: 'collaboration_space',
      action: 'CollaborationSpaceCreated',
      metadata: {'name': name, 'department': department},
    );
    await _persistTenant(session.tenantId);
    return GovernanceActionResult<CollaborationSpace>(
      success: true,
      data: space,
    );
  }

  // ---- P5.2 Space Permission Inheritance, Magic-Link Telemetry & Denied-Action Auditing ----
  ExternalSessionTelemetry? telemetryForGrant(
    AuthSessionContext session,
    String grantId,
  ) => _telemetryByTenant[session.tenantId]?[grantId];

  /// Resolves document access combining owner, administrator, explicit ShareGrant, and CollaborationSpace membership inheritance.
  PermissionCheckResult checkDocumentAccess({
    required AuthSessionContext session,
    required TmgVaultDocument document,
  }) {
    // 1. Cross-tenant boundary enforcement
    if (document.tenantId != null &&
        document.tenantId!.isNotEmpty &&
        document.tenantId != session.tenantId) {
      return PermissionCheckResult(
        documentId: document.id,
        actorId: session.uid,
        canView: false,
        canComment: false,
        canEdit: false,
        canShare: false,
        canDelete: false,
        source: 'tenant_boundary',
        reason: 'Cross-tenant access denied.',
      );
    }
    // 2. Owner or Tenant Administrator
    if (document.ownerId == session.uid) {
      return PermissionCheckResult(
        documentId: document.id,
        actorId: session.uid,
        canView: true,
        canComment: true,
        canEdit: true,
        canShare: true,
        canDelete: true,
        source: 'owner',
        reason: 'Document owner.',
      );
    }
    if (session.hasRole('administrator')) {
      return PermissionCheckResult(
        documentId: document.id,
        actorId: session.uid,
        canView: true,
        canComment: true,
        canEdit: true,
        canShare: true,
        canDelete: true,
        source: 'administrator_role',
        reason: 'Tenant administrator.',
      );
    }
    // 3. CollaborationSpace membership inheritance (when document.spaceId is set)
    if (document.spaceId != null && document.spaceId!.isNotEmpty) {
      final spaces = _spacesByTenant[session.tenantId] ?? const [];
      final spaceIdx = spaces.indexWhere((s) => s.id == document.spaceId);
      if (spaceIdx != -1) {
        final memberRole = spaces[spaceIdx].memberRoles[session.uid];
        if (memberRole != null) {
          switch (memberRole) {
            case SpaceMemberRole.spaceAdmin:
              return PermissionCheckResult(
                documentId: document.id,
                actorId: session.uid,
                canView: true,
                canComment: true,
                canEdit: true,
                canShare: true,
                canDelete: true,
                source: 'space_inheritance',
                reason:
                    'Inherited from Space Admin membership in ${spaces[spaceIdx].name}.',
              );
            case SpaceMemberRole.contributor:
              return PermissionCheckResult(
                documentId: document.id,
                actorId: session.uid,
                canView: true,
                canComment: true,
                canEdit: true,
                canShare: false,
                canDelete: false,
                source: 'space_inheritance',
                reason:
                    'Inherited from Space Contributor membership in ${spaces[spaceIdx].name}.',
              );
            case SpaceMemberRole.reader:
              return PermissionCheckResult(
                documentId: document.id,
                actorId: session.uid,
                canView: true,
                canComment: false,
                canEdit: false,
                canShare: false,
                canDelete: false,
                source: 'space_inheritance',
                reason:
                    'Inherited from Space Reader membership in ${spaces[spaceIdx].name}.',
              );
          }
        }
      }
    }
    // 4. Direct ShareGrant lookup in current tenant
    final now = DateTime.now();
    final grants = (_grantsByTenant[session.tenantId] ?? const [])
        .where(
          (g) =>
              g.documentId == document.id &&
              g.recipientId == session.uid &&
              g.isActiveAt(now),
        )
        .toList();
    if (grants.isEmpty) {
      return PermissionCheckResult(
        documentId: document.id,
        actorId: session.uid,
        canView: false,
        canComment: false,
        canEdit: false,
        canShare: false,
        canDelete: false,
        source: 'none',
        reason: 'No active space membership or share grant.',
      );
    }
    grants.sort((a, b) => b.accessLevel.index.compareTo(a.accessLevel.index));
    final top = grants.first;
    final isEditor = top.accessLevel == ShareAccessLevel.editor;
    final isCommenter =
        isEditor ||
        top.accessLevel == ShareAccessLevel.commenter ||
        top.isExternalReviewer;
    return PermissionCheckResult(
      documentId: document.id,
      actorId: session.uid,
      canView: true,
      canComment: isCommenter,
      canEdit: isEditor,
      canShare: false,
      canDelete: false,
      isExternalReviewer: top.isExternalReviewer,
      source: 'share_grant',
      reason: 'Granted via ${top.accessLevel.name} share.',
    );
  }

  /// Issues an external reviewer magic link, dispatches email via MagicLinkMailProvider, and initializes telemetry.
  Future<GovernanceActionResult<ExternalReviewerInviteResult>>
  issueExternalMagicLink({
    required AuthSessionContext session,
    required TmgVaultDocument document,
    required String reviewerEmail,
    required String reviewerName,
    required MagicLinkMailProvider mailProvider,
    String appBaseUrl = 'tmg.example',
    Duration validFor = const Duration(days: 7),
  }) async {
    final emailErr = GovernanceInputValidator.validateEmail(reviewerEmail);
    if (emailErr != null) {
      return GovernanceActionResult(success: false, error: emailErr);
    }
    final access = checkDocumentAccess(session: session, document: document);
    if (!access.canShare) {
      _appendTenantAudit(
        session: session,
        entityId: document.id,
        entityType: 'document',
        action: 'AccessDenied',
        metadata: {
          'operation': 'issueExternalMagicLink',
          'reason': access.reason,
        },
      );
      await _persistTenant(session.tenantId);
      return GovernanceActionResult<ExternalReviewerInviteResult>(
        success: false,
        error: 'Share denied: ${access.reason}',
      );
    }
    final rng = Random.secure();
    final rawBytes = List.generate(24, (int i) => rng.nextInt(256));
    final rawToken =
        'tmg_ext${rawBytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
    final tokenHash = GovernanceSha256.hexDigest(rawToken);
    final now = DateTime.now();
    final expiresAt = now.add(validFor);
    final grants = _grantsByTenant.putIfAbsent(session.tenantId, () => []);
    final grant = DocumentShareGrant(
      id: 'shr${now.microsecondsSinceEpoch}_${grants.length}',
      documentId: document.id,
      recipientId: reviewerEmail.trim(),
      recipientName: reviewerName.trim(),
      isExternalReviewer: true,
      accessLevel: ShareAccessLevel.externalReviewer,
      grantedBy: session.uid,
      grantedAt: now,
      expiresAt: expiresAt,
      magicTokenHash: tokenHash,
    );
    grants.add(grant);
    final reviewUrl =
        '$appBaseUrl?tenantId=${session.tenantId}&docId=${document.id}&token=$rawToken';
    await mailProvider.sendExternalReviewerInvite(
      tenantId: session.tenantId,
      documentId: document.id,
      documentTitle: document.title,
      recipientEmail: grant.recipientId,
      recipientName: grant.recipientName,
      reviewUrl: reviewUrl,
      expiresAt: expiresAt,
    );
    _appendTenantAudit(
      session: session,
      entityId: document.id,
      entityType: 'document',
      action: 'ExternalReviewerInvited',
      metadata: {
        'grantId': grant.id,
        'recipientEmail': grant.recipientId,
        'mailProvider': mailProvider.providerName,
      },
    );
    await _persistTenant(session.tenantId);
    return GovernanceActionResult<ExternalReviewerInviteResult>(
      success: true,
      data: ExternalReviewerInviteResult(
        grant: grant,
        oneTimeMagicToken: rawToken,
      ),
    );
  }

  /// Validates an external magic link token, updates session telemetry (IP, fingerprint, viewCount), or logs MagicLinkFailed.
  Future<GovernanceActionResult<AuthSessionContext>>
  authenticateExternalMagicLink({
    required String tenantId,
    required String documentId,
    required String rawToken,
    String ipAddress = '0.0.0.0',
    String deviceFingerprint = 'unknown_device',
    DateTime? atTime,
  }) async {
    final now = atTime ?? DateTime.now();
    final incomingHash = GovernanceSha256.hexDigest(rawToken.trim());
    final grants = _grantsByTenant[tenantId] ?? const [];
    final idx = grants.indexWhere(
      (g) =>
          g.documentId == documentId &&
          g.isExternalReviewer &&
          g.magicTokenHash == incomingHash,
    );
    final systemAuditSession = AuthSessionContext(
      uid: 'external_probe',
      tenantId: tenantId,
      isExternal: true,
    );
    if (idx == -1 || !grants[idx].isActiveAt(now)) {
      _appendTenantAudit(
        session: systemAuditSession,
        entityId: documentId,
        entityType: 'external_session',
        action: 'MagicLinkFailed',
        metadata: {
          'reason': idx == -1 ? 'invalid_token' : 'expired_or_revoked',
          'ipAddress': ipAddress,
          'deviceFingerprint': deviceFingerprint,
        },
      );
      await _persistTenant(tenantId);
      return const GovernanceActionResult<AuthSessionContext>(
        success: false,
        error: 'External magic link is invalid, expired, or revoked.',
      );
    }
    final grant = grants[idx];
    final tMap = _telemetryByTenant.putIfAbsent(
      tenantId,
      () => <String, ExternalSessionTelemetry>{},
    );
    final prev = tMap[grant.id];
    final updatedTelemetry = prev == null
        ? ExternalSessionTelemetry(
            grantId: grant.id,
            tenantId: tenantId,
            documentId: documentId,
            reviewerEmail: grant.recipientId,
            viewCount: 1,
            lastActivityAt: now,
            lastIpAddress: ipAddress,
            lastDeviceFingerprint: deviceFingerprint,
          )
        : prev.recordAccess(
            ipAddress: ipAddress,
            deviceFingerprint: deviceFingerprint,
            atTime: now,
          );
    tMap[grant.id] = updatedTelemetry;
    final extSession = AuthSessionContext(
      uid: grant.recipientId,
      tenantId: tenantId,
      email: grant.recipientId,
      displayName: grant.recipientName,
      roles: const {'reviewer'},
      isExternal: true,
    );
    _appendTenantAudit(
      session: extSession,
      entityId: documentId,
      entityType: 'external_session',
      action: 'ExternalMagicLinkAccessed',
      metadata: {
        'grantId': grant.id,
        'viewCount': updatedTelemetry.viewCount,
        'ipAddress': ipAddress,
        'deviceFingerprint': deviceFingerprint,
      },
    );
    await _persistTenant(tenantId);
    return GovernanceActionResult<AuthSessionContext>(
      success: true,
      data: extSession,
    );
  }

  /// Session-enforced document deletion check with RetentionDeleteBlocked & AccessDenied security audit logging.
  Future<GovernanceActionResult<bool>> attemptDeleteDocument({
    required AuthSessionContext session,
    required TmgVaultDocument document,
    DateTime? atTime,
  }) async {
    final access = checkDocumentAccess(session: session, document: document);
    if (!access.canDelete || session.isExternal) {
      _appendTenantAudit(
        session: session,
        entityId: document.id,
        entityType: 'document',
        action: 'AccessDenied',
        metadata: {'operation': 'deleteDocument', 'reason': access.reason},
      );
      await _persistTenant(session.tenantId);
      return GovernanceActionResult<bool>(
        success: false,
        data: false,
        error: 'Delete denied: ${access.reason}',
      );
    }
    final policy = retentionForDocument(session, document.id);
    if (policy != null && policy.isLockedAt(document.createdAt, now: atTime)) {
      _appendTenantAudit(
        session: session,
        entityId: document.id,
        entityType: 'retention_policy',
        action: 'RetentionDeleteBlocked',
        metadata: {
          'policyName': policy.name,
          'retentionYears': policy.retentionYears,
          'legalHoldEnabled': policy.legalHoldEnabled,
        },
      );
      await _persistTenant(session.tenantId);
      return GovernanceActionResult<bool>(
        success: false,
        data: false,
        error: 'Deletion blocked by retention policy "${policy.name}".',
      );
    }
    return const GovernanceActionResult<bool>(success: true, data: true);
  }

  // ---- Serialization helpers for Hive/Firestore persistence ----
  static Map<String, dynamic> _shareGrantToStorageMap(DocumentShareGrant g) => {
    ...g.toMap(),
    'magicTokenHash': g.magicTokenHash,
  };
  static DocumentShareGrant _shareGrantFromMap(Map<String, dynamic> m) =>
      DocumentShareGrant(
        id: (m['id'] as String?) ?? '',
        documentId: (m['documentId'] as String?) ?? '',
        recipientId: (m['recipientId'] as String?) ?? '',
        recipientName: (m['recipientName'] as String?) ?? '',
        isExternalReviewer: (m['isExternalReviewer'] as bool?) ?? false,
        accessLevel: ShareAccessLevel.values.firstWhere(
          (e) => e.name == m['accessLevel'],
          orElse: () => ShareAccessLevel.viewer,
        ),
        grantedBy: (m['grantedBy'] as String?) ?? '',
        grantedAt:
            DateTime.tryParse((m['grantedAt'] as String?) ?? '') ??
            DateTime.now(),
        expiresAt: m['expiresAt'] != null
            ? DateTime.tryParse(m['expiresAt'] as String)
            : null,
        revoked: (m['revoked'] as bool?) ?? false,
        magicTokenHash: m['magicTokenHash'] as String?,
      );
  static DocumentComment _commentFromMap(Map<String, dynamic> m) =>
      DocumentComment(
        id: (m['id'] as String?) ?? '',
        documentId: (m['documentId'] as String?) ?? '',
        versionNumber: (m['versionNumber'] as num?)?.toInt() ?? 1,
        parentCommentId: m['parentCommentId'] as String?,
        authorId: (m['authorId'] as String?) ?? '',
        authorName: (m['authorName'] as String?) ?? '',
        isExternal: (m['isExternal'] as bool?) ?? false,
        text: (m['text'] as String?) ?? '',
        mentions:
            (m['mentions'] as List?)?.map((e) => e.toString()).toList() ??
            const <String>[],
        resolved: (m['resolved'] as bool?) ?? false,
        resolvedBy: m['resolvedBy'] as String?,
        createdAt:
            DateTime.tryParse((m['createdAt'] as String?) ?? '') ??
            DateTime.now(),
        updatedAt: m['updatedAt'] != null
            ? DateTime.tryParse(m['updatedAt'] as String)
            : null,
        deleted: (m['deleted'] as bool?) ?? false,
      );
  static CollaborationSpace _spaceFromMap(Map<String, dynamic> m) {
    final rawMembers = m['memberRoles'] as Map? ?? const {};
    final members = <String, SpaceMemberRole>{};
    rawMembers.forEach((uid, rName) {
      members[uid.toString()] = SpaceMemberRole.values.firstWhere(
        (e) => e.name == rName.toString(),
        orElse: () => SpaceMemberRole.reader,
      );
    });
    return CollaborationSpace(
      id: (m['id'] as String?) ?? '',
      tenantId: (m['tenantId'] as String?) ?? '',
      name: (m['name'] as String?) ?? '',
      department: (m['department'] as String?) ?? '',
      defaultFolders: (m['defaultFolders'] as List?)
          ?.map((e) => e.toString())
          .toList(),
      memberRoles: members,
      createdAt: DateTime.tryParse((m['createdAt'] as String?) ?? ''),
    );
  }

  static Map<String, dynamic> _matrixToMap(MultiStageApprovalState s) => {
    'workflowId': s.workflowId,
    'amountUsd': s.amountUsd,
    'ruleId': s.matchedRule.id,
    'approvedByActors': s.approvedByActors,
    'approvedByTitles': s.approvedByTitles,
  };
  static MultiStageApprovalState _matrixFromMap(Map<String, dynamic> m) {
    final amount = (m['amountUsd'] as num?)?.toDouble() ?? 0.0;
    final rule = EnterpriseWorkspaceMatrixService.resolveMatrixRule(amount);
    return MultiStageApprovalState(
      workflowId: (m['workflowId'] as String?) ?? '',
      amountUsd: amount,
      matchedRule: rule,
      approvedByActors:
          (m['approvedByActors'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      approvedByTitles:
          (m['approvedByTitles'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
    );
  }
}
