enum DocumentWorkflowStatus {
  draft('Draft'),
  inReview('In Review'),
  approved('Approved'),
  rejected('Rejected'),
  archived('Archived'),
  expired('Expired');

  final String label;
  const DocumentWorkflowStatus(this.label);

  static DocumentWorkflowStatus fromName(String raw) {
    return DocumentWorkflowStatus.values.firstWhere(
      (e) => e.name == raw || e.label.toLowerCase() == raw.toLowerCase(),
      orElse: () => DocumentWorkflowStatus.draft,
    );
  }
}

enum DocumentClassification {
  publicDoc('Public'),
  internal('Internal'),
  confidential('Confidential'),
  restricted('Restricted');

  final String label;
  const DocumentClassification(this.label);

  static DocumentClassification fromName(String raw) {
    return DocumentClassification.values.firstWhere(
      (e) => e.name == raw || e.label.toLowerCase() == raw.toLowerCase(),
      orElse: () => DocumentClassification.internal,
    );
  }
}

class DocumentVersion {
  final String versionLabel;
  final String content;
  final String editorName;
  final String changeSummary;
  final DateTime timestamp;

  const DocumentVersion({
    required this.versionLabel,
    required this.content,
    required this.editorName,
    required this.changeSummary,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'versionLabel': versionLabel,
        'content': content,
        'editorName': editorName,
        'changeSummary': changeSummary,
        'timestamp': timestamp.toIso8601String(),
      };

  factory DocumentVersion.fromJson(Map<String, dynamic> map) => DocumentVersion(
        versionLabel: (map['versionLabel'] ?? 'v1.0').toString(),
        content: (map['content'] ?? '').toString(),
        editorName: (map['editorName'] ?? 'System').toString(),
        changeSummary: (map['changeSummary'] ?? '').toString(),
        timestamp: DateTime.tryParse((map['timestamp'] ?? '').toString()) ?? DateTime.now(),
      );
}

class DocumentShareGrant {
  final String id;
  final String targetType;
  final String targetLabel;
  final String accessLevel;
  final String sharedBy;
  final DateTime sharedAt;
  final DateTime? expiresAt;
  bool revoked;

  DocumentShareGrant({
    required this.id,
    required this.targetType,
    required this.targetLabel,
    required this.accessLevel,
    required this.sharedBy,
    required this.sharedAt,
    this.expiresAt,
    this.revoked = false,
  });

  bool get isActive => !revoked && (expiresAt == null || expiresAt!.isAfter(DateTime.now()));

  Map<String, dynamic> toJson() => {
        'id': id,
        'targetType': targetType,
        'targetLabel': targetLabel,
        'accessLevel': accessLevel,
        'sharedBy': sharedBy,
        'sharedAt': sharedAt.toIso8601String(),
        'expiresAt': expiresAt?.toIso8601String(),
        'revoked': revoked,
      };

  factory DocumentShareGrant.fromJson(Map<String, dynamic> map) => DocumentShareGrant(
        id: (map['id'] ?? '').toString(),
        targetType: (map['targetType'] ?? 'Branch').toString(),
        targetLabel: (map['targetLabel'] ?? '').toString(),
        accessLevel: (map['accessLevel'] ?? 'View').toString(),
        sharedBy: (map['sharedBy'] ?? '').toString(),
        sharedAt: DateTime.tryParse((map['sharedAt'] ?? '').toString()) ?? DateTime.now(),
        expiresAt: map['expiresAt'] != null ? DateTime.tryParse(map['expiresAt'].toString()) : null,
        revoked: map['revoked'] == true,
      );
}

class DocumentComment {
  final String id;
  final String authorName;
  final String authorRole;
  final String message;
  final DateTime createdAt;
  bool resolved;

