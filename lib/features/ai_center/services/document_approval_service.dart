import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import '../../../services/security/audit_log_service.dart';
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
    if (!user.hasPermission(DocumentPermission.editDocuments) &&
        !user.hasPermission(DocumentPermission.createDocuments)) {
      return 'Permission denied: ${user.roleCode} cannot submit documents for review.';
    }
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    if (doc.documentStatus != DocumentWorkflowStatus.draft &&
        doc.documentStatus != DocumentWorkflowStatus.rejected) {
      return 'Workflow Block: Only Draft or Rejected documents can be submitted for review.';
    }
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
    if (doc.documentStatus != DocumentWorkflowStatus.inReview) {
      return 'Workflow Block: Document must be In Review before an approval decision.';
    }
    final roleUpper = user.roleCode.trim().toUpperCase();
    if (doc.ownerId == user.userId &&
        roleUpper != 'BOSS' &&
        roleUpper != 'OWNER' &&
        roleUpper != 'ADMIN') {
      return 'Separation of Duties: Document authors cannot self-approve their own submission.';
    }
    final prevStatus = doc.documentStatus;
    final prevUpdatedAt = doc.updatedAt;
    doc.documentStatus = approve
        ? DocumentWorkflowStatus.approved
        : DocumentWorkflowStatus.rejected;
    if (approve) {
      doc.approvedAtUtc = DateTime.now().toUtc();
    }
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

  /// Publishes an Approved controlled record into the active Document Register.
  String? publishDocument({
    required TmgUserContext user,
    required String documentId,
  }) {
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
    if (!user.hasPermission(DocumentPermission.manageVault) &&
        !user.hasPermission(DocumentPermission.approveDocuments)) {
      return 'Permission denied: Only Document Controller, Compliance Officer, or Owner can publish records.';
    }
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    if (doc.documentStatus != DocumentWorkflowStatus.approved) {
      return 'Workflow Block: Document must be Approved before publishing.';
    }
    doc.documentStatus = DocumentWorkflowStatus.published;
    doc.updatedAtUtc = DateTime.now().toUtc();
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'Published',
      details:
          'Published controlled record ${doc.documentNumber} (${doc.version})',
    );
    AuditLogService.record(
      businessId: user.businessId,
      actorName: user.userName,
      actorRole: user.roleCode,
      action: 'DOCUMENT_PUBLISHED',
      details: 'Published ${doc.documentNumber} (${doc.id}) ${doc.version}',
    );
    _repo.saveAndSync(doc, false);
    return null;
  }

  /// Issues a formal Aconex-style transmittal for a Published controlled record.
  String? issueTransmittal({
    required TmgUserContext user,
    required String documentId,
    required List<String> recipientIds,
    required String purpose,
  }) {
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
    if (!user.hasPermission(DocumentPermission.shareDocuments) &&
        !user.hasPermission(DocumentPermission.manageVault)) {
      return 'Permission denied: ${user.roleCode} cannot issue controlled transmittals.';
    }
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    if (doc.documentStatus != DocumentWorkflowStatus.published &&
        doc.documentStatus != DocumentWorkflowStatus.approved) {
      return 'Workflow Block: Only Approved or Published records can be transmitted.';
    }
    final now = DateTime.now().toUtc();
    final txId = 'TRN-${now.microsecondsSinceEpoch}';
    doc.transmittals.insert(0, {
      'transmittalId': txId,
      'documentNumber': doc.documentNumber,
      'version': doc.version,
      'purpose': purpose.trim().isEmpty
          ? 'For Information & Compliance'
          : purpose.trim(),
      'recipients': recipientIds
          .map((r) => r.trim())
          .where((r) => r.isNotEmpty)
          .toList(),
      'acknowledgedBy': <String>[],
      'issuedBy': user.userName,
      'issuedByRole': user.roleCode,
      'issuedAtUtc': now.toIso8601String(),
    });
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'Transmitted',
      details:
          'Issued Transmittal $txId for ${doc.documentNumber} to ${recipientIds.length} recipients',
    );
    AuditLogService.record(
      businessId: user.businessId,
      actorName: user.userName,
      actorRole: user.roleCode,
      action: 'DOCUMENT_TRANSMITTED',
      details: 'Transmittal $txId for ${doc.documentNumber}',
    );
    _repo.saveAndSync(doc, false);
    return null;
  }

  /// Records recipient acknowledgment receipt on a formal transmittal.
  String? acknowledgeTransmittal({
    required TmgUserContext user,
    required String documentId,
    required String transmittalId,
  }) {
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified actor identity.';
    }
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return 'Document not found.';
    for (final tx in doc.transmittals) {
      if (tx['transmittalId'] == transmittalId) {
        final acks = List<String>.from(
          tx['acknowledgedBy'] as List? ?? const [],
        );
        if (!acks.contains(user.userId)) {
          acks.add(user.userId);
          tx['acknowledgedBy'] = acks;
        }
        DocumentAuditService.instance.record(
          user: user,
          document: doc,
          action: 'TransmittalAcknowledged',
          details:
              '${user.userName} acknowledged $transmittalId on ${doc.documentNumber}',
        );
        _repo.saveAndSync(doc, false);
        return null;
      }
    }
    return 'Transmittal not found.';
  }
}
