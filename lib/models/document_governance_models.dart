import 'dart:convert';
import 'dart:typed_data';

/// Pure-Dart RFC 6234 SHA-256 implementation (zero external package dependency).
class GovernanceSha256 {
  static const List<int> _k = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static int _rotr(int x, int n) => ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

  static String hexDigest(String input) {
    final msg = utf8.encode(input);
    final bitLen = msg.length * 8;
    final padLen = ((msg.length + 8) ~/ 64 + 1) * 64;
    final padded = Uint8List(padLen);
    padded.setAll(0, msg);
    padded[msg.length] = 0x80;
    final bd = ByteData.sublistView(padded);
    bd.setUint64(padLen - 8, bitLen, Endian.big);

    int h0 = 0x6a09e667;
    int h1 = 0xbb67ae85;
    int h2 = 0x3c6ef372;
    int h3 = 0xa54ff53a;
    int h4 = 0x510e527f;
    int h5 = 0x9b05688c;
    int h6 = 0x1f83d9ab;
    int h7 = 0x5be0cd19;

    final w = Uint32List(64);
    for (int offset = 0; offset < padLen; offset += 64) {
      for (int i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4, Endian.big);
      }
      for (int i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      int a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
      for (int i = 0; i < 64; i++) {
        final sigma1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e) & g);
        final temp1 = (h + sigma1 + ch + _k[i] + w[i]) & 0xffffffff;
        final sigma0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (sigma0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    return [h0, h1, h2, h3, h4, h5, h6, h7]
        .map((v) => v.toRadixString(16).padLeft(8, '0'))
        .join();
  }
}

enum WorkflowRole {
  initiator,
  reviewer,
  approver,
  administrator,
}

class DocumentWorkflow {
  final String id;
  final String documentId;
  final String workflowType; // e.g. 'approval', 'compliance_review', 'contract_signoff'
  final String status; // draft, submitted, in_review, approved, rejected, archived
  final String? submittedBy;
  final DateTime? submittedAt;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? approvedBy;
  final DateTime? approvedAt;
  final String? rejectedBy;
  final DateTime? rejectedAt;
  final String comments;

  const DocumentWorkflow({
    required this.id,
    required this.documentId,
    this.workflowType = 'approval',
    this.status = 'draft',
    this.submittedBy,
    this.submittedAt,
    this.reviewedBy,
    this.reviewedAt,
    this.approvedBy,
    this.approvedAt,
    this.rejectedBy,
    this.rejectedAt,
    this.comments = '',
  });

  DocumentWorkflow copyWith({
    String? workflowType,
    String? status,
    String? submittedBy,
    DateTime? submittedAt,
    String? reviewedBy,
    DateTime? reviewedAt,
    String? approvedBy,
    DateTime? approvedAt,
    String? rejectedBy,
    DateTime? rejectedAt,
    String? comments,
  }) {
    return DocumentWorkflow(
      id: id,
      documentId: documentId,
      workflowType: workflowType ?? this.workflowType,
      status: status ?? this.status,
      submittedBy: submittedBy ?? this.submittedBy,
      submittedAt: submittedAt ?? this.submittedAt,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      approvedBy: approvedBy ?? this.approvedBy,
      approvedAt: approvedAt ?? this.approvedAt,
      rejectedBy: rejectedBy ?? this.rejectedBy,
      rejectedAt: rejectedAt ?? this.rejectedAt,
      comments: comments ?? this.comments,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'documentId': documentId,
        'workflowType': workflowType,
        'status': status,
        'submittedBy': submittedBy,
        'submittedAt': submittedAt?.toIso8601String(),
        'reviewedBy': reviewedBy,
        'reviewedAt': reviewedAt?.toIso8601String(),
        'approvedBy': approvedBy,
        'approvedAt': approvedAt?.toIso8601String(),
        'rejectedBy': rejectedBy,
        'rejectedAt': rejectedAt?.toIso8601String(),
        'comments': comments,
      };

  factory DocumentWorkflow.fromMap(Map<String, dynamic> m) => DocumentWorkflow(
        id: (m['id'] as String?) ?? '',
        documentId: (m['documentId'] as String?) ?? '',
        workflowType: (m['workflowType'] as String?) ?? 'approval',
        status: (m['status'] as String?) ?? 'draft',
        submittedBy: m['submittedBy'] as String?,
        submittedAt: m['submittedAt'] != null
            ? DateTime.tryParse(m['submittedAt'] as String)
            : null,
        reviewedBy: m['reviewedBy'] as String?,
        reviewedAt: m['reviewedAt'] != null
            ? DateTime.tryParse(m['reviewedAt'] as String)
            : null,
        approvedBy: m['approvedBy'] as String?,
        approvedAt: m['approvedAt'] != null
            ? DateTime.tryParse(m['approvedAt'] as String)
            : null,
        rejectedBy: m['rejectedBy'] as String?,
        rejectedAt: m['rejectedAt'] != null
            ? DateTime.tryParse(m['rejectedAt'] as String)
            : null,
        comments: (m['comments'] as String?) ?? '',
      );
}

/// MVP Signature Stamp: Tamper-evident stamp with signer identity, timestamp & SHA-256 hash.
/// Note: Explicitly classified as an MVP Signature Stamp (not a P4 Advanced Electronic Signature).
class DocumentSignature {
  static const String mvpSignatureClassification = 'mvp_signature_stamp';
  static const String mvpLegalDisclaimer =
      'MVP Signature Stamp - Tamper-evident approval record (Advanced Electronic Signature planned for P4).';

