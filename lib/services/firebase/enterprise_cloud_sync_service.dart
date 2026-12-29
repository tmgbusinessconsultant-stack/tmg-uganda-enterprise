import '../resilience/self_healing_resilience_engine.dart';

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../assets/asset_maintenance_engine.dart';
import '../customers/crm_pipeline_engine.dart';
import '../governance/approval_workflow_engine.dart';
import '../persistence/enterprise_persistence_service.dart';
import '../procurement/procurement_engine.dart';
import '../security/audit_log_service.dart';

class EnterpriseSyncReport {
  final bool syncedToCloud;
  final int recordsPushed;
  final int remainingQueued;
  final String statusMessage;

  const EnterpriseSyncReport({
    required this.syncedToCloud,
    required this.recordsPushed,
    required this.remainingQueued,
    required this.statusMessage,
  });
}

class EnterpriseRealtimeSyncEvent {
  final String businessId;
  final String domain;
  final int mergedCount;
  final DateTime receivedAt;

  const EnterpriseRealtimeSyncEvent({
    required this.businessId,
    required this.domain,
    required this.mergedCount,
    required this.receivedAt,
  });
}

class EnterpriseCloudSyncService {
  static const int maxFirestoreBatchSize = 400;
  static const int realtimeListenerLimit = 250;

  static List<List<T>> chunkItems<T>(
    List<T> items, {
    int chunkSize = maxFirestoreBatchSize,
  }) {
    final safeSize = chunkSize.clamp(1, 500);
    if (items.isEmpty) return const [];
    final chunks = <List<T>>[];
    int start = 0;
    while (start != items.length) {
      final end = (start + safeSize).clamp(0, items.length);
      chunks.add(items.sublist(start, end));
      start = end;
    }
    return chunks;
  }

  static const String queueBoxName = 'enterprise_sync_queue';
  static Box<String>? _queueBox;
  static final Map<String, Map<String, dynamic>> _memoryQueue = {};

  static final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
  _subscriptions = [];
  static String? _listeningBusinessId;
  static int _realtimeMergeEventsCount = 0;

  static final StreamController<EnterpriseRealtimeSyncEvent> _realtimeCtrl =
      StreamController<EnterpriseRealtimeSyncEvent>.broadcast();

  static Stream<EnterpriseRealtimeSyncEvent> get realtimeUpdatesStream =>
      _realtimeCtrl.stream;

  static int get activeListenerCount => _subscriptions.length;
  static String? get listeningBusinessId => _listeningBusinessId;
  static int get realtimeMergeEventsCount => _realtimeMergeEventsCount;

  static bool get isCloudAvailable => Firebase.apps.isNotEmpty;

  static Future<void> initializeQueue() async {
    if (_queueBox == null || !_queueBox!.isOpen) {
      _queueBox = await Hive.openBox<String>(queueBoxName);
    }
    _memoryQueue.clear();
    for (final key in _queueBox!.keys) {
      final raw = _queueBox!.get(key);
      if (raw != null) {
        try {
          _memoryQueue[key.toString()] = Map<String, dynamic>.from(
            jsonDecode(raw) as Map,
          );
        } catch (_) {}
      }
    }
  }

  static Future<void> startRealtimeListeners({
    required String businessId,
    VoidCallback? onMerged,
  }) async {
    if (_listeningBusinessId == businessId && _subscriptions.isNotEmpty) {
      return;
    }
    await stopRealtimeListeners();
    _listeningBusinessId = businessId;

    final user = isCloudAvailable ? FirebaseAuth.instance.currentUser : null;
    if (!isCloudAvailable ||
        businessId.isEmpty ||
        businessId == 'biz_demo_sandbox' ||
        user == null ||
        user.isAnonymous) {
      return;
    }

    final db = FirebaseFirestore.instance;
    final domains = [
      'procurement',
      'assets',
      'maintenance',
      'crm',
      'approvals',
    ];

    for (final domain in domains) {
      final sub = db
          .collection('businesses')
          .doc(businessId)
          .collection('enterprise_$domain')
          .limit(realtimeListenerLimit)
          .snapshots()
          .listen(
            (snap) {
              if (snap.docChanges.isEmpty) return;
              final changedMaps = snap.docChanges
                  .where((c) => c.type != DocumentChangeType.removed)
                  .map((c) => c.doc.data())
                  .whereType<Map<String, dynamic>>()
                  .toList();
              if (changedMaps.isEmpty) return;

              processIncomingRealtimeDomainBatch(
                businessId: businessId,
                domain: domain,
                records: changedMaps,
                onMerged: onMerged,
              );
            },
            onError: (Object e) {
              debugPrint('Enterprise realtime $domain unavailable: $e');
            },
          );
      _subscriptions.add(sub);
    }
  }

  static int processIncomingRealtimeDomainBatch({
    required String businessId,
    required String domain,
    required List<Map<String, dynamic>> records,
    VoidCallback? onMerged,
  }) {
    if (records.isEmpty) return 0;
    final merged = mergeRemoteEnterpriseSnapshot(
      businessId: businessId,
      procurement: domain == 'procurement' ? records : const [],
      assets: domain == 'assets' ? records : const [],
      maintenance: domain == 'maintenance' ? records : const [],
      crm: domain == 'crm' ? records : const [],
      approvals: domain == 'approvals' ? records : const [],
    );

    if (merged > 0) {
      _realtimeMergeEventsCount++;
      _realtimeCtrl.add(
        EnterpriseRealtimeSyncEvent(
          businessId: businessId,
          domain: domain,
          mergedCount: merged,
          receivedAt: DateTime.now(),
        ),
      );
      AuditLogService.record(
        actorRole: 'SYSTEM',
        actorName: 'Realtime Cloud Sync',
        businessId: businessId,
        action: 'ENTERPRISE_REALTIME_MERGED',
        details: 'Auto-merged $merged live $domain record(s) from Firestore.',
      );
      onMerged?.call();
    }
    return merged;
  }

  static Future<void> stopRealtimeListeners() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    _listeningBusinessId = null;
  }

  static void enqueueMutation({
    required String domain,
    required String businessId,
    required String recordId,
    required Map<String, dynamic> payload,
  }) {
    final key = '$businessId::$domain::$recordId';
    final envelope = <String, dynamic>{
      'key': key,
      'domain': domain,
      'businessId': businessId,
      'recordId': recordId,
      'payload': payload,
      'queuedAt': DateTime.now().toIso8601String(),
    };
    _memoryQueue[key] = envelope;
    if (_queueBox != null && _queueBox!.isOpen) {
      _queueBox!.put(key, jsonEncode(envelope));
    }
  }

  static int pendingCountForBusiness(String businessId) =>
      _memoryQueue.values.where((e) => e['businessId'] == businessId).length;

  static Future<EnterpriseSyncReport> pushPendingForBusiness({
    required String businessId,
    required String actorName,
  }) async {
    final items = _memoryQueue.values
        .where((e) => e['businessId'] == businessId)
        .toList();

    if (items.isEmpty) {
      return const EnterpriseSyncReport(
        syncedToCloud: true,
        recordsPushed: 0,
        remainingQueued: 0,
        statusMessage: 'All enterprise records are up to date.',
      );
    }

    if (!isCloudAvailable) {
      return EnterpriseSyncReport(
        syncedToCloud: false,
        recordsPushed: 0,
        remainingQueued: items.length,
        statusMessage:
            'Offline mode: ${items.length} enterprise record(s) safely queued for cloud sync.',
      );
    }

    String? lastError;
    final batchIdemKey = 'queue_flush_${items.map((e) => e['key']).join(',')}';
    final healResult = await SelfHealingResilienceEngine.executeRecovery(
      businessId: businessId,
      incidentKey: 'enterprise_offline_queue_flush',
      action: SelfHealingActionType.queueRecovery,
      idempotencyKey: batchIdemKey,
      recoveryOperation: () async {
        try {
          final db = FirebaseFirestore.instance;
          for (final chunk in chunkItems(items)) {
            final batch = db.batch();
            for (final item in chunk) {
              final domain = item['domain'] as String;
              final recordId = item['recordId'] as String;
              final payload = Map<String, dynamic>.from(item['payload'] as Map);
              final docRef = db
                  .collection('businesses')
                  .doc(businessId)
                  .collection('enterprise_$domain')
                  .doc(recordId);
              batch.set(docRef, {
                ...payload,
                'syncedAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
            }
            await batch.commit();
          }
          return true;
        } catch (e) {
          lastError = e.toString();
          return false;
        }
      },
    );

    if (healResult.succeeded) {
      for (final item in items) {
        final key = item['key'] as String;
        _memoryQueue.remove(key);
        if (_queueBox != null && _queueBox!.isOpen) {
          await _queueBox!.delete(key);
        }
      }

      await AuditLogService.record(
        actorRole: 'BOSS',
        actorName: actorName,
        businessId: businessId,
        action: 'ENTERPRISE_CLOUD_SYNCED',
        details:
            'Synced ${items.length} enterprise record(s) across devices (Self-Healing #${healResult.attemptNumber}).',
      );

      return EnterpriseSyncReport(
        syncedToCloud: true,
        recordsPushed: items.length,
        remainingQueued: 0,
        statusMessage: 'Synced ${items.length} enterprise record(s) to cloud.',
      );
    }

    return EnterpriseSyncReport(
      syncedToCloud: false,
      recordsPushed: 0,
      remainingQueued: items.length,
      statusMessage:
          'Sync deferred (${lastError ?? healResult.diagnosticNote}). ${items.length} item(s) remain queued.',
    );
  }

  static int mergeRemoteEnterpriseSnapshot({
    required String businessId,
    List<Map<String, dynamic>> procurement = const [],
    List<Map<String, dynamic>> assets = const [],
    List<Map<String, dynamic>> maintenance = const [],
    List<Map<String, dynamic>> crm = const [],
    List<Map<String, dynamic>> approvals = const [],
  }) {
    int mergedCount = 0;

    if (procurement.isNotEmpty) {
      final map = {
        for (final r in ProcurementEngine.requisitionsForBusiness(businessId))
          r.id: r,
      };
      for (final raw in procurement) {
        final item = ProcurementRequisition.fromMap(raw);
        if (item.businessId == businessId) {
          map[item.id] = item;
          EnterprisePersistenceService.saveProcurement(
            item,
            enqueueSync: false,
          );
          mergedCount++;
        }
      }
      ProcurementEngine.hydrateFromDisk(map.values.toList());
    }

    if (assets.isNotEmpty || maintenance.isNotEmpty) {
      final assetMap = {
        for (final a in AssetMaintenanceEngine.assetsForBusiness(businessId))
          a.id: a,
      };
      for (final raw in assets) {
        final item = EnterpriseAsset.fromMap(raw);
        if (item.businessId == businessId) {
          assetMap[item.id] = item;
          EnterprisePersistenceService.saveAsset(item, enqueueSync: false);
          mergedCount++;
        }
      }
      final ticketMap = {
        for (final t in AssetMaintenanceEngine.ticketsForBusiness(businessId))
          t.id: t,
      };
      for (final raw in maintenance) {
        final item = MaintenanceTicket.fromMap(raw);
        if (item.businessId == businessId) {
          ticketMap[item.id] = item;
          EnterprisePersistenceService.saveMaintenanceTicket(
            item,
            enqueueSync: false,
          );
          mergedCount++;
        }
      }
      AssetMaintenanceEngine.hydrateFromDisk(
        assets: assetMap.values.toList(),
        tickets: ticketMap.values.toList(),
      );
    }
    if (crm.isNotEmpty) {
      final map = {
        for (final o in CrmPipelineEngine.opportunitiesForBusiness(businessId))
          o.id: o,
      };
      for (final raw in crm) {
        final item = CrmOpportunity.fromMap(raw);
        if (item.businessId == businessId) {
          map[item.id] = item;
          EnterprisePersistenceService.saveCrmOpportunity(
            item,
            enqueueSync: false,
          );
          mergedCount++;
        }
      }
      CrmPipelineEngine.hydrateFromDisk(map.values.toList());
    }
    if (approvals.isNotEmpty) {
      final map = {
        for (final a in ApprovalWorkflowEngine.requestsForBusiness(businessId))
          a.id: a,
      };
      for (final raw in approvals) {
        final item = GovernanceApprovalRequest.fromMap(raw);
        if (item.businessId == businessId) {
          map[item.id] = item;
          EnterprisePersistenceService.saveApprovalRequest(
            item,
            enqueueSync: false,
          );
          mergedCount++;
        }
      }
      ApprovalWorkflowEngine.hydrateFromDisk(map.values.toList());
    }
    return mergedCount;
  }

  static Future<void> clearQueueForTest() async {
    _memoryQueue.clear();
    _realtimeMergeEventsCount = 0;
    await stopRealtimeListeners();
    if (_queueBox != null && _queueBox!.isOpen) {
      await _queueBox!.clear();
    }
  }
}
