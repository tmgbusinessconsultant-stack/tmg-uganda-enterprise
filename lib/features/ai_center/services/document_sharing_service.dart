import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import 'document_audit_service.dart';
import 'document_repository.dart';

class DocumentSharingService {
  static final DocumentSharingService instance = DocumentSharingService._();
  DocumentSharingService._();

  final _repo = DocumentRepository.instance;

  String? shareDocument({
    required TmgUserContext user,
    required String documentId,
    required String targetType,
    required String targetLabel,
    required String accessLevel,
    int? expiresInDays,
  }) {
    if (!user.hasPermission(DocumentPermission.shareDocuments)) {
      return 'Permission denied: ${user.roleCode} cannot share documents.';
    }
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    final now = DateTime.now();
    final grant = DocumentShareGrant(
      id: 'shr_${now.microsecondsSinceEpoch}',
      targetType: targetType,
      targetLabel: targetLabel.trim(),
      accessLevel: accessLevel,
      sharedBy: user.userName,
      sharedAt: now,
      expiresAt: expiresInDays != null && expiresInDays > 0
          ? now.add(Duration(days: expiresInDays))
          : null,
    );
    doc.shares.insert(0, grant);

    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'Shared',
      details: 'Shared with $targetType "${grant.targetLabel}" [$accessLevel]',
    );
    _repo.saveAndSync(doc);
    return null;
  }

  String? revokeShare({
    required TmgUserContext user,
    required String documentId,
    required String shareId,
  }) {
    if (!user.hasPermission(DocumentPermission.shareDocuments)) {
      return 'Permission denied: ${user.roleCode} cannot revoke shares.';
    }
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    for (final s in doc.shares) {
      if (s.id == shareId) {
        s.revoked = true;
        DocumentAuditService.instance.record(
          user: user,
          document: doc,
          action: 'ShareRevoked',
          details: 'Revoked ${s.targetType} access for ${s.targetLabel}',
        );
      }
    }
    _repo.saveAndSync(doc);
    return null;
  }
}
