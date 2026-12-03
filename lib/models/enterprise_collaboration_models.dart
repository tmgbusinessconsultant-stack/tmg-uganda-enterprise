enum ShareAccessLevel {
  viewer,
  externalReviewer,
  commenter,
  editor,
}

class PermissionCheckResult {
  final String documentId;
  final String actorId;
  final bool canView;
  final bool canComment;
  final bool canEdit;
  final bool canShare;
  final bool canDelete;
  final bool isExternalReviewer;
  final String source; // 'owner', 'administrator_role', 'share_grant', 'external_magic_link', 'none'
  final String reason;

  const PermissionCheckResult({
    required this.documentId,
    required this.actorId,
    required this.canView,
    required this.canComment,
    required this.canEdit,
    required this.canShare,
    required this.canDelete,
    this.isExternalReviewer = false,
    required this.source,
    required this.reason,
  });

  Map<String, dynamic> effectivePermissionsMap() => {
        'documentId': documentId,
        'actorId': actorId,
        'source': source,
        'isExternalReviewer': isExternalReviewer,
        'canView': canView,
        'canComment': canComment,
        'canEdit': canEdit,
        'canShare': canShare,
        'canDelete': canDelete,
        'reason': reason,
      };
}

class DocumentShareGrant {
  final String id;
  final String documentId;
  final String recipientId; // userId or external email
  final String recipientName;
  final bool isExternalReviewer;
  final ShareAccessLevel accessLevel;
  final String grantedBy;
  final DateTime grantedAt;
  final DateTime? expiresAt;
  final bool revoked;
  final String? magicTokenHash; // SHA-256(token) only - raw token is never persisted

  const DocumentShareGrant({
    required this.id,
    required this.documentId,
    required this.recipientId,
    required this.recipientName,
    this.isExternalReviewer = false,
    this.accessLevel = ShareAccessLevel.viewer,
    required this.grantedBy,
    required this.grantedAt,
    this.expiresAt,
    this.revoked = false,
    this.magicTokenHash,
  });

  bool isActiveAt(DateTime now) {
    if (revoked) return false;
    if (expiresAt != null && !now.isBefore(expiresAt!)) return false;
    return true;
  }

  DocumentShareGrant copyWith({
    ShareAccessLevel? accessLevel,
    DateTime? expiresAt,
    bool? revoked,
    String? magicTokenHash,
  }) {
    return DocumentShareGrant(
      id: id,
      documentId: documentId,
      recipientId: recipientId,
      recipientName: recipientName,
      isExternalReviewer: isExternalReviewer,
      accessLevel: accessLevel ?? this.accessLevel,
      grantedBy: grantedBy,
      grantedAt: grantedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      revoked: revoked ?? this.revoked,
      magicTokenHash: magicTokenHash ?? this.magicTokenHash,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'documentId': documentId,
        'recipientId': recipientId,
        'recipientName': recipientName,
        'isExternalReviewer': isExternalReviewer,
        'accessLevel': accessLevel.name,
        'grantedBy': grantedBy,
        'grantedAt': grantedAt.toIso8601String(),
        'expiresAt': expiresAt?.toIso8601String(),
        'revoked': revoked,
        'hasMagicLink': magicTokenHash != null,
      };
}

class ExternalReviewerInviteResult {
  final DocumentShareGrant grant;
  final String oneTimeMagicToken;

  const ExternalReviewerInviteResult({
    required this.grant,
    required this.oneTimeMagicToken,
  });
}

class DocumentComment {
  final String id;
  final String documentId;
  final int versionNumber;
  final String? parentCommentId;
  final String authorId;
  final String authorName;
  final bool isExternal;
  final String text;
  final List<String> mentions;
  final bool resolved;
  final String? resolvedBy;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool deleted;

  const DocumentComment({
    required this.id,
    required this.documentId,
    required this.versionNumber,
    this.parentCommentId,
    required this.authorId,
    required this.authorName,
    this.isExternal = false,
    required this.text,
    this.mentions = const [],
    this.resolved = false,
    this.resolvedBy,
    required this.createdAt,
    this.updatedAt,
    this.deleted = false,
  });

  DocumentComment copyWith({
    String? text,
    List<String>? mentions,
    bool? resolved,
    String? resolvedBy,
    DateTime? updatedAt,
    bool? deleted,
  }) {
    return DocumentComment(
      id: id,
      documentId: documentId,
      versionNumber: versionNumber,
      parentCommentId: parentCommentId,
      authorId: authorId,
      authorName: authorName,
      isExternal: isExternal,
      text: text ?? this.text,
      mentions: mentions ?? this.mentions,
      resolved: resolved ?? this.resolved,
      resolvedBy: resolvedBy ?? this.resolvedBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'documentId': documentId,
        'versionNumber': versionNumber,
        'parentCommentId': parentCommentId,
        'authorId': authorId,
        'authorName': authorName,
        'isExternal': isExternal,
        'text': deleted ? '[deleted]' : text,
        'mentions': mentions,
        'resolved': resolved,
        'resolvedBy': resolvedBy,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'deleted': deleted,
      };
}

class VersionDiffLine {
  final String operation; // 'unchanged', 'added', 'removed'
  final String text;
  final int? oldLineNumber;
  final int? newLineNumber;

  const VersionDiffLine({
    required this.operation,
    required this.text,
    this.oldLineNumber,
    this.newLineNumber,
  });
}

class DocumentVersionComparison {
  final String documentId;
  final int fromVersion;
  final int toVersion;
  final bool titleChanged;
  final String oldTitle;
  final String newTitle;
  final int addedCount;
  final int removedCount;
  final int unchangedCount;
  final List<VersionDiffLine> lines;

  const DocumentVersionComparison({
    required this.documentId,
    required this.fromVersion,
    required this.toVersion,
    required this.titleChanged,
    required this.oldTitle,
    required this.newTitle,
    required this.addedCount,
    required this.removedCount,
    required this.unchangedCount,
    required this.lines,
  });
}