  final String id;
  final String documentId;
  final String signerId;
  final String signerName;
  final DateTime signedAt;
  final String signatureHash;
  final String ipAddress;
  final String signatureClassification;

  const DocumentSignature({
    required this.id,
    required this.documentId,
    required this.signerId,
    required this.signerName,
    required this.signedAt,
    required this.signatureHash,
    this.ipAddress = '0.0.0.0',
    this.signatureClassification = mvpSignatureClassification,
  });

  static String computeStampHash({
    required String documentId,
    required String signerId,
    required String signerName,
    required DateTime signedAt,
    required String contentSnapshot,
  }) {
    final payload =
        '$documentId|$signerId|$signerName|${signedAt.toUtc().toIso8601String()}|$contentSnapshot';
    return 'SIG-${GovernanceSha256.hexDigest(payload).substring(0, 24)}';
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'documentId': documentId,
        'signerId': signerId,
        'signerName': signerName,
        'signedAt': signedAt.toIso8601String(),
        'signatureHash': signatureHash,
        'ipAddress': ipAddress,
        'signatureClassification': signatureClassification,
      };

  factory DocumentSignature.fromMap(Map<String, dynamic> m) =>
      DocumentSignature(
        id: (m['id'] as String?) ?? '',
        documentId: (m['documentId'] as String?) ?? '',
        signerId: (m['signerId'] as String?) ?? '',
        signerName: (m['signerName'] as String?) ?? '',
        signedAt: m['signedAt'] != null
            ? (DateTime.tryParse(m['signedAt'] as String) ?? DateTime.now())
            : DateTime.now(),
        signatureHash: (m['signatureHash'] as String?) ?? '',
        ipAddress: (m['ipAddress'] as String?) ?? '0.0.0.0',
        signatureClassification:
            (m['signatureClassification'] as String?) ?? mvpSignatureClassification,
      );
}

class RetentionPolicy {
  final String id;
  final String name;
  final String jurisdiction;
  final int retentionYears;
  final bool preventDeletion;
  final bool autoArchive;
  final bool legalHoldEnabled;

  const RetentionPolicy({
    required this.id,
    required this.name,
    this.jurisdiction = 'GLOBAL',
    required this.retentionYears,
    this.preventDeletion = true,
    this.autoArchive = false,
    this.legalHoldEnabled = false,
  });

  // Backward-compatible default getters delegating to configurable RetentionPolicyTemplate
  static RetentionPolicy get taxDocuments => RetentionPolicyTemplate.tax();
  static RetentionPolicy get hrRecords => RetentionPolicyTemplate.hr();
  static RetentionPolicy get contracts => RetentionPolicyTemplate.contracts();

  DateTime retentionExpiryFrom(DateTime createdAt) => DateTime(
        createdAt.year + retentionYears,
        createdAt.month,
        createdAt.day,
        createdAt.hour,
        createdAt.minute,
        createdAt.second,
      );

  bool isLockedAt(DateTime createdAt, {DateTime? now}) {
    if (legalHoldEnabled) return true;
    if (!preventDeletion) return false;
    final ref = now ?? DateTime.now();
    return ref.isBefore(retentionExpiryFrom(createdAt));
  }

