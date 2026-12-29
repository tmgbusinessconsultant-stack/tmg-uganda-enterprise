import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import 'document_repository.dart';

class KnowledgeBaseService {
  static final KnowledgeBaseService instance = KnowledgeBaseService.internal();
  KnowledgeBaseService.internal();
  final _repo = DocumentRepository.instance;
  List searchDocuments(
    TmgUserContext user, {
    String query = '',
    String category = 'ALL',
    DocumentWorkflowStatus? statusFilter,
    bool approvedKnowledgeOnly = false,
    bool starredOnly = false,
    bool includeRecycleBin = false,
  }) {
    final cleanBiz = user.businessId.trim();
    if (cleanBiz.isEmpty ||
        !user.hasPermission(DocumentPermission.viewDocuments)) {
      return const [];
    }
    final cleanQ = query.trim().toLowerCase();
    final userBranch = (user.branchId ?? '').trim();
    final matches = _repo.rawDocuments.where((doc) {
      // Strict tenant boundary: never leak cross-tenant or hardcoded biz_001 documents
      if (doc.businessId != cleanBiz) {
        return false;
      }
      if (includeRecycleBin) {
        if (!doc.isDeleted) return false;
      } else {
        if (doc.isDeleted) return false;
      }
      // Branch-level isolation for branch-scoped actors
      final docBranch = (doc.branchId ?? 'ALL').trim();
      final withinBranchScope =
          userBranch.isEmpty ||
          userBranch == 'ALL' ||
          docBranch.isEmpty ||
          docBranch == 'ALL' ||
          docBranch == userBranch;
      final explicitlyShared = doc.shares.any((s) => s.isActive);
      if (!withinBranchScope && !explicitlyShared) {
        return false;
      }
      if (approvedKnowledgeOnly &&
          doc.documentStatus != DocumentWorkflowStatus.approved) {
        return false;
      }
      if (starredOnly && !doc.isStarred) {
        return false;
      }
      if (user.roleCode == 'SUPERVISOR') {
        final allowedCat = doc.category == 'Operations' || doc.category == 'HR';
        if (!allowedCat && !explicitlyShared) return false;
      }
      if (user.roleCode == 'WORKER') {
        final isApprovedSopOrHr =
            doc.documentStatus == DocumentWorkflowStatus.approved &&
            (doc.category == 'Operations' || doc.category == 'HR');
        if (!isApprovedSopOrHr && !explicitlyShared) return false;
      }
      if (category != 'ALL' &&
          doc.category.toLowerCase() != category.toLowerCase()) {
        return false;
      }
      if (statusFilter != null && doc.documentStatus != statusFilter) {
        return false;
      }
      if (cleanQ.isNotEmpty) {
        final inTitle = doc.title.toLowerCase().contains(cleanQ);
        final inContent = doc.contentPlainText.toLowerCase().contains(cleanQ);
        final inTags = doc.tags.any((t) => t.toLowerCase().contains(cleanQ));
        final inCat = doc.category.toLowerCase().contains(cleanQ);
        final inType = (doc.documentType ?? '').toLowerCase().contains(cleanQ);
        final inTemplate = (doc.templateId ?? '').toLowerCase().contains(
          cleanQ,
        );
        if (!inTitle &&
            !inContent &&
            !inTags &&
            !inCat &&
            !inType &&
            !inTemplate) {
          return false;
        }
      }
      return true;
    }).toList();
    matches.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.updatedAtUtc.compareTo(a.updatedAtUtc);
    });
    return matches;
  }
}
