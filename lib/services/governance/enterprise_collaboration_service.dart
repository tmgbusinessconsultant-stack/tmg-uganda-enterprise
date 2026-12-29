import 'dart:convert';
import 'dart:math';

import '../../models/document_governance_models.dart';
import '../../models/enterprise_collaboration_models.dart';
import '../../models/personal_finance_models.dart';
import 'enterprise_document_governance_service.dart';
import 'tmg_dynamic_quota_service.dart';

class EnterpriseCollaborationService {
  final List<DocumentShareGrant> _grants = [];
  final List<DocumentComment> _comments = [];

  List<DocumentShareGrant> get allGrants => List.unmodifiable(_grants);
  List<DocumentComment> get allComments => List.unmodifiable(_comments);

  List<DocumentShareGrant> activeGrantsForDocument(
    String documentId, {
    DateTime? atTime,
  }) {
    final ref = atTime ?? DateTime.now();
    return List.unmodifiable(
      _grants.where((g) => g.documentId == documentId && g.isActiveAt(ref)),
    );
  }

  List<DocumentComment> activeCommentsForDocument(String documentId) {
    return List.unmodifiable(
      _comments.where((c) => c.documentId == documentId && !c.deleted),
    );
  }

  /// Centralized service-layer authorization resolver.
  PermissionCheckResult checkAccess({
    required TmgVaultDocument document,
    required String actorId,
    WorkflowRole? actorRole,
    String? magicLinkToken,
    DateTime? atTime,
  }) {
    final ref = atTime ?? DateTime.now();

    // 1. Magic-link external reviewer session check (hashed token only)
    if (magicLinkToken != null && magicLinkToken.trim().isNotEmpty) {
      final incomingHash = GovernanceSha256.hexDigest(magicLinkToken.trim());
      final grantIdx = _grants.indexWhere(
        (g) =>
            g.documentId == document.id &&
            g.isExternalReviewer &&
            g.magicTokenHash == incomingHash,
      );
      if (grantIdx == -1) {
        return PermissionCheckResult(
          documentId: document.id,
          actorId: actorId,
          canView: false,
          canComment: false,
          canEdit: false,
          canShare: false,
          canDelete: false,
          isExternalReviewer: true,
          source: 'none',
          reason: 'Invalid external reviewer magic link token.',
        );
      }
      final grant = _grants[grantIdx];
      if (!grant.isActiveAt(ref)) {
        return PermissionCheckResult(
          documentId: document.id,
          actorId: grant.recipientId,
          canView: false,
          canComment: false,
          canEdit: false,
          canShare: false,
          canDelete: false,
          isExternalReviewer: true,
          source: 'none',
          reason: 'External reviewer session has expired or been revoked.',
        );
      }
      return PermissionCheckResult(
        documentId: document.id,
        actorId: grant.recipientId,
        canView: true,
        canComment: true,
        canEdit: false,
        canShare: false,
        canDelete: false,
        isExternalReviewer: true,
        source: 'external_magic_link',
        reason: 'Active external reviewer session (view + comment only).',
      );
    }

    // 2. Document owner check
    if (actorId == document.ownerId) {
      return PermissionCheckResult(
        documentId: document.id,
        actorId: actorId,
        canView: true,
        canComment: true,
        canEdit: true,
        canShare: true,
        canDelete: true,
        isExternalReviewer: false,
        source: 'owner',
        reason: 'Document owner has full permissions.',
      );
    }

    // 3. Tenant Administrator role override
    if (actorRole == WorkflowRole.administrator) {
      return PermissionCheckResult(
        documentId: document.id,
        actorId: actorId,
        canView: true,
        canComment: true,
        canEdit: true,
        canShare: true,
        canDelete: true,
        isExternalReviewer: false,
        source: 'administrator_role',
        reason: 'Administrator role grants full governance permissions.',
      );
    }

    // 4. Active ShareGrant check
    final matchingGrants = _grants
        .where(
          (g) =>
              g.documentId == document.id &&
              g.recipientId == actorId &&
              g.isActiveAt(ref),
        )
        .toList();
    if (matchingGrants.isEmpty) {
      return PermissionCheckResult(
        documentId: document.id,
        actorId: actorId,
        canView: false,
        canComment: false,
        canEdit: false,
        canShare: false,
        canDelete: false,
        source: 'none',
        reason: 'No active permission grant for this document.',
      );
    }

    // Resolve highest privilege among active grants for actorId
    matchingGrants.sort(
      (a, b) => b.accessLevel.index.compareTo(a.accessLevel.index),
    );
    final top = matchingGrants.first;
    if (top.isExternalReviewer ||
        top.accessLevel == ShareAccessLevel.externalReviewer) {
      return PermissionCheckResult(
        documentId: document.id,
        actorId: actorId,
        canView: true,
        canComment: true,
        canEdit: false,
        canShare: false,
        canDelete: false,
        isExternalReviewer: true,
        source: 'share_grant',
        reason: 'External reviewer access (view & comment only; edit/share/delete blocked).',
      );
    }
    switch (top.accessLevel) {
      case ShareAccessLevel.editor:
        return PermissionCheckResult(
          documentId: document.id,
          actorId: actorId,
          canView: true,
          canComment: true,
          canEdit: true,
          canShare: false,
          canDelete: false,
          source: 'share_grant',
          reason: 'Editor share grant (view, comment, edit).',
        );
      case ShareAccessLevel.commenter:
        return PermissionCheckResult(
          documentId: document.id,
          actorId: actorId,
          canView: true,
          canComment: true,
          canEdit: false,
          canShare: false,
          canDelete: false,
          source: 'share_grant',
          reason: 'Commenter share grant (view & comment only).',
        );
      case ShareAccessLevel.viewer:
      case ShareAccessLevel.externalReviewer:
        return PermissionCheckResult(
          documentId: document.id,
          actorId: actorId,
          canView: true,
          canComment: false,
          canEdit: false,
          canShare: false,
          canDelete: false,
          isExternalReviewer: top.isExternalReviewer,
          source: 'share_grant',
          reason: 'Viewer share grant (read-only).',
        );
    }
  }

