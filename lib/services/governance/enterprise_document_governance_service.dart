import '../../models/document_governance_models.dart';
import '../../models/personal_finance_models.dart';
import 'tmg_dynamic_quota_service.dart';

class GovernanceActionResult<T> {
  final bool success;
  final T? data;
  final String? error;
  final String? requiredUpgradeTier;
  const GovernanceActionResult({
    required this.success,
    this.data,
    this.error,
    this.requiredUpgradeTier,
  });
}

class EnterpriseDocumentGovernanceService {
  final List<DocumentWorkflow> _workflows = [];
  final List<DocumentSignature> _signatures = [];
  final Map<String, RetentionPolicy> _documentRetention = {};
  final Map<String, List<DocumentVersion>> _documentVersions = {};
  final List<AuditEntry> _auditLog = [];

  List<DocumentWorkflow> get workflows => List.unmodifiable(_workflows);
  List<DocumentSignature> get signatures => List.unmodifiable(_signatures);
  List<AuditEntry> get auditLog => List.unmodifiable(_auditLog);

  List<AuditEntry> auditTrailForEntity(String entityId) =>
      List.unmodifiable(_auditLog.where((e) => e.entityId == entityId));

  List<DocumentVersion> versionsForDocument(String documentId) =>
      List.unmodifiable(_documentVersions[documentId] ?? const []);

  /// Appends a tamper-evident hash-chained AuditEntry.
  AuditEntry? recordAudit({
    required String tierKey,
    required String entityId,
    required String entityType,
    required String action,
    required String performedBy,
    Map<String, dynamic> metadata = const {},
  }) {
    final spec = TmgDynamicQuotaService.resolveTier(tierKey);
    if (!spec.hasAuditTrail) return null;
    final prevHash = _auditLog.isEmpty
        ? AuditEntry.genesisHash
        : _auditLog.last.entryHash;
    final now = DateTime.now();
    final entry = AuditEntry(
      id: 'aud${now.microsecondsSinceEpoch}${_auditLog.length}',
      entityId: entityId,
      entityType: entityType,
      action: action,
      performedBy: performedBy,
      timestamp: now,
      metadata: metadata,
      previousHash: prevHash,
    );
    _auditLog.add(entry);
    return entry;
  }

  /// Verifies the entire append-only audit chain for tampering or broken links.
  bool verifyAuditChain() {
    String expectedPrev = AuditEntry.genesisHash;
    for (final entry in _auditLog) {
      if (entry.previousHash != expectedPrev) return false;
      if (!entry.hasValidHash()) return false;
      expectedPrev = entry.entryHash;
    }
    return true;
  }

  /// Records a new immutable DocumentVersion snapshot.
  GovernanceActionResult<DocumentVersion> createDocumentVersion({
    required String tierKey,
    required TmgVaultDocument document,
    required String createdBy,
    String changeSummary = 'Initial version',
  }) {
    final list = _documentVersions.putIfAbsent(document.id, () => []);
    final nextVersionNum = list.length + 1;
    final version = DocumentVersion(
      id: 'ver${document.id}_v$nextVersionNum',
      documentId: document.id,
      versionNumber: nextVersionNum,
      title: document.title,
      extractedText: document.extractedText,
      createdBy: createdBy,
      changeSummary: changeSummary,
    );
    list.add(version);
    recordAudit(
      tierKey: tierKey,
      entityId: document.id,
      entityType: 'version',
      action: 'DocumentVersionCreated',
      performedBy: createdBy,
      metadata: {
        'versionId': version.id,
        'versionNumber': nextVersionNum,
        'contentHash': version.contentHash,
      },
    );
    return GovernanceActionResult<DocumentVersion>(
      success: true,
      data: version,
    );
  }

