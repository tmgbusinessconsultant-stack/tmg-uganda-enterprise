import 'dart:convert';
import 'package:hive/hive.dart';
import '../../models/auth_session_context.dart';
import '../../models/document_governance_models.dart';
import 'tenant_governance_repository.dart';

class SyncQueueEntry {
  final String id;
  final String tenantId;
  final String entityType; // 'document_version', 'workflow', 'comment', 'share_grant'
  final String entityId;
  final int baseVersion;
  final int localVersion;
  final String status; // 'pending', 'synced', 'conflict'
  final String queuedBy;
  final DateTime queuedAt;
  final Map<String, dynamic> payload;

  const SyncQueueEntry({
    required this.id,
    required this.tenantId,
    required this.entityType,
    required this.entityId,
    this.baseVersion = 0,
    this.localVersion = 1,
    this.status = 'pending',
    required this.queuedBy,
    required this.queuedAt,
    this.payload = const {},
  });

  SyncQueueEntry copyWith({String? status}) => SyncQueueEntry(
        id: id,
        tenantId: tenantId,
        entityType: entityType,
        entityId: entityId,
        baseVersion: baseVersion,
        localVersion: localVersion,
        status: status ?? this.status,
        queuedBy: queuedBy,
        queuedAt: queuedAt,
        payload: payload,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'tenantId': tenantId,
        'entityType': entityType,
        'entityId': entityId,
        'baseVersion': baseVersion,
        'localVersion': localVersion,
        'status': status,
        'queuedBy': queuedBy,
        'queuedAt': queuedAt.toIso8601String(),
        'payload': payload,
      };

  factory SyncQueueEntry.fromMap(Map<String, dynamic> m) => SyncQueueEntry(
        id: (m['id'] as String?) ?? '',
        tenantId: (m['tenantId'] as String?) ?? '',
        entityType: (m['entityType'] as String?) ?? 'document_version',
        entityId: (m['entityId'] as String?) ?? '',
        baseVersion: (m['baseVersion'] as num?)?.toInt() ?? 0,
        localVersion: (m['localVersion'] as num?)?.toInt() ?? 1,
        status: (m['status'] as String?) ?? 'pending',
        queuedBy: (m['queuedBy'] as String?) ?? '',
        queuedAt: DateTime.tryParse((m['queuedAt'] as String?) ?? '') ??
            DateTime.now(),
        payload: m['payload'] is Map
            ? Map<String, dynamic>.from(m['payload'] as Map)
            : const {},
      );
}

class VersionConflictRecord {
  final String id;
  final String tenantId;
  final String documentId;
  final int baseVersion;
  final DocumentVersion localBranchVersion;
  final DocumentVersion remoteHeadVersion;
  final String status; // 'conflict_detected', 'resolved'
  final String? resolutionStrategy; // 'keep_local_as_next', 'accept_remote', 'merged'
  final DateTime detectedAt;

  const VersionConflictRecord({
    required this.id,
    required this.tenantId,
    required this.documentId,
    required this.baseVersion,
    required this.localBranchVersion,
    required this.remoteHeadVersion,
    this.status = 'conflict_detected',
    this.resolutionStrategy,
    required this.detectedAt,
  });

  VersionConflictRecord copyWith({
    String? status,
    String? resolutionStrategy,
  }) =>
      VersionConflictRecord(
        id: id,
        tenantId: tenantId,
        documentId: documentId,
        baseVersion: baseVersion,
        localBranchVersion: localBranchVersion,
        remoteHeadVersion: remoteHeadVersion,
        status: status ?? this.status,
        resolutionStrategy: resolutionStrategy ?? this.resolutionStrategy,
        detectedAt: detectedAt,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'tenantId': tenantId,
        'documentId': documentId,
        'baseVersion': baseVersion,
        'localBranchVersion': localBranchVersion.toMap(),
        'remoteHeadVersion': remoteHeadVersion.toMap(),
        'status': status,
        'resolutionStrategy': resolutionStrategy,
        'detectedAt': detectedAt.toIso8601String(),
      };

  factory VersionConflictRecord.fromMap(Map<String, dynamic> m) =>
      VersionConflictRecord(
        id: (m['id'] as String?) ?? '',
        tenantId: (m['tenantId'] as String?) ?? '',
        documentId: (m['documentId'] as String?) ?? '',
        baseVersion: (m['baseVersion'] as num?)?.toInt() ?? 0,
        localBranchVersion: DocumentVersion.fromMap(
          Map<String, dynamic>.from(m['localBranchVersion'] as Map),
        ),
        remoteHeadVersion: DocumentVersion.fromMap(
          Map<String, dynamic>.from(m['remoteHeadVersion'] as Map),
        ),
        status: (m['status'] as String?) ?? 'conflict_detected',
        resolutionStrategy: m['resolutionStrategy'] as String?,
        detectedAt: DateTime.tryParse((m['detectedAt'] as String?) ?? '') ??
            DateTime.now(),
      );
}

class SyncBatchOutcome {
  final int syncedCount;
  final int conflictCount;
  final List<VersionConflictRecord> detectedConflicts;

  const SyncBatchOutcome({
    required this.syncedCount,
    required this.conflictCount,
    required this.detectedConflicts,
  });
}

/// Manages Hive-persisted offline sync queues and optimistic version merge conflict detection.
class OfflineSyncConflictService {
  static const String defaultSyncBoxName = 'tmg_offline_sync_p6_box';

  final String hiveBoxName;
  final Map<String, List<SyncQueueEntry>> _queueByTenant = {};
  final Map<String, List<VersionConflictRecord>> _conflictsByTenant = {};

  OfflineSyncConflictService({this.hiveBoxName = defaultSyncBoxName});