  Map<String, dynamic> effectivePermissions({
    required TmgVaultDocument document,
    required String actorId,
    WorkflowRole? actorRole,
    String? magicLinkToken,
    DateTime? atTime,
  }) {
    return checkAccess(
      document: document,
      actorId: actorId,
      actorRole: actorRole,
      magicLinkToken: magicLinkToken,
      atTime: atTime,
    ).effectivePermissionsMap();
  }

  /// Grants internal or external reviewer access with service-layer authorization enforcement.
  GovernanceActionResult<DocumentShareGrant> shareDocument({
    required String tierKey,
    required TmgVaultDocument document,
    required String recipientId,
    required String recipientName,
    required String grantedBy,
    WorkflowRole? granterRole,
    ShareAccessLevel accessLevel = ShareAccessLevel.viewer,
    bool isExternalReviewer = false,
    Duration? validFor,
    String? magicTokenHash,
    EnterpriseDocumentGovernanceService? governance,
  }) {
    final access = checkAccess(
      document: document,
      actorId: grantedBy,
      actorRole: granterRole,
    );
    if (!access.canShare) {
      return GovernanceActionResult<DocumentShareGrant>(
        success: false,
        error: 'Access denied: ${access.reason}',
      );
    }
    final spec = TmgDynamicQuotaService.resolveTier(tierKey);
    if (isExternalReviewer && !spec.workflowsEnabled) {
      return GovernanceActionResult<DocumentShareGrant>(
        success: false,
        error:
            'External reviewer sharing requires Business or Enterprise tier.',
        requiredUpgradeTier: 'business',
      );
    }
    final now = DateTime.now();
    final grant = DocumentShareGrant(
      id: 'shr_${now.microsecondsSinceEpoch}_${_grants.length}',
      documentId: document.id,
      recipientId: recipientId.trim(),
      recipientName: recipientName.trim(),
      isExternalReviewer: isExternalReviewer,
      accessLevel: isExternalReviewer
          ? ShareAccessLevel.externalReviewer
          : accessLevel,
      grantedBy: grantedBy,
      grantedAt: now,
      expiresAt: validFor != null ? now.add(validFor) : null,
      magicTokenHash: magicTokenHash,
    );
    _grants.add(grant);
    governance?.recordAudit(
      tierKey: tierKey,
      entityId: document.id,
      entityType: 'document',
      action: isExternalReviewer ? 'ExternalReviewerInvited' : 'DocumentShared',
      performedBy: grantedBy,
      metadata: {
        'grantId': grant.id,
        'recipientId': grant.recipientId,
        'accessLevel': grant.accessLevel.name,
        'isExternalReviewer': isExternalReviewer,
      },
    );
    return GovernanceActionResult<DocumentShareGrant>(
      success: true,
      data: grant,
    );
  }