  DocumentComment({
    required this.id,
    required this.authorName,
    required this.authorRole,
    required this.message,
    required this.createdAt,
    this.resolved = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'authorName': authorName,
        'authorRole': authorRole,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
        'resolved': resolved,
      };

  factory DocumentComment.fromJson(Map<String, dynamic> map) => DocumentComment(
        id: (map['id'] ?? '').toString(),
        authorName: (map['authorName'] ?? '').toString(),
        authorRole: (map['authorRole'] ?? '').toString(),
        message: (map['message'] ?? '').toString(),
        createdAt: DateTime.tryParse((map['createdAt'] ?? '').toString()) ?? DateTime.now(),
        resolved: map['resolved'] == true,
      );
}

class DocumentTask {
  final String id;
  final String title;
  final String assigneeLabel;
  final String assignedBy;
  final DateTime createdAt;
  bool completed;

  DocumentTask({
    required this.id,
    required this.title,
    required this.assigneeLabel,
    required this.assignedBy,
    required this.createdAt,
    this.completed = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'assigneeLabel': assigneeLabel,
        'assignedBy': assignedBy,
        'createdAt': createdAt.toIso8601String(),
        'completed': completed,
      };

  factory DocumentTask.fromJson(Map<String, dynamic> map) => DocumentTask(
        id: (map['id'] ?? '').toString(),
        title: (map['title'] ?? '').toString(),
        assigneeLabel: (map['assigneeLabel'] ?? '').toString(),
        assignedBy: (map['assignedBy'] ?? '').toString(),
        createdAt: DateTime.tryParse((map['createdAt'] ?? '').toString()) ?? DateTime.now(),
        completed: map['completed'] == true,
      );
}

class DocumentAuditEvent {
  final String id;
  final String documentId;
  final String documentTitle;
  final String businessId;
  final String actorName;
  final String actorRole;
  final String action;
  final String details;
  final DateTime timestamp;