  RetentionPolicy copyWith({
    String? name,
    String? jurisdiction,
    int? retentionYears,
    bool? preventDeletion,
    bool? autoArchive,
    bool? legalHoldEnabled,
  }) {
    return RetentionPolicy(
      id: id,
      name: name ?? this.name,
      jurisdiction: jurisdiction ?? this.jurisdiction,
      retentionYears: retentionYears ?? this.retentionYears,
      preventDeletion: preventDeletion ?? this.preventDeletion,
      autoArchive: autoArchive ?? this.autoArchive,
      legalHoldEnabled: legalHoldEnabled ?? this.legalHoldEnabled,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'jurisdiction': jurisdiction,
        'retentionYears': retentionYears,
        'preventDeletion': preventDeletion,
        'autoArchive': autoArchive,
        'legalHoldEnabled': legalHoldEnabled,
      };

  factory RetentionPolicy.fromMap(Map<String, dynamic> m) => RetentionPolicy(
        id: (m['id'] as String?) ?? '',
        name: (m['name'] as String?) ?? 'Standard Retention',
        jurisdiction: (m['jurisdiction'] as String?) ?? 'GLOBAL',
        retentionYears: (m['retentionYears'] as num?)?.toInt() ?? 1,
        preventDeletion: (m['preventDeletion'] as bool?) ?? true,
        autoArchive: (m['autoArchive'] as bool?) ?? false,
        legalHoldEnabled: (m['legalHoldEnabled'] as bool?) ?? false,
      );
}

/// Jurisdiction-aware retention policy resolver driven by platform_config.
class RetentionPolicyTemplate {
  static final Map<String, Map<String, int>> _defaultJurisdictionYears = {
    'GLOBAL': {'tax': 7, 'hr': 10, 'contracts': 6},
    'QA': {'tax': 10, 'hr': 10, 'contracts': 10}, // Qatar Commercial / Tax record rules
    'UG': {'tax': 5, 'hr': 7, 'contracts': 6},   // Uganda Tax Procedures Code / Employment
    'US': {'tax': 7, 'hr': 7, 'contracts': 6},
    'UK': {'tax': 6, 'hr': 6, 'contracts': 6},
    'EU': {'tax': 10, 'hr': 5, 'contracts': 6},
  };

  static Map<String, Map<String, int>> _activeJurisdictionYears = {
    for (final e in _defaultJurisdictionYears.entries)
      e.key: Map<String, int>.from(e.value),
  };

  static void applyPlatformRetentionConfig(Map<String, dynamic> config) {
    final raw = config['jurisdictions'];
    if (raw is Map) {
      raw.forEach((jurKey, rules) {
        if (rules is Map) {
          final j = jurKey.toString().trim().toUpperCase();
          final existing = Map<String, int>.from(
            _activeJurisdictionYears[j] ?? _defaultJurisdictionYears['GLOBAL']!,
          );
          rules.forEach((cat, yrs) {
            if (yrs is num) {
              existing[cat.toString().trim().toLowerCase()] = yrs.toInt();
            }
          });
          _activeJurisdictionYears[j] = existing;
        }
      });
    }
  }

  static void resetToDefaults() {
    _activeJurisdictionYears = {
      for (final e in _defaultJurisdictionYears.entries)
        e.key: Map<String, int>.from(e.value),
    };
  }

  static int _yearsFor(String jurisdiction, String category, int fallback) {
    final j = jurisdiction.trim().toUpperCase();
    final map =
        _activeJurisdictionYears[j] ?? _activeJurisdictionYears['GLOBAL']!;
    return map[category] ?? fallback;
  }

  static RetentionPolicy tax({String jurisdiction = 'GLOBAL'}) {
    final j = jurisdiction.trim().toUpperCase();
    final years = _yearsFor(j, 'tax', 7);
    return RetentionPolicy(
      id: 'ret_tax${j.toLowerCase()}_${years}y',
      name: 'Tax Documents ($j)',
      jurisdiction: j,
      retentionYears: years,
      preventDeletion: true,
      autoArchive: true,
    );
  }

  static RetentionPolicy hr({String jurisdiction = 'GLOBAL'}) {
    final j = jurisdiction.trim().toUpperCase();
    final years = _yearsFor(j, 'hr', 10);
    return RetentionPolicy(
      id: 'ret_hr${j.toLowerCase()}_${years}y',
      name: 'HR Records ($j)',
      jurisdiction: j,
      retentionYears: years,
      preventDeletion: true,
      autoArchive: true,
    );
  }

  static RetentionPolicy contracts({String jurisdiction = 'GLOBAL'}) {
    final j = jurisdiction.trim().toUpperCase();
    final years = _yearsFor(j, 'contracts', 6);
    return RetentionPolicy(
      id: 'ret_contracts${j.toLowerCase()}_${years}y',
      name: 'Contracts ($j)',
      jurisdiction: j,
      retentionYears: years,
      preventDeletion: true,
      autoArchive: false,
    );
  }
}

/// Immutable version snapshot of a vault document.
class DocumentVersion {
  final String id;
  final String documentId;
  final int versionNumber;
  final String title;
  final String extractedText;
  final String createdBy;
  final DateTime createdAt;
  final String changeSummary;
  final String contentHash;

  DocumentVersion({
    required this.id,
    required this.documentId,
    required this.versionNumber,
    required this.title,
    required this.extractedText,
    required this.createdBy,
    DateTime? createdAt,
    this.changeSummary = '',
    String? contentHash,
  })  : createdAt = createdAt ?? DateTime.now(),
        contentHash = contentHash ??
            GovernanceSha256.hexDigest('$documentId|$versionNumber|$title|$extractedText');

  Map<String, dynamic> toMap() => {
        'id': id,
        'documentId': documentId,
        'versionNumber': versionNumber,
        'title': title,
        'extractedText': extractedText,
        'createdBy': createdBy,
        'createdAt': createdAt.toIso8601String(),
        'changeSummary': changeSummary,
        'contentHash': contentHash,
      };

  factory DocumentVersion.fromMap(Map<String, dynamic> m) => DocumentVersion(
        id: (m['id'] as String?) ?? '',
        documentId: (m['documentId'] as String?) ?? '',
        versionNumber: (m['versionNumber'] as num?)?.toInt() ?? 1,
        title: (m['title'] as String?) ?? '',
        extractedText: (m['extractedText'] as String?) ?? '',
        createdBy: (m['createdBy'] as String?) ?? 'system',
        createdAt: m['createdAt'] != null
            ? DateTime.tryParse(m['createdAt'] as String)
            : null,
        changeSummary: (m['changeSummary'] as String?) ?? '',
        contentHash: m['contentHash'] as String?,
      );
}

/// Append-only hash-chained AuditEntry.
class AuditEntry {
  static const String genesisHash =
      '0000000000000000000000000000000000000000000000000000000000000000';

  final String id;
  final String entityId;
  final String entityType; // 'document', 'workflow', 'retention_policy', 'signature', 'version'
  final String action;
  final String performedBy;
  final DateTime timestamp;
  final Map<String, dynamic> metadata;
  final String previousHash;
  final String entryHash;

  AuditEntry({
    required this.id,
    required this.entityId,
    required this.entityType,
    required this.action,
    required this.performedBy,
    DateTime? timestamp,
    Map<String, dynamic>? metadata,
    this.previousHash = genesisHash,
    String? entryHash,
  })  : timestamp = timestamp ?? DateTime.now(),
        metadata = Map.unmodifiable(metadata ?? const {}),
        entryHash = entryHash ??
            computeHash(
              previousHash: previousHash,
              id: id,
              entityId: entityId,
              entityType: entityType,
              action: action,
              performedBy: performedBy,
              timestamp: timestamp ?? DateTime.now(),
              metadata: metadata ?? const {},
            );

  static String computeHash({
    required String previousHash,
    required String id,
    required String entityId,
    required String entityType,
    required String action,
    required String performedBy,
    required DateTime timestamp,
    required Map<String, dynamic> metadata,
  }) {
    final sortedKeys = metadata.keys.toList()..sort();
    final canonicalMeta = {for (final k in sortedKeys) k: metadata[k]};
    final canonicalPayload =
        '$previousHash|$id|$entityId|$entityType|$action|$performedBy|${timestamp.toUtc().toIso8601String()}|${jsonEncode(canonicalMeta)}';
    return GovernanceSha256.hexDigest(canonicalPayload);
  }

  bool hasValidHash() {
    final expected = computeHash(
      previousHash: previousHash,
      id: id,
      entityId: entityId,
      entityType: entityType,
      action: action,
      performedBy: performedBy,
      timestamp: timestamp,
      metadata: metadata,
    );
    return entryHash == expected;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'entityId': entityId,
        'entityType': entityType,
        'action': action,
        'performedBy': performedBy,
        'timestamp': timestamp.toIso8601String(),
        'metadata': Map<String, dynamic>.from(metadata),
        'previousHash': previousHash,
        'entryHash': entryHash,
      };

  factory AuditEntry.fromMap(Map<String, dynamic> m) {
    final ts = m['timestamp'] != null
        ? (DateTime.tryParse(m['timestamp'] as String) ?? DateTime.now())
        : DateTime.now();
    final meta = m['metadata'] is Map
        ? Map<String, dynamic>.from(m['metadata'] as Map)
        : const <String, dynamic>{};
    return AuditEntry(
      id: (m['id'] as String?) ?? '',
      entityId: (m['entityId'] as String?) ?? '',
      entityType: (m['entityType'] as String?) ?? 'document',
      action: (m['action'] as String?) ?? 'DocumentViewed',
      performedBy: (m['performedBy'] as String?) ?? 'system',
      timestamp: ts,
      metadata: meta,
      previousHash: (m['previousHash'] as String?) ?? genesisHash,
      entryHash: m['entryHash'] as String?,
    );
  }
}