  /// Issues a time-boxed external reviewer session returning the one-time token while storing ONLY its SHA-256 hash.
  GovernanceActionResult<ExternalReviewerInviteResult>
  createExternalReviewerSession({
    required String tierKey,
    required TmgVaultDocument document,
    required String reviewerEmail,
    required String reviewerName,
    required String grantedBy,
    WorkflowRole? granterRole,
    Duration validFor = const Duration(days: 7),
    EnterpriseDocumentGovernanceService? governance,
  }) {
    final rng = Random.secure();
    final rawBytes = List.generate(24, (int _) => rng.nextInt(256));
    final rawToken =
        'tmg_ext${rawBytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
    final tokenHash = GovernanceSha256.hexDigest(rawToken);
    final shareRes = shareDocument(
      tierKey: tierKey,
      document: document,
      recipientId: reviewerEmail,
      recipientName: reviewerName,
      grantedBy: grantedBy,
      granterRole: granterRole,
      accessLevel: ShareAccessLevel.externalReviewer,
      isExternalReviewer: true,
      validFor: validFor,
      magicTokenHash: tokenHash,
      governance: governance,
    );
    if (!shareRes.success || shareRes.data == null) {
      return GovernanceActionResult<ExternalReviewerInviteResult>(
        success: false,
        error: shareRes.error,
        requiredUpgradeTier: shareRes.requiredUpgradeTier,
      );
    }
    return GovernanceActionResult<ExternalReviewerInviteResult>(
      success: true,
      data: ExternalReviewerInviteResult(
        grant: shareRes.data!,
        oneTimeMagicToken: rawToken,
      ),
    );
  }

  GovernanceActionResult<DocumentShareGrant> revokeShareGrant({
    required String tierKey,
    required String grantId,
    required String revokedBy,
    EnterpriseDocumentGovernanceService? governance,
  }) {
    final idx = _grants.indexWhere((g) => g.id == grantId);
    if (idx == -1) {
      return const GovernanceActionResult<DocumentShareGrant>(
        success: false,
        error: 'Share grant not found.',
      );
    }
    final updated = _grants[idx].copyWith(revoked: true);
    _grants[idx] = updated;
    governance?.recordAudit(
      tierKey: tierKey,
      entityId: updated.documentId,
      entityType: 'document',
      action: 'DocumentShareRevoked',
      performedBy: revokedBy,
      metadata: {'grantId': grantId, 'recipientId': updated.recipientId},
    );
    return GovernanceActionResult<DocumentShareGrant>(
      success: true,
      data: updated,
    );
  }

  /// Service-enforced document update: blocks viewers, commenters, and external reviewers.
  GovernanceActionResult<TmgVaultDocument> updateDocumentAuthorized({
    required String tierKey,
    required TmgVaultDocument document,
    required String actorId,
    WorkflowRole? actorRole,
    String? magicLinkToken,
    String? newTitle,
    String? newExtractedText,
    EnterpriseDocumentGovernanceService? governance,
  }) {
    final access = checkAccess(
      document: document,
      actorId: actorId,
      actorRole: actorRole,
      magicLinkToken: magicLinkToken,
    );
    if (!access.canEdit) {
      return GovernanceActionResult<TmgVaultDocument>(
        success: false,
        error: 'Edit blocked: ${access.reason}',
      );
    }
    final updated = document.copyWith(
      title: newTitle ?? document.title,
      extractedText: newExtractedText ?? document.extractedText,
    );
    governance?.recordAudit(
      tierKey: tierKey,
      entityId: document.id,
      entityType: 'document',
      action: 'DocumentEdited',
      performedBy: actorId,
      metadata: {'source': access.source},
    );
    return GovernanceActionResult<TmgVaultDocument>(
      success: true,
      data: updated,
    );
  }

  /// Service-enforced document version creation: hard-blocks external reviewers and non-editors.
  GovernanceActionResult<DocumentVersion> createVersionAuthorized({
    required String tierKey,
    required TmgVaultDocument document,
    required String actorId,
    WorkflowRole? actorRole,
    String? magicLinkToken,
    String changeSummary = 'Updated version',
    required EnterpriseDocumentGovernanceService governance,
  }) {
    final access = checkAccess(
      document: document,
      actorId: actorId,
      actorRole: actorRole,
      magicLinkToken: magicLinkToken,
    );
    if (access.isExternalReviewer || !access.canEdit) {
      return GovernanceActionResult<DocumentVersion>(
        success: false,
        error: 'Create version blocked: ${access.reason}',
      );
    }
    return governance.createDocumentVersion(
      tierKey: tierKey,
      document: document,
      createdBy: actorId,
      changeSummary: changeSummary,
    );
  }

