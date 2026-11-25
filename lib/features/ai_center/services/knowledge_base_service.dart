import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import 'document_repository.dart';

class KnowledgeBaseService {
  static final KnowledgeBaseService instance = KnowledgeBaseService._();
  KnowledgeBaseService._();

  final _repo = DocumentRepository.instance;

  List<EnterpriseDocument> searchDocuments(
    TmgUserContext user, {
    String query = '',
    String category = 'ALL',
    DocumentWorkflowStatus? statusFilter,
    bool approvedKnowledgeOnly = false,
    bool starredOnly = false,
    bool includeRecycleBin = false,
  }) {
    if (!user.hasPermission(DocumentPermission.viewDocuments)) return const [];

    final cleanQ = query.trim().toLowerCase();
    final matches = _repo.rawDocuments.where((doc) {
      if (includeRecycleBin) {
        if (!doc.isDeleted) return false;
      } else {
        if (doc.isDeleted) return false;
      }
      if (!user.isPlatformWide && doc.businessId != user.businessId && doc.businessId != 'biz_001') {
        return false;
      }
      if (approvedKnowledgeOnly && doc.documentStatus != DocumentWorkflowStatus.approved) {
        return false;
      }
      if (starredOnly && !doc.isStarred) {
        return false;
      }
      if (user.roleCode == 'SUPERVISOR') {
        final allowedCat = doc.category == 'Operations' || doc.category == 'HR';
        final explicitlyShared = doc.shares.any((s) => s.isActive);
        if (!allowedCat && !explicitlyShared) return false;
      }
      if (user.roleCode == 'WORKER') {
        final isApprovedSopOrHr = doc.documentStatus == DocumentWorkflowStatus.approved &&
            (doc.category == 'Operations' || doc.category == 'HR');
        final explicitlyShared = doc.shares.any((s) => s.isActive);
        if (!isApprovedSopOrHr && !explicitlyShared) return false;
      }
      if (category != 'ALL' && doc.category.toLowerCase() != category.toLowerCase()) {
return false;
}
if (statusFilter != null && doc.documentStatus != statusFilter) {
return false;
}
if (cleanQ.isNotEmpty) {
final inTitle = doc.title.toLowerCase().contains(cleanQ);
final inContent = doc.content.toLowerCase().contains(cleanQ);
final inTags = doc.tags.any((t) => t.toLowerCase().contains(cleanQ));
final inCat = doc.category.toLowerCase().contains(cleanQ);
if (!inTitle && !inContent && !inTags && !inCat) return false;
}
return true;
}).toList();
matches.sort((a, b) {
if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
return b.updatedAt.compareTo(a.updatedAt);
});
return matches;
}
}