import 'dart:convert';

enum DocumentWorkflowStatus {
  draft('Draft'),
  inReview('In Review'),
  approved('Approved'),
  published('Published'),
  superseded('Superseded'),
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

class OrganizationDocumentLocale {
  final String localeCode;
  final String currencyCode;
  final String taxLabel;
  final double taxRatePercent;
  final String timezoneId;
  final String dateFormat;

  const OrganizationDocumentLocale({
    this.localeCode = 'en_US',
    this.currencyCode = 'USD',
    this.taxLabel = 'Tax',
    this.taxRatePercent = 0.0,
    this.timezoneId = 'UTC',
    this.dateFormat = 'yyyy-MM-dd',
  });

  Map<String, dynamic> toJson() => {
    'localeCode': localeCode,
    'currencyCode': currencyCode,
    'taxLabel': taxLabel,
    'taxRatePercent': taxRatePercent,
    'timezoneId': timezoneId,
    'dateFormat': dateFormat,
  };

  factory OrganizationDocumentLocale.fromJson(Map<String, dynamic> map) =>
      OrganizationDocumentLocale(
        localeCode: (map['localeCode'] ?? 'en_US').toString(),
        currencyCode: (map['currencyCode'] ?? 'USD').toString(),
        taxLabel: (map['taxLabel'] ?? 'Tax').toString(),
        taxRatePercent:
            double.tryParse((map['taxRatePercent'] ?? '0').toString()) ?? 0.0,
        timezoneId: (map['timezoneId'] ?? 'UTC').toString(),
        dateFormat: (map['dateFormat'] ?? 'yyyy-MM-dd').toString(),
      );
}

class DocumentMigrationEngine {
  static String plainTextToDeltaJson(String plainText) {
    final normalized = plainText.endsWith('\n') ? plainText : '$plainText\n';
    final ops = <Map<String, dynamic>>[
      {'insert': normalized},
    ];
    return jsonEncode(ops);
  }

  static String deltaJsonToPlainText(String deltaJson) {
    try {
      final decoded = jsonDecode(deltaJson);
      final List<dynamic> ops = decoded is List
          ? decoded
          : (decoded is Map && decoded['ops'] is List
                ? decoded['ops'] as List<dynamic>
                : const []);
      final buf = StringBuffer();
      for (final op in ops) {
        if (op is Map && op['insert'] is String) {
          buf.write(op['insert']);
        }
      }
      return buf.toString().trim();
    } catch (_) {
      return deltaJson.trim();
    }
  }
}

class DocumentVersion {
  final String versionLabel;
  final String contentDeltaJson;
  final String contentPlainText;
  final String editorName;
  final String changeSummary;
  final DateTime timestampUtc;

  DocumentVersion({
    required this.versionLabel,
    String? contentDeltaJson,
    String? contentPlainText,
    String? legacyContent,
    required this.editorName,
    required this.changeSummary,
    DateTime? timestampUtc,
    DateTime? timestamp,
  }) : contentPlainText = (contentPlainText ?? legacyContent ?? '').trim(),
       contentDeltaJson =
           (contentDeltaJson != null && contentDeltaJson.trim().isNotEmpty)
           ? contentDeltaJson
           : DocumentMigrationEngine.plainTextToDeltaJson(
               contentPlainText ?? legacyContent ?? '',
             ),
       timestampUtc = (timestampUtc ?? timestamp ?? DateTime.now()).toUtc();

  String get content => contentPlainText;
  DateTime get timestamp => timestampUtc.toLocal();

  Map<String, dynamic> toJson() => {
    'versionLabel': versionLabel,
    'contentDeltaJson': contentDeltaJson,
    'contentPlainText': contentPlainText,
    'content': contentPlainText,
    'editorName': editorName,
    'changeSummary': changeSummary,
    'timestampUtc': timestampUtc.toIso8601String(),
  };

  factory DocumentVersion.fromJson(Map<String, dynamic> map) {
    final rawPlain = (map['contentPlainText'] ?? map['content'] ?? '')
        .toString();
    final rawDelta = map['contentDeltaJson']?.toString();
    final parsedTs =
        DateTime.tryParse(
          (map['timestampUtc'] ?? map['timestamp'] ?? '').toString(),
        ) ??
        DateTime.now();
    return DocumentVersion(
      versionLabel: (map['versionLabel'] ?? 'v1.0').toString(),
      contentDeltaJson: (rawDelta != null && rawDelta.trim().isNotEmpty)
          ? rawDelta
          : DocumentMigrationEngine.plainTextToDeltaJson(rawPlain),
      contentPlainText: rawPlain.isNotEmpty
          ? rawPlain
          : (rawDelta != null
                ? DocumentMigrationEngine.deltaJsonToPlainText(rawDelta)
                : ''),
      editorName: (map['editorName'] ?? 'System').toString(),
      changeSummary: (map['changeSummary'] ?? '').toString(),
      timestampUtc: parsedTs.toUtc(),
    );
  }
}

class DocumentShareGrant {
  final String id;
  final String targetType;
  final String targetLabel;
  final String accessLevel;
  final String sharedBy;
  final DateTime sharedAtUtc;
  final DateTime? expiresAtUtc;
  bool revoked;

  DocumentShareGrant({
    required this.id,
    required this.targetType,
    required this.targetLabel,
    required this.accessLevel,
    required this.sharedBy,
    DateTime? sharedAtUtc,
    DateTime? sharedAt,
    DateTime? expiresAtUtc,
    DateTime? expiresAt,
    this.revoked = false,
  }) : sharedAtUtc = (sharedAtUtc ?? sharedAt ?? DateTime.now()).toUtc(),
       expiresAtUtc = (expiresAtUtc ?? expiresAt)?.toUtc();

  DateTime get sharedAt => sharedAtUtc.toLocal();
  DateTime? get expiresAt => expiresAtUtc?.toLocal();
  bool get isActive =>
      !revoked &&
      (expiresAtUtc == null || expiresAtUtc!.isAfter(DateTime.now().toUtc()));

  Map<String, dynamic> toJson() => {
    'id': id,
    'targetType': targetType,
    'targetLabel': targetLabel,
    'accessLevel': accessLevel,
    'sharedBy': sharedBy,
    'sharedAtUtc': sharedAtUtc.toIso8601String(),
    'expiresAtUtc': expiresAtUtc?.toIso8601String(),
    'revoked': revoked,
  };

  factory DocumentShareGrant.fromJson(Map<String, dynamic> map) =>
      DocumentShareGrant(
        id: (map['id'] ?? '').toString(),
        targetType: (map['targetType'] ?? 'Branch').toString(),
        targetLabel: (map['targetLabel'] ?? '').toString(),
        accessLevel: (map['accessLevel'] ?? 'View').toString(),
        sharedBy: (map['sharedBy'] ?? '').toString(),
        sharedAtUtc:
            (DateTime.tryParse(
                      (map['sharedAtUtc'] ?? map['sharedAt'] ?? '').toString(),
                    ) ??
                    DateTime.now())
                .toUtc(),
        expiresAtUtc: (map['expiresAtUtc'] ?? map['expiresAt']) != null
            ? DateTime.tryParse(
                (map['expiresAtUtc'] ?? map['expiresAt']).toString(),
              )?.toUtc()
            : null,
        revoked: map['revoked'] == true,
      );
}

class DocumentComment {
  final String id;
  final String authorName;
  final String authorRole;
  final String message;
  final DateTime createdAtUtc;
  bool resolved;

  DocumentComment({
    required this.id,
    required this.authorName,
    required this.authorRole,
    required this.message,
    DateTime? createdAtUtc,
    DateTime? createdAt,
    this.resolved = false,
  }) : createdAtUtc = (createdAtUtc ?? createdAt ?? DateTime.now()).toUtc();