  /// Service-enforced signature stamp: hard-blocks external reviewers and non-editors.
  GovernanceActionResult<DocumentSignature> applySignatureAuthorized({
    required String tierKey,
    required TmgVaultDocument document,
    required String actorId,
    required String signerName,
    WorkflowRole? actorRole,
    String? magicLinkToken,
    String ipAddress = '0.0.0.0',
    required EnterpriseDocumentGovernanceService governance,
  }) {
    final access = checkAccess(
      document: document,
      actorId: actorId,
      actorRole: actorRole,
      magicLinkToken: magicLinkToken,
    );
    if (access.isExternalReviewer || !access.canEdit) {
      return GovernanceActionResult<DocumentSignature>(
        success: false,
        error: 'Signature blocked: ${access.reason}',
      );
    }
    return governance.applySignatureStamp(
      tierKey: tierKey,
      document: document,
      signerId: actorId,
      signerName: signerName,
      ipAddress: ipAddress,
    );
  }

  /// Service-enforced workflow submission: hard-blocks external reviewers and non-editors.
  GovernanceActionResult<DocumentWorkflow> submitWorkflowAuthorized({
    required String tierKey,
    required TmgVaultDocument document,
    required String actorId,
    WorkflowRole? actorRole,
    String? magicLinkToken,
    String workflowType = 'approval',
    String comments = '',
    required EnterpriseDocumentGovernanceService governance,
  }) {
    final access = checkAccess(
      document: document,
      actorId: actorId,
      actorRole: actorRole,
      magicLinkToken: magicLinkToken,
    );
    if (access.isExternalReviewer || !access.canEdit) {
      return GovernanceActionResult<DocumentWorkflow>(
        success: false,
        error: 'Workflow submission blocked: ${access.reason}',
      );
    }
    return governance.submitForApproval(
      tierKey: tierKey,
      document: document,
      submittedBy: actorId,
      actorRole: actorRole ?? WorkflowRole.initiator,
      workflowType: workflowType,
      comments: comments,
    );
  }

  /// Service-enforced deletion check combining authorization + retention/legal hold lock.
  GovernanceActionResult<bool> deleteDocumentAuthorized({
    required TmgVaultDocument document,
    required String actorId,
    WorkflowRole? actorRole,
    String? magicLinkToken,
    DateTime? atTime,
    required EnterpriseDocumentGovernanceService governance,
  }) {
    final access = checkAccess(
      document: document,
      actorId: actorId,
      actorRole: actorRole,
      magicLinkToken: magicLinkToken,
      atTime: atTime,
    );
    if (access.isExternalReviewer || !access.canDelete) {
      return GovernanceActionResult<bool>(
        success: false,
        data: false,
        error: 'Delete blocked: ${access.reason}',
      );
    }
    return governance.canDeleteDocument(document: document, atTime: atTime);
  }

  /// Adds a version-bound comment (allowed for owner, admin, editor, commenter, and active external reviewers).
  GovernanceActionResult<DocumentComment> addComment({
    required String tierKey,
    required TmgVaultDocument document,
    required int versionNumber,
    required String authorId,
    required String authorName,
    required String text,
    WorkflowRole? actorRole,
    String? magicLinkToken,
    EnterpriseDocumentGovernanceService? governance,
  }) {
    if (text.trim().isEmpty) {
      return const GovernanceActionResult<DocumentComment>(
        success: false,
        error: 'Comment text cannot be empty.',
      );
    }
    final access = checkAccess(
      document: document,
      actorId: authorId,
      actorRole: actorRole,
      magicLinkToken: magicLinkToken,
    );
    if (!access.canComment) {
      return GovernanceActionResult<DocumentComment>(
        success: false,
        error: 'Comment blocked: ${access.reason}',
      );
    }
    final now = DateTime.now();
    final comment = DocumentComment(
      id: 'cmt_${now.microsecondsSinceEpoch}_${_comments.length}',
      documentId: document.id,
      versionNumber: versionNumber,
      authorId: access.actorId,
      authorName: authorName.trim(),
      isExternal: access.isExternalReviewer,
      text: text.trim(),
      createdAt: now,
    );
    _comments.add(comment);
    governance?.recordAudit(
      tierKey: tierKey,
      entityId: document.id,
      entityType: 'comment',
      action: 'CommentAdded',
      performedBy: access.actorId,
      metadata: {
        'commentId': comment.id,
        'versionNumber': versionNumber,
        'isExternal': access.isExternalReviewer,
      },
    );
    return GovernanceActionResult<DocumentComment>(
      success: true,
      data: comment,
    );
  }

