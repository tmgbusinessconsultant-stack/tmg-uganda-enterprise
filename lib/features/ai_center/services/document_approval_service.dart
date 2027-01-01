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
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
    if (DocumentRepository.simulatePersistenceFailureForTest) {
      return 'Persistence failure: unable to submit document for approval.';
    }
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    doc.documentStatus = DocumentWorkflowStatus.inReview;
    doc.updatedAt = DateTime.now();

    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'SubmittedForReview',
      details:
          '${user.userName} (${user.userId}) submitted ${doc.title} (${doc.version}) for approval',
    );
    _repo.saveAndSync(doc, false);
    return null;
  }

  Future<String?> submitForApprovalAsync({
    required TmgUserContext user,
    required String documentId,
  }) async {
    final err = submitForApproval(user: user, documentId: documentId);
    if (err != null) return err;
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    final outcome = await _repo.saveAndSync(doc, false);
    if (outcome == PersistenceOutcome.failed) {
      return 'Persistence failure: document submission could not be durably saved.';
    }
    return null;
  }

  String? decideApproval({
    required TmgUserContext user,
    required String documentId,
    required bool approve,
    String reviewNote = '',
  }) {
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
    if (!user.hasPermission(DocumentPermission.approveDocuments)) {
      return 'Permission denied: Only Owner or Super Admin can approve documents.';
    }
    if (DocumentRepository.simulatePersistenceFailureForTest) {
      return 'Persistence failure: approval decision could not be durably saved.';
    }
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    final prevStatus = doc.documentStatus;
    final prevUpdatedAt = doc.updatedAt;
    doc.documentStatus = approve
        ? DocumentWorkflowStatus.approved
        : DocumentWorkflowStatus.rejected;
    doc.updatedAt = DateTime.now();

    if (DocumentRepository.simulatePersistenceFailureForTest) {
      doc.documentStatus = prevStatus;
      doc.updatedAt = prevUpdatedAt;
      return 'Persistence failure: approval decision could not be durably saved.';
    }

    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: approve ? 'Approved' : 'Rejected',
      details:
          '${user.userName} (${user.userId}) ${approve ? "approved" : "rejected"} ${doc.title}${reviewNote.isNotEmpty ? " ($reviewNote)" : ""}',
    );
    _repo.saveAndSync(doc, false);
    return null;
  }

  Future<String?> decideApprovalAsync({
    required TmgUserContext user,
    required String documentId,
    required bool approve,
    String reviewNote = '',
  }) async {
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    final prevStatus = doc?.documentStatus;
    final prevUpdatedAt = doc?.updatedAt;
    final err = decideApproval(
      user: user,
      documentId: documentId,
      approve: approve,
      reviewNote: reviewNote,
    );
    if (err != null) return err;
    final outcome = await _repo.saveAndSync(doc, false);
    if (outcome == PersistenceOutcome.failed) {
      if (doc != null && prevStatus != null) {
        doc.documentStatus = prevStatus;
        doc.updatedAt = prevUpdatedAt ?? DateTime.now();
      }
      return 'Persistence failure: approval decision could not be durably saved.';
    }
    return null;
  }
}