  DateTime get createdAt => createdAtUtc.toLocal();
  Map<String, dynamic> toJson() => {
    'id': id,
    'authorName': authorName,
    'authorRole': authorRole,
    'message': message,
    'createdAtUtc': createdAtUtc.toIso8601String(),
    'resolved': resolved,
  };
  factory DocumentComment.fromJson(Map<String, dynamic> map) => DocumentComment(
    id: (map['id'] ?? '').toString(),
    authorName: (map['authorName'] ?? '').toString(),
    authorRole: (map['authorRole'] ?? '').toString(),
    message: (map['message'] ?? '').toString(),
    createdAtUtc:
        (DateTime.tryParse(
                  (map['createdAtUtc'] ?? map['createdAt'] ?? '').toString(),
                ) ??
                DateTime.now())
            .toUtc(),
    resolved: map['resolved'] == true,
  );
}

class DocumentTask {
  final String id;
  final String title;
  final String assigneeLabel;
  final String assignedBy;
  final DateTime createdAtUtc;
  bool completed;
  DocumentTask({
    required this.id,
    required this.title,
    required this.assigneeLabel,
    required this.assignedBy,
    DateTime? createdAtUtc,
    DateTime? createdAt,
    this.completed = false,
  }) : createdAtUtc = (createdAtUtc ?? createdAt ?? DateTime.now()).toUtc();
  DateTime get createdAt => createdAtUtc.toLocal();
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'assigneeLabel': assigneeLabel,
    'assignedBy': assignedBy,
    'createdAtUtc': createdAtUtc.toIso8601String(),
    'completed': completed,
  };
  factory DocumentTask.fromJson(Map<String, dynamic> map) => DocumentTask(
    id: (map['id'] ?? '').toString(),
    title: (map['title'] ?? '').toString(),
    assigneeLabel: (map['assigneeLabel'] ?? '').toString(),
    assignedBy: (map['assignedBy'] ?? '').toString(),
    createdAtUtc:
        (DateTime.tryParse(
                  (map['createdAtUtc'] ?? map['createdAt'] ?? '').toString(),
                ) ??
                DateTime.now())
            .toUtc(),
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
  final DateTime timestampUtc;
  DocumentAuditEvent({
    required this.id,
    required this.documentId,
    required this.documentTitle,
    required this.businessId,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.details,
    DateTime? timestampUtc,
    DateTime? timestamp,
  }) : timestampUtc = (timestampUtc ?? timestamp ?? DateTime.now()).toUtc();
  DateTime get timestamp => timestampUtc.toLocal();
  Map<String, dynamic> toJson() => {
    'id': id,
    'documentId': documentId,
    'documentTitle': documentTitle,
    'businessId': businessId,
    'actorName': actorName,
    'actorRole': actorRole,
    'action': action,
    'details': details,
    'timestampUtc': timestampUtc.toIso8601String(),
  };
  factory DocumentAuditEvent.fromJson(Map<String, dynamic> map) =>
      DocumentAuditEvent(
        id: (map['id'] ?? '').toString(),
        documentId: (map['documentId'] ?? '').toString(),
        documentTitle: (map['documentTitle'] ?? '').toString(),
        businessId: (map['businessId'] ?? '').toString(),
        actorName: (map['actorName'] ?? '').toString(),
        actorRole: (map['actorRole'] ?? '').toString(),
        action: (map['action'] ?? '').toString(),
        details: (map['details'] ?? '').toString(),
        timestampUtc:
            (DateTime.tryParse(
                      (map['timestampUtc'] ?? map['timestamp'] ?? '')
                          .toString(),
                    ) ??
                    DateTime.now())
                .toUtc(),
      );
}

class EnterpriseDocument {
  final String id;
  String documentNumber;
  String? supersededByDocumentId;
  final List<Map<String, dynamic>> transmittals;
  final String title;
  final String category;
  final String description;
  String contentDeltaJson;
  String contentPlainText;
  final String? templateId;
  final String? documentType;
  String? aiSlug;
  int? qualityScore;
  String? qualityGate;
  bool? aiSourceLive;
  OrganizationDocumentLocale localeSettings;
  final String ownerId;
  final String businessId;
  final String? branchId;
  final String createdBy;
  final DateTime createdAtUtc;
  DateTime updatedAtUtc;
  DateTime? approvedAtUtc;
  String? editingBy;
  DateTime? editingSinceUtc;
  final List tags;
  String version;
  int revisionNumber;
  DocumentWorkflowStatus documentStatus;
  DocumentClassification classification;
  String priority;
  int retentionDays;
  DateTime? reviewDate;
  DateTime? expiryDate;
  bool isStarred;
  bool isPinned;
  bool isDeleted;
  DateTime? deletedAtUtc;
  final List versions;
  final List shares;
  final List comments;
  final List tasks;
  EnterpriseDocument({
    required this.id,
    String? documentNumber,
    this.supersededByDocumentId,
    List<Map<String, dynamic>>? transmittals,
    required this.title,
    required this.category,
    this.description = '',
    String? contentDeltaJson,
    String? contentPlainText,
    String? content,
    this.templateId,
    this.documentType,
    this.aiSlug,
    this.qualityScore,
    this.qualityGate,
    this.aiSourceLive,
    this.localeSettings = const OrganizationDocumentLocale(),
    required this.ownerId,
    required this.businessId,
    this.branchId,
    required this.createdBy,
    DateTime? createdAtUtc,
    DateTime? createdAt,
    DateTime? updatedAtUtc,
    DateTime? updatedAt,
    this.approvedAtUtc,
    this.editingBy,
    this.editingSinceUtc,
    List? tags,
    this.version = 'v1.0',
    this.revisionNumber = 1,
    this.documentStatus = DocumentWorkflowStatus.draft,
    this.classification = DocumentClassification.internal,
    this.priority = 'Normal',
    this.retentionDays = 1825,
    this.reviewDate,
    this.expiryDate,
    this.isStarred = false,
    this.isPinned = false,
    this.isDeleted = false,
    DateTime? deletedAtUtc,
    DateTime? deletedAt,
    List? versions,
    List? shares,
    List? comments,
    List? tasks,
  }) : contentPlainText =
           (contentPlainText ??
                   content ??
                   (contentDeltaJson != null
                       ? DocumentMigrationEngine.deltaJsonToPlainText(
                           contentDeltaJson,
                         )
                       : ''))
               .trim(),
       contentDeltaJson =
           (contentDeltaJson != null && contentDeltaJson.trim().isNotEmpty)
           ? contentDeltaJson
           : DocumentMigrationEngine.plainTextToDeltaJson(
               contentPlainText ?? content ?? '',
             ),
       createdAtUtc = (createdAtUtc ?? createdAt ?? DateTime.now()).toUtc(),
       updatedAtUtc = (updatedAtUtc ?? updatedAt ?? DateTime.now()).toUtc(),
       deletedAtUtc = (deletedAtUtc ?? deletedAt)?.toUtc(),
       documentNumber =
           (documentNumber != null && documentNumber.trim().isNotEmpty)
           ? documentNumber.trim()
           : 'DOC-${DateTime.now().toUtc().year}-${id.hashCode.abs().toString().padLeft(4, '0').substring(0, 4)}',
       transmittals = transmittals ?? <Map<String, dynamic>>[],
       tags = tags ?? [],
       versions = versions ?? [],
       shares = shares ?? [],
       comments = comments ?? [],
       tasks = tasks ?? [];
  String get content => contentPlainText;
  set content(String value) {
    contentPlainText = value.trim();
    contentDeltaJson = DocumentMigrationEngine.plainTextToDeltaJson(
      contentPlainText,
    );
  }

