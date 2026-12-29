import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';

class DocumentAuditService {
  static final DocumentAuditService instance = DocumentAuditService._();
  DocumentAuditService._();

  final List<DocumentAuditEvent> _events = [];

  List<DocumentAuditEvent> get allEvents => List.unmodifiable(_events);

  void loadFromJsonList(List<dynamic> rawList) {
    _events
      ..clear()
      ..addAll(
        rawList.whereType<Map<dynamic, dynamic>>().map(
          (m) => DocumentAuditEvent.fromJson(Map<String, dynamic>.from(m)),
        ),
      );
  }

  List<Map<String, dynamic>> toJsonList() =>
      _events.map((e) => e.toJson()).toList();

  void record({
    required TmgUserContext user,
    required EnterpriseDocument document,
    required String action,
    required String details,
  }) {
    _events.insert(
      0,
      DocumentAuditEvent(
        id: 'aud_${DateTime.now().microsecondsSinceEpoch}_${_events.length}',
        documentId: document.id,
        documentTitle: document.title,
        businessId: document.businessId,
        actorName: user.userName,
        actorRole: user.roleCode,
        action: action,
        details: details,
        timestamp: DateTime.now(),
      ),
    );
  }

  List<DocumentAuditEvent> eventsForUser(TmgUserContext user) {
    if (user.isPlatformWide) return List.unmodifiable(_events);
    return _events.where((e) => e.businessId == user.businessId).toList();
  }
}