  GovernanceActionResult<DocumentComment> editComment({
    required String tierKey,
    required String commentId,
    required String actorId,
    required String newText,
    EnterpriseDocumentGovernanceService? governance,
  }) {
    final idx = _comments.indexWhere((c) => c.id == commentId && !c.deleted);
    if (idx == -1) {
      return const GovernanceActionResult<DocumentComment>(
        success: false,
        error: 'Comment not found.',
      );
    }
    final current = _comments[idx];
    if (current.authorId != actorId) {
      return const GovernanceActionResult<DocumentComment>(
        success: false,
        error: 'Only the comment author can edit this comment.',
      );
    }
    final updated = current.copyWith(
      text: newText.trim(),
      updatedAt: DateTime.now(),
    );
    _comments[idx] = updated;
    governance?.recordAudit(
      tierKey: tierKey,
      entityId: current.documentId,
      entityType: 'comment',
      action: 'CommentEdited',
      performedBy: actorId,
      metadata: {'commentId': commentId},
    );
    return GovernanceActionResult<DocumentComment>(
      success: true,
      data: updated,
    );
  }

  GovernanceActionResult<bool> deleteComment({
    required String tierKey,
    required String commentId,
    required String actorId,
    WorkflowRole? actorRole,
    EnterpriseDocumentGovernanceService? governance,
  }) {
    final idx = _comments.indexWhere((c) => c.id == commentId && !c.deleted);
    if (idx == -1) {
      return const GovernanceActionResult<bool>(
        success: false,
        error: 'Comment not found.',
      );
    }
    final current = _comments[idx];
    if (current.authorId != actorId &&
        actorRole != WorkflowRole.administrator) {
      return const GovernanceActionResult<bool>(
        success: false,
        error: 'Only the author or an administrator can delete this comment.',
      );
    }
    _comments[idx] = current.copyWith(deleted: true, updatedAt: DateTime.now());
    governance?.recordAudit(
      tierKey: tierKey,
      entityId: current.documentId,
      entityType: 'comment',
      action: 'CommentDeleted',
      performedBy: actorId,
      metadata: {'commentId': commentId},
    );
    return const GovernanceActionResult<bool>(success: true, data: true);
  }