  const DocumentAuditEvent({
    required this.id,
    required this.documentId,
    required this.documentTitle,
    required this.businessId,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.details,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'documentId': documentId,
        'documentTitle': documentTitle,
        'businessId': businessId,
        'actorName': actorName,
        'actorRole': actorRole,
        'action': action,
        'details': details,
        'timestamp': timestamp.toIso8601String(),
      };

  factory DocumentAuditEvent.fromJson(Map<String, dynamic> map) => DocumentAuditEvent(
        id: (map['id'] ?? '').toString(),
        documentId: (map['documentId'] ?? '').toString(),
        documentTitle: (map['documentTitle'] ?? '').toString(),
        businessId: (map['businessId'] ?? '').toString(),
        actorName: (map['actorName'] ?? '').toString(),
        actorRole: (map['actorRole'] ?? '').toString(),
action: (map['action'] ?? '').toString(),
details: (map['details'] ?? '').toString(),
timestamp: DateTime.tryParse((map['timestamp'] ?? '').toString()) ?? DateTime.now(),
);
}
class EnterpriseDocument {
final String id;
final String title;
final String category;
final String description;
String content;
final String ownerId;
final String businessId;
final String? branchId;
final String createdBy;
final DateTime createdAt;
DateTime updatedAt;
final List tags;
String version;
DocumentWorkflowStatus documentStatus;
DocumentClassification classification;
String priority;
int retentionDays;
DateTime? reviewDate;
DateTime? expiryDate;
bool isStarred;
bool isPinned;
bool isDeleted;
DateTime? deletedAt;
final List versions;
final List shares;
final List comments;
final List tasks;
EnterpriseDocument({
required this.id,
required this.title,
required this.category,
this.description = '',
required this.content,
required this.ownerId,
required this.businessId,
this.branchId,
required this.createdBy,
required this.createdAt,
required this.updatedAt,
List? tags,
this.version = 'v1.0',
this.documentStatus = DocumentWorkflowStatus.draft,
this.classification = DocumentClassification.internal,
this.priority = 'Normal',
this.retentionDays = 1825,
this.reviewDate,
this.expiryDate,
this.isStarred = false,
this.isPinned = false,
this.isDeleted = false,
this.deletedAt,
List? versions,
List? shares,
List? comments,
List? tasks,
})  : tags = tags ?? [],
versions = versions ?? [],
shares = shares ?? [],
comments = comments ?? [],
tasks = tasks ?? [];
Map<String, dynamic> toJson() => {
'id': id,
'title': title,
'category': category,
'description': description,
'content': content,
'ownerId': ownerId,
'businessId': businessId,
'branchId': branchId,
'createdBy': createdBy,
'createdAt': createdAt.toIso8601String(),
'updatedAt': updatedAt.toIso8601String(),
'tags': tags,
'version': version,
'documentStatus': documentStatus.name,
'classification': classification.name,
'priority': priority,
'retentionDays': retentionDays,
'reviewDate': reviewDate?.toIso8601String(),
'expiryDate': expiryDate?.toIso8601String(),
'isStarred': isStarred,
'isPinned': isPinned,
'isDeleted': isDeleted,
'deletedAt': deletedAt?.toIso8601String(),
'versions': versions.map((v) => v.toJson()).toList(),
'shares': shares.map((s) => s.toJson()).toList(),
'comments': comments.map((c) => c.toJson()).toList(),
'tasks': tasks.map((t) => t.toJson()).toList(),
};
factory EnterpriseDocument.fromJson(Map<String, dynamic> map) => EnterpriseDocument(
id: (map['id'] ?? '').toString(),
title: (map['title'] ?? '').toString(),
category: (map['category'] ?? 'Operations').toString(),
description: (map['description'] ?? '').toString(),
content: (map['content'] ?? '').toString(),
ownerId: (map['ownerId'] ?? '').toString(),
businessId: (map['businessId'] ?? '').toString(),
branchId: map['branchId']?.toString(),
createdBy: (map['createdBy'] ?? '').toString(),
createdAt: DateTime.tryParse((map['createdAt'] ?? '').toString()) ?? DateTime.now(),
updatedAt: DateTime.tryParse((map['updatedAt'] ?? '').toString()) ?? DateTime.now(),
tags: (map['tags'] as List? ?? []).map((e) => e.toString()).toList(),
version: (map['version'] ?? 'v1.0').toString(),
documentStatus: DocumentWorkflowStatus.fromName((map['documentStatus'] ?? 'draft').toString()),
classification: DocumentClassification.fromName((map['classification'] ?? 'internal').toString()),
priority: (map['priority'] ?? 'Normal').toString(),
retentionDays: int.tryParse((map['retentionDays'] ?? '1825').toString()) ?? 1825,
reviewDate: map['reviewDate'] != null ? DateTime.tryParse(map['reviewDate'].toString()) : null,
expiryDate: map['expiryDate'] != null ? DateTime.tryParse(map['expiryDate'].toString()) : null,
isStarred: map['isStarred'] == true,
isPinned: map['isPinned'] == true,
isDeleted: map['isDeleted'] == true,
deletedAt: map['deletedAt'] != null ? DateTime.tryParse(map['deletedAt'].toString()) : null,
versions: (map['versions'] as List? ?? [])
.whereType<Map<dynamic, dynamic>>()
.map((m) => DocumentVersion.fromJson(Map<String, dynamic>.from(m)))
.toList(),
shares: (map['shares'] as List? ?? [])
.whereType<Map<dynamic, dynamic>>()
.map((m) => DocumentShareGrant.fromJson(Map<String, dynamic>.from(m)))
.toList(),
comments: (map['comments'] as List? ?? [])
.whereType<Map<dynamic, dynamic>>()
.map((m) => DocumentComment.fromJson(Map<String, dynamic>.from(m)))
.toList(),
tasks: (map['tasks'] as List? ?? [])
.whereType<Map<dynamic, dynamic>>()
.map((m) => DocumentTask.fromJson(Map<String, dynamic>.from(m)))
.toList(),
);
}