import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import 'document_audit_service.dart';
import 'document_repository.dart';

class DocumentApprovalService {
  static final DocumentApprovalService instance = DocumentApprovalService._();
  DocumentApprovalService._();

  final _repo = DocumentRepository.instance;

  String? submitForApproval({
    required TmgUserContext user,
    required String documentId,
  }) {
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    doc.documentStatus = DocumentWorkflowStatus.inReview;
    doc.updatedAt = DateTime.now();

    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'SubmittedForReview',
      details:
          '${user.userName} submitted ${doc.title} (${doc.version}) for approval',
    );
    _repo.saveAndSync(doc);
    return null;
  }

  String? decideApproval({
    required TmgUserContext user,
    required String documentId,
    required bool approve,
    String reviewNote = '',
  }) {
    if (!user.hasPermission(DocumentPermission.approveDocuments)) {
      return 'Permission denied: Only Owner or Super Admin can approve documents.';
    }
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    doc.documentStatus = approve
        ? DocumentWorkflowStatus.approved
        : DocumentWorkflowStatus.rejected;
    doc.updatedAt = DateTime.now();

    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: approve ? 'Approved' : 'Rejected',
      details:
          '${user.userName} ${approve ? "approved" : "rejected"} ${doc.title}${reviewNote.isNotEmpty ? " ($reviewNote)" : ""}',
    );
    _repo.saveAndSync(doc);
    return null;
  }
}