  /// Submits a document for approval (requires Initiator, Reviewer, Approver, or Administrator).
  GovernanceActionResult<DocumentWorkflow> submitForApproval({
    required String tierKey,
    required TmgVaultDocument document,
    required String submittedBy,
    WorkflowRole actorRole = WorkflowRole.initiator,
    String workflowType = 'approval',
    String comments = '',
  }) {
    final spec = TmgDynamicQuotaService.resolveTier(tierKey);
    if (!spec.workflowsEnabled) {
      return GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error: 'Approval workflows are not enabled on ${spec.displayName}.',
        requiredUpgradeTier: 'business',
      );
    }
    final now = DateTime.now();
    final existingIdx = _workflows.indexWhere(
      (w) => w.documentId == document.id,
    );
    final DocumentWorkflow wf;
    if (existingIdx != -1) {
      wf = _workflows[existingIdx].copyWith(
        workflowType: workflowType,
        status: 'submitted',
        submittedBy: submittedBy,
        submittedAt: now,
        comments: comments,
      );
      _workflows[existingIdx] = wf;
    } else {
      wf = DocumentWorkflow(
        id: 'wf${now.microsecondsSinceEpoch}${_workflows.length}',
        documentId: document.id,
        workflowType: workflowType,
        status: 'submitted',
        submittedBy: submittedBy,
        submittedAt: now,
        comments: comments,
      );
      _workflows.add(wf);
    }
    recordAudit(
      tierKey: tierKey,
      entityId: document.id,
      entityType: 'document',
      action: 'DocumentSubmitted',
      performedBy: submittedBy,
      metadata: {
        'workflowId': wf.id,
        'workflowType': workflowType,
        'actorRole': actorRole.name,
      },
    );
    return GovernanceActionResult<DocumentWorkflow>(success: true, data: wf);
  }

  /// Transitions workflow state with role-based permissions and segregation-of-duties checks.
  GovernanceActionResult<DocumentWorkflow> transitionWorkflow({
    required String tierKey,
    required String workflowId,
    required String nextStatus, // in_review, approved, rejected, archived
    required String actorId,
    WorkflowRole actorRole = WorkflowRole.approver,
    String comments = '',
  }) {
    final spec = TmgDynamicQuotaService.resolveTier(tierKey);
    if (!spec.workflowsEnabled) {
      return GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error: 'Approval workflows are not enabled on ${spec.displayName}.',
        requiredUpgradeTier: 'business',
      );
    }
    final idx = _workflows.indexWhere((w) => w.id == workflowId);
    if (idx == -1) {
      return const GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error: 'Workflow not found.',
      );
    }
    final current = _workflows[idx];
    const allowedTransitions = <String, List<String>>{
      'draft': ['submitted', 'archived'],
      'submitted': ['in_review', 'approved', 'rejected', 'archived'],
      'in_review': ['approved', 'rejected', 'archived'],
      'approved': ['archived'],
      'rejected': ['submitted', 'archived'],
      'archived': [],
    };
    final validNext = allowedTransitions[current.status] ?? const [];
    if (!validNext.contains(nextStatus)) {
      return GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error: 'Invalid workflow transition: ${current.status} -> $nextStatus.',
      );
    }
    // Role permission enforcement
    if (nextStatus == 'in_review' &&
        actorRole != WorkflowRole.reviewer &&
        actorRole != WorkflowRole.approver &&
        actorRole != WorkflowRole.administrator) {
      return const GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error: 'Role violation: Initiator cannot move document to in_review.',
      );
    }
    if ((nextStatus == 'approved' || nextStatus == 'rejected') &&
        actorRole != WorkflowRole.approver &&
        actorRole != WorkflowRole.administrator) {
      return GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error:
            'Role violation: ${actorRole.name} is not permitted to $nextStatus documents.',
      );
    }
    if (nextStatus == 'archived' &&
        actorRole != WorkflowRole.approver &&
        actorRole != WorkflowRole.administrator) {
      return GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error:
            'Role violation: ${actorRole.name} is not permitted to archive documents.',
      );
    }
    // Segregation of duties: submitter cannot approve their own document (unless administrator override)
    if (nextStatus == 'approved' &&
        current.submittedBy != null &&
        current.submittedBy == actorId &&
        actorRole != WorkflowRole.administrator) {
      return const GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error: 'Segregation of duties: submitter cannot self-approve their own document.',
      );
    }
    final now = DateTime.now();
    DocumentWorkflow updated = current.copyWith(
      status: nextStatus,
      comments: comments.isNotEmpty ? comments : current.comments,
    );
    if (nextStatus == 'in_review') {
      updated = updated.copyWith(reviewedBy: actorId, reviewedAt: now);
    } else if (nextStatus == 'approved') {
      updated = updated.copyWith(approvedBy: actorId, approvedAt: now);
    } else if (nextStatus == 'rejected') {
      updated = updated.copyWith(rejectedBy: actorId, rejectedAt: now);
    }
    _workflows[idx] = updated;
    final actionLabel = nextStatus == 'approved'
        ? 'DocumentApproved'
        : nextStatus == 'rejected'
        ? 'DocumentRejected'
        : 'WorkflowUpdated';
    recordAudit(
      tierKey: tierKey,
      entityId: current.documentId,
      entityType: 'document',
      action: actionLabel,
      performedBy: actorId,
      metadata: {
        'workflowId': workflowId,
        'status': nextStatus,
        'actorRole': actorRole.name,
      },
    );
    return GovernanceActionResult<DocumentWorkflow>(
      success: true,
      data: updated,
    );
  }

  /// Applies an MVP electronic Signature Stamp with deterministic SHA-256 hash & audit log.
  GovernanceActionResult<DocumentSignature> applySignatureStamp({
    required String tierKey,
    required TmgVaultDocument document,
    required String signerId,
    required String signerName,
    String ipAddress = '0.0.0.0',
  }) {
    final spec = TmgDynamicQuotaService.resolveTier(tierKey);
    if (!spec.eSignatureEnabled) {
      return GovernanceActionResult<DocumentSignature>(
        success: false,
        error: 'Electronic signatures are not enabled on ${spec.displayName}.',
        requiredUpgradeTier: 'business',
      );
    }
    final now = DateTime.now();
    final hash = DocumentSignature.computeStampHash(
      documentId: document.id,
      signerId: signerId,
      signerName: signerName,
      signedAt: now,
      contentSnapshot: '${document.title}:${document.extractedText}',
    );
    final sig = DocumentSignature(
      id: 'sig_${now.microsecondsSinceEpoch}_${_signatures.length}',
      documentId: document.id,
      signerId: signerId,
      signerName: signerName,
      signedAt: now,
      signatureHash: hash,
      ipAddress: ipAddress,
    );
    _signatures.add(sig);
    recordAudit(
      tierKey: tierKey,
      entityId: document.id,
      entityType: 'document',
      action: 'DocumentSigned',
      performedBy: signerId,
      metadata: {
        'signatureId': sig.id,
        'signerName': signerName,
        'signatureHash': hash,
        'classification': sig.signatureClassification,
      },
    );
    return GovernanceActionResult<DocumentSignature>(success: true, data: sig);
  }

  /// Applies a RetentionPolicy (and optional Legal Hold on Enterprise) to a document.
  GovernanceActionResult<RetentionPolicy> applyRetentionPolicy({
    required String tierKey,
    required TmgVaultDocument document,
    required RetentionPolicy policy,
    required String appliedBy,
  }) {
    final spec = TmgDynamicQuotaService.resolveTier(tierKey);
    if (!spec.retentionPoliciesEnabled) {
      return GovernanceActionResult<RetentionPolicy>(
        success: false,
        error: 'Retention policies are not enabled on ${spec.displayName}.',
        requiredUpgradeTier: 'business',
      );
    }
    if (policy.legalHoldEnabled && !spec.legalHoldEnabled) {
      return const GovernanceActionResult<RetentionPolicy>(
        success: false,
        error: 'Legal hold requires Enterprise tier.',
        requiredUpgradeTier: 'enterprise',
      );
    }
    _documentRetention[document.id] = policy;
    recordAudit(
      tierKey: tierKey,
      entityId: document.id,
      entityType: 'document',
      action: 'RetentionLockApplied',
      performedBy: appliedBy,
      metadata: {
        'policyId': policy.id,
        'policyName': policy.name,
        'jurisdiction': policy.jurisdiction,
        'retentionYears': policy.retentionYears,
        'legalHoldEnabled': policy.legalHoldEnabled,
      },
    );
    return GovernanceActionResult<RetentionPolicy>(success: true, data: policy);
  }

  RetentionPolicy? retentionPolicyForDocument(String documentId) =>
      _documentRetention[documentId];

  GovernanceActionResult<bool> canDeleteDocument({
    required TmgVaultDocument document,
    DateTime? atTime,
  }) {
    final policy = _documentRetention[document.id];
    if (policy == null) {
      return const GovernanceActionResult<bool>(success: true, data: true);
    }
    if (policy.isLockedAt(document.createdAt, now: atTime)) {
      final expiry = policy.retentionExpiryFrom(document.createdAt);
      final reason = policy.legalHoldEnabled
          ? 'Deletion blocked: active Legal Hold on "${document.title}".'
          : 'Deletion blocked by "${policy.name}" (${policy.retentionYears}-year retention until ${expiry.toIso8601String().split('T').first}).';
      return GovernanceActionResult<bool>(
        success: false,
        data: false,
        error: reason,
      );
    }
    return const GovernanceActionResult<bool>(success: true, data: true);
  }
}