  Future<void> rehydrate() async {
    final box = await Hive.openBox<String>(hiveBoxName);
    _queueByTenant.clear();
    _conflictsByTenant.clear();

    for (final key in box.keys) {
      final tenantId = key.toString();
      final raw = box.get(tenantId);
      if (raw == null || raw.isEmpty) continue;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;

      final q = (decoded['queue'] as List? ?? const [])
          .map((e) => SyncQueueEntry.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (q.isNotEmpty) _queueByTenant[tenantId] = q;

      final c = (decoded['conflicts'] as List? ?? const [])
          .map((e) => VersionConflictRecord.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (c.isNotEmpty) _conflictsByTenant[tenantId] = c;
    }
  }

  Future<void> _persist(String tenantId) async {
    final box = await Hive.openBox<String>(hiveBoxName);
    final payload = {
      'tenantId': tenantId,
      'queue': (_queueByTenant[tenantId] ?? const []).map((e) => e.toMap()).toList(),
      'conflicts': (_conflictsByTenant[tenantId] ?? const []).map((c) => c.toMap()).toList(),
    };
    await box.put(tenantId, jsonEncode(payload));
  }

  List<SyncQueueEntry> pendingEntriesForSession(AuthSessionContext session) =>
      List.unmodifiable(
        (_queueByTenant[session.tenantId] ?? const [])
            .where((e) => e.status == 'pending'),
      );

  List<VersionConflictRecord> unresolvedConflictsForSession(AuthSessionContext session) =>
      List.unmodifiable(
        (_conflictsByTenant[session.tenantId] ?? const [])
            .where((c) => c.status == 'conflict_detected'),
      );

  /// Enqueues an offline mutation (create, edit, approval, comment) into Hive storage.
  Future<SyncQueueEntry> enqueueOfflineMutation({
    required AuthSessionContext session,
    required String entityType,
    required String entityId,
    int baseVersion = 0,
    int localVersion = 1,
    Map<String, dynamic> payload = const {},
  }) async {
    final list = _queueByTenant.putIfAbsent(session.tenantId, () => <SyncQueueEntry>[]);
    final now = DateTime.now();
    final entry = SyncQueueEntry(
      id: 'syn_${now.microsecondsSinceEpoch}_${list.length}',
      tenantId: session.tenantId,
      entityType: entityType,
      entityId: entityId,
      baseVersion: baseVersion,
      localVersion: localVersion,
      status: 'pending',
      queuedBy: session.uid,
      queuedAt: now,
      payload: payload,
    );
    list.add(entry);
    await _persist(session.tenantId);
    return entry;
  }

  /// Flushes pending offline operations and detects optimistic version merge conflicts
  /// (Option A: Document Version Merge instead of destructive Last-Write-Wins).
  Future<SyncBatchOutcome> flushQueueWithConflictCheck({
    required AuthSessionContext session,
    required Map<String, DocumentVersion> serverHeadVersionsByDocId,
    required TenantGovernanceRepository governanceRepo,
  }) async {
    final list = _queueByTenant[session.tenantId] ?? <SyncQueueEntry>[];
    final conflicts =
        _conflictsByTenant.putIfAbsent(session.tenantId, () => <VersionConflictRecord>[]);
    int synced = 0;
    final newlyDetected = <VersionConflictRecord>[];

    for (int i = 0; i < list.length; i++) {
      final entry = list[i];
      if (entry.status != 'pending') continue;
      if (entry.entityType == 'document_version') {
        final serverHead = serverHeadVersionsByDocId[entry.entityId];
        if (serverHead != null &&
            serverHead.versionNumber > entry.baseVersion &&
            serverHead.versionNumber >= entry.localVersion) {
          // Concurrent offline edit detected! Create VersionConflictRecord instead of overwriting.
          final localVer = DocumentVersion(
            id: 'ver_local_${entry.id}',
            documentId: entry.entityId,
            versionNumber: entry.localVersion,
            title: (entry.payload['title'] as String?) ?? serverHead.title,
            extractedText: (entry.payload['extractedText'] as String?) ?? '',
            createdBy: entry.queuedBy,
            changeSummary:
                (entry.payload['changeSummary'] as String?) ?? 'Offline branch edit',
          );
          final conflict = VersionConflictRecord(
            id: 'cnf_${DateTime.now().microsecondsSinceEpoch}_${conflicts.length}',
            tenantId: session.tenantId,
            documentId: entry.entityId,
            baseVersion: entry.baseVersion,
            localBranchVersion: localVer,
            remoteHeadVersion: serverHead,
            detectedAt: DateTime.now(),
          );
          conflicts.add(conflict);
          newlyDetected.add(conflict);
          list[i] = entry.copyWith(status: 'conflict');
          governanceRepo.appendOperationalAudit(
            session: session,
            entityId: entry.entityId,
            entityType: 'sync_conflict',
            action: 'VersionConflictDetected',
            metadata: {
              'conflictId': conflict.id,
              'baseVersion': entry.baseVersion,
              'localVersion': entry.localVersion,
              'remoteHeadVersion': serverHead.versionNumber,
            },
          );
          continue;
        }
      }
      list[i] = entry.copyWith(status: 'synced');
      synced++;
    }
    await _persist(session.tenantId);
    return SyncBatchOutcome(
      syncedCount: synced,
      conflictCount: newlyDetected.length,
      detectedConflicts: newlyDetected,
    );
  }

  /// Resolves an unresolved VersionConflictRecord and logs VersionConflictResolved to the audit chain.
  Future<VersionConflictRecord?> resolveConflict({
    required AuthSessionContext session,
    required String conflictId,
    required String resolutionStrategy, // 'keep_local_as_next', 'accept_remote', 'merged'
    required TenantGovernanceRepository governanceRepo,
  }) async {
    final list = _conflictsByTenant[session.tenantId] ?? [];
    final idx = list.indexWhere((c) => c.id == conflictId);
    if (idx == -1) return null;
    final resolved = list[idx].copyWith(
      status: 'resolved',
      resolutionStrategy: resolutionStrategy,
    );
    list[idx] = resolved;
    governanceRepo.appendOperationalAudit(
      session: session,
      entityId: resolved.documentId,
      entityType: 'sync_conflict',
      action: 'VersionConflictResolved',
      metadata: {
        'conflictId': conflictId,
        'resolutionStrategy': resolutionStrategy,
      },
    );
    await _persist(session.tenantId);
    return resolved;
  }
}