  /// Line-by-line redline comparison between two immutable DocumentVersion snapshots.
  static DocumentVersionComparison compareVersions({
    required DocumentVersion older,
    required DocumentVersion newer,
  }) {
    final oldLines = older.extractedText.split(RegExp(r'\r?\n'));
    final newLines = newer.extractedText.split(RegExp(r'\r?\n'));
    final m = oldLines.length;
    final n = newLines.length;
    final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
    for (int i = m - 1; i >= 0; i--) {
      for (int j = n - 1; j >= 0; j--) {
        if (oldLines[i] == newLines[j]) {
          dp[i][j] = 1 + dp[i + 1][j + 1];
        } else {
          dp[i][j] = dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1];
        }
      }
    }
    final diffLines = <VersionDiffLine>[];
    int i = 0, j = 0;
    int added = 0, removed = 0, unchanged = 0;
    while (i < m && j < n) {
      if (oldLines[i] == newLines[j]) {
        diffLines.add(
          VersionDiffLine(
            operation: 'unchanged',
            text: oldLines[i],
            oldLineNumber: i + 1,
            newLineNumber: j + 1,
          ),
        );
        unchanged++;
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        diffLines.add(
          VersionDiffLine(
            operation: 'removed',
            text: oldLines[i],
            oldLineNumber: i + 1,
          ),
        );
        removed++;
        i++;
      } else {
        diffLines.add(
          VersionDiffLine(
            operation: 'added',
            text: newLines[j],
            newLineNumber: j + 1,
          ),
        );
        added++;
        j++;
      }
    }
    while (i < m) {
      diffLines.add(
        VersionDiffLine(
          operation: 'removed',
          text: oldLines[i],
          oldLineNumber: i + 1,
        ),
      );
      removed++;
      i++;
    }
    while (j < n) {
      diffLines.add(
        VersionDiffLine(
          operation: 'added',
          text: newLines[j],
          newLineNumber: j + 1,
        ),
      );
      added++;
      j++;
    }
    return DocumentVersionComparison(
      documentId: newer.documentId,
      fromVersion: older.versionNumber,
      toVersion: newer.versionNumber,
      oldTitle: older.title,
      newTitle: newer.title,
      titleChanged: older.title != newer.title,
      lines: diffLines,
      addedCount: added,
      removedCount: removed,
      unchangedCount: unchanged,
    );
  }

  /// Builds a SHA-256 sealed Compliance Export v2 JSON packet for audit and regulatory review.
  static String buildComplianceExportJson({
    required TmgVaultDocument document,
    required EnterpriseDocumentGovernanceService governance,
    List<DocumentShareGrant> shareGrants = const [],
    List<DocumentComment> comments = const [],
    Map<String, dynamic>? permissionSnapshot,
    required String exportedBy,
  }) {
    final chainValid = governance.verifyAuditChain();
    final retention = governance.retentionPolicyForDocument(document.id);
    final versions = governance.versionsForDocument(document.id);
    final sigs = governance.signatures
        .where((s) => s.documentId == document.id)
        .toList();
    final docGrants = shareGrants
        .where((g) => g.documentId == document.id)
        .toList();
    final docComments = comments
        .where((c) => c.documentId == document.id)
        .toList();
    final auditTrail = governance.auditTrailForEntity(document.id);
    final externalReviewerHistory = docGrants
        .where((g) => g.isExternalReviewer)
        .map((g) => g.toMap())
        .toList();

    final timeline =
        <Map<String, dynamic>>[
          ...auditTrail.map(
            (a) => {
              'type': 'audit',
              'timestamp': a.timestamp.toUtc().toIso8601String(),
              'actor': a.performedBy,
              'action': a.action,
              'details': a.toMap(),
            },
          ),
          ...docComments.map(
            (c) => {
              'type': 'comment',
              'timestamp': c.createdAt.toUtc().toIso8601String(),
              'actor': c.authorId,
              'action': 'CommentAdded',
              'details': c.toMap(),
            },
          ),
          ...docGrants.map(
            (g) => {
              'type': 'share_grant',
              'timestamp': g.grantedAt.toUtc().toIso8601String(),
              'actor': g.grantedBy,
              'action': g.isExternalReviewer
                  ? 'ExternalReviewerInvited'
                  : 'ShareGranted',
              'details': g.toMap(),
            },
          ),
          ...versions.map(
            (v) => {
              'type': 'version',
              'timestamp': v.createdAt.toUtc().toIso8601String(),
              'actor': v.createdBy,
              'action': 'VersionCreated',
              'details': v.toMap(),
            },
          ),
          ...sigs.map(
            (s) => {
              'type': 'signature',
              'timestamp': s.signedAt.toUtc().toIso8601String(),
              'actor': s.signerId,
              'action': 'DocumentSigned',
              'details': s.toMap(),
            },
          ),
        ]..sort(
          (a, b) =>
              (a['timestamp'] as String).compareTo(b['timestamp'] as String),
        );

    final payload = <String, dynamic>{
      'schemaVersion': 'tmg_compliance_export_v2',
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'exportedBy': exportedBy,
      'auditChainVerified': chainValid,
      'document': document.toMap(),
      'retentionPolicy': retention?.toMap(),
      'versions': versions.map((v) => v.toMap()).toList(),
      'signatures': sigs.map((s) => s.toMap()).toList(),
      'shareGrants': docGrants.map((g) => g.toMap()).toList(),
      'comments': docComments.map((c) => c.toMap()).toList(),
      'auditTrail': auditTrail.map((a) => a.toMap()).toList(),
      'permissionSnapshot': permissionSnapshot,
      'externalReviewerHistory': externalReviewerHistory,
      'activityTimeline': timeline,
    };

    final canonical = jsonEncode(payload);
    payload['packetSha256'] = GovernanceSha256.hexDigest(canonical);
    return const JsonEncoder.withIndent('  ').convert(payload);
  }
}