  DateTime get createdAt => createdAtUtc.toLocal();
  DateTime get updatedAt => updatedAtUtc.toLocal();
  set updatedAt(DateTime dt) => updatedAtUtc = dt.toUtc();
  bool isLockedByOther(
    String currentUserId, {
    Duration lockTimeout = const Duration(minutes: 15),
  }) {
    if (editingBy == null || editingBy!.isEmpty || editingBy == currentUserId) {
      return false;
    }
    if (editingSinceUtc == null) return false;
    return DateTime.now().toUtc().difference(editingSinceUtc!) < lockTimeout;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'documentNumber': documentNumber,
    'supersededByDocumentId': supersededByDocumentId,
    'transmittals': transmittals,
    'title': title,
    'category': category,
    'description': description,
    'contentDeltaJson': contentDeltaJson,
    'contentPlainText': contentPlainText,
    'content': contentPlainText,
    'templateId': templateId,
    'documentType': documentType ?? category,
    'aiSlug': aiSlug,
    'qualityScore': qualityScore,
    'qualityGate': qualityGate,
    'aiSourceLive': aiSourceLive,
    'localeSettings': localeSettings.toJson(),
    'ownerId': ownerId,
    'businessId': businessId,
    'branchId': branchId,
    'createdBy': createdBy,
    'createdAtUtc': createdAtUtc.toIso8601String(),
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
    'approvedAtUtc': approvedAtUtc?.toIso8601String(),
    'editingBy': editingBy,
    'editingSinceUtc': editingSinceUtc?.toIso8601String(),
    'tags': tags,
    'version': version,
    'revisionNumber': revisionNumber,
    'documentStatus': documentStatus.name,
    'classification': classification.name,
    'priority': priority,
    'retentionDays': retentionDays,
    'reviewDate': reviewDate?.toIso8601String(),
    'expiryDate': expiryDate?.toIso8601String(),
    'isStarred': isStarred,
    'isPinned': isPinned,
    'isDeleted': isDeleted,
    'deletedAtUtc': deletedAtUtc?.toIso8601String(),
    'versions': versions.map((v) => v.toJson()).toList(),
    'shares': shares.map((s) => s.toJson()).toList(),
    'comments': comments.map((c) => c.toJson()).toList(),
    'tasks': tasks.map((t) => t.toJson()).toList(),
  };
  factory EnterpriseDocument.fromJson(Map<String, dynamic> map) {
    final legacyContent = (map['contentPlainText'] ?? map['content'] ?? '')
        .toString();
    final rawDelta = map['contentDeltaJson']?.toString();
    final migratedDelta = (rawDelta != null && rawDelta.trim().isNotEmpty)
        ? rawDelta
        : DocumentMigrationEngine.plainTextToDeltaJson(legacyContent);
    final migratedPlain = legacyContent.isNotEmpty
        ? legacyContent
        : DocumentMigrationEngine.deltaJsonToPlainText(migratedDelta);
    return EnterpriseDocument(
      id: (map['id'] ?? '').toString(),
      documentNumber: map['documentNumber']?.toString(),
      supersededByDocumentId: map['supersededByDocumentId']?.toString(),
      transmittals: (map['transmittals'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      title: (map['title'] ?? '').toString(),
      category: (map['category'] ?? 'Operations').toString(),
      description: (map['description'] ?? '').toString(),
      contentDeltaJson: migratedDelta,
      contentPlainText: migratedPlain,
      templateId: map['templateId']?.toString(),
      documentType: map['documentType']?.toString(),
      aiSlug: map['aiSlug']?.toString(),
      qualityScore: int.tryParse((map['qualityScore'] ?? '').toString()),
      qualityGate: map['qualityGate']?.toString(),
      aiSourceLive: map['aiSourceLive'] is bool
          ? map['aiSourceLive'] as bool
          : null,
      localeSettings: map['localeSettings'] is Map
          ? OrganizationDocumentLocale.fromJson(
              Map<String, dynamic>.from(map['localeSettings'] as Map),
            )
          : const OrganizationDocumentLocale(),
      ownerId: (map['ownerId'] ?? '').toString(),
      businessId: (map['businessId'] ?? '').toString(),
      branchId: map['branchId']?.toString(),
      createdBy: (map['createdBy'] ?? '').toString(),
      createdAtUtc:
          (DateTime.tryParse(
                    (map['createdAtUtc'] ?? map['createdAt'] ?? '').toString(),
                  ) ??
                  DateTime.now())
              .toUtc(),
      updatedAtUtc:
          (DateTime.tryParse(
                    (map['updatedAtUtc'] ?? map['updatedAt'] ?? '').toString(),
                  ) ??
                  DateTime.now())
              .toUtc(),
      approvedAtUtc: map['approvedAtUtc'] != null
          ? DateTime.tryParse(map['approvedAtUtc'].toString())?.toUtc()
          : null,
      editingBy: map['editingBy']?.toString(),
      editingSinceUtc: map['editingSinceUtc'] != null
          ? DateTime.tryParse(map['editingSinceUtc'].toString())?.toUtc()
          : null,
      tags: (map['tags'] as List? ?? []).map((e) => e.toString()).toList(),
      version: (map['version'] ?? 'v1.0').toString(),
      revisionNumber:
          int.tryParse((map['revisionNumber'] ?? '1').toString()) ?? 1,
      documentStatus: DocumentWorkflowStatus.fromName(
        (map['documentStatus'] ?? 'draft').toString(),
      ),
      classification: DocumentClassification.fromName(
        (map['classification'] ?? 'internal').toString(),
      ),
      priority: (map['priority'] ?? 'Normal').toString(),
      retentionDays:
          int.tryParse((map['retentionDays'] ?? '1825').toString()) ?? 1825,
      reviewDate: map['reviewDate'] != null
          ? DateTime.tryParse(map['reviewDate'].toString())
          : null,
      expiryDate: map['expiryDate'] != null
          ? DateTime.tryParse(map['expiryDate'].toString())
          : null,
      isStarred: map['isStarred'] == true,
      isPinned: map['isPinned'] == true,
      isDeleted: map['isDeleted'] == true,
      deletedAtUtc: (map['deletedAtUtc'] ?? map['deletedAt']) != null
          ? DateTime.tryParse(
              (map['deletedAtUtc'] ?? map['deletedAt']).toString(),
            )?.toUtc()
          : null,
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
}
