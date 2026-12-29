import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import 'document_audit_service.dart';
import 'document_repository.dart';

class DocumentTaskService {
  static final DocumentTaskService instance = DocumentTaskService._();
  DocumentTaskService._();

  final _repo = DocumentRepository.instance;

  void addComment({
    required TmgUserContext user,
    required String documentId,
    required String message,
  }) {
    if (message.trim().isEmpty) return;
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return;
    doc.comments.add(
      DocumentComment(
        id: 'cmt_${DateTime.now().microsecondsSinceEpoch}',
        authorName: user.userName,
        authorRole: user.roleCode,
        message: message.trim(),
        createdAt: DateTime.now(),
      ),
    );
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'Commented',
      details: '${user.userName}: ${message.trim()}',
    );
    _repo.saveAndSync(doc);
  }

  void addTask({
    required TmgUserContext user,
    required String documentId,
    required String title,
    required String assigneeLabel,
  }) {
    if (title.trim().isEmpty) return;
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return;
    final cleanAssignee = assigneeLabel.trim().isEmpty
        ? 'Branch Team'
        : assigneeLabel.trim();
    doc.tasks.add(
      DocumentTask(
        id: 'tsk_${DateTime.now().microsecondsSinceEpoch}',
        title: title.trim(),
        assigneeLabel: cleanAssignee,
        assignedBy: user.userName,
        createdAt: DateTime.now(),
      ),
    );
    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'TaskAssigned',
      details: 'Assigned task "${title.trim()}" to $cleanAssignee',
    );
    _repo.saveAndSync(doc);
  }

  void toggleTaskCompletion({
    required TmgUserContext user,
    required String documentId,
    required String taskId,
  }) {
    final doc = _repo.findByIdForTenant(user.businessId, documentId);
    if (doc == null) return;
    for (final t in doc.tasks) {
      if (t.id == taskId) {
        t.completed = !t.completed;
        DocumentAuditService.instance.record(
          user: user,
          document: doc,
          action: t.completed ? 'TaskCompleted' : 'TaskReopened',
          details:
              '${user.userName} marked task "${t.title}" ${t.completed ? "completed" : "open"}',
        );
      }
    }
    _repo.saveAndSync(doc);
  }
}
