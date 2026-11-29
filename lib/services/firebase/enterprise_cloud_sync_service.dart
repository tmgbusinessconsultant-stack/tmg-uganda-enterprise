import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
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

class EnterpriseCloudSyncService {
  static const String queueBoxName = 'enterprise_sync_queue';
  static Box<String>? _queueBox;
  static final Map<String, Map<String, dynamic>> _memoryQueue = {};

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
          _memoryQueue[key.toString()] =
              Map<String, dynamic>.from(jsonDecode(raw) as Map);
        } catch (_) {}
      }
    }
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

    try {
      final db = FirebaseFirestore.instance;
      final batch = db.batch();
      for (final item in items) {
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
        details: 'Synced ${items.length} enterprise record(s) across devices.',
      );

      return EnterpriseSyncReport(
        syncedToCloud: true,
        recordsPushed: items.length,
        remainingQueued: 0,
        statusMessage: 'Synced ${items.length} enterprise record(s) to cloud.',
      );
    } catch (e) {
      return EnterpriseSyncReport(
        syncedToCloud: false,
        recordsPushed: 0,
        remainingQueued: items.length,
        statusMessage: 'Sync deferred ($e). ${items.length} item(s) remain queued.',
      );
    }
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
        for (final r in ProcurementEngine.requisitionsForBusiness(businessId)) r.id: r
      };
      for (final raw in procurement) {
        final item = ProcurementRequisition.fromMap(raw);
        if (item.businessId == businessId) {
          map[item.id] = item;
          EnterprisePersistenceService.saveProcurement(item, enqueueSync: false);
          mergedCount++;
        }
      }
      ProcurementEngine.hydrateFromDisk(map.values.toList());
    }

    if (assets.isNotEmpty || maintenance.isNotEmpty) {
      final assetMap = {
        for (final a in AssetMaintenanceEngine.assetsForBusiness(businessId)) a.id: a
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
        for (final t in AssetMaintenanceEngine.ticketsForBusiness(businessId)) t.id: t
      };
      for (final raw in maintenance) {
        final item = MaintenanceTicket.fromMap(raw);
        if (item.businessId == businessId) {
          ticketMap[item.id] = item;
          EnterprisePersistenceService.saveMaintenanceTicket(item, enqueueSync: false);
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
        for (final o in CrmPipelineEngine.opportunitiesForBusiness(businessId)) o.id: o
      };
      for (final raw in crm) {
        final item = CrmOpportunity.fromMap(raw);
        if (item.businessId == businessId) {
          map[item.id] = item;
          EnterprisePersistenceService.saveCrmOpportunity(item, enqueueSync: false);
          mergedCount++;
        }
      }
      CrmPipelineEngine.hydrateFromDisk(map.values.toList());
    }

    if (approvals.isNotEmpty) {
      final map = {
        for (final a in ApprovalWorkflowEngine.requestsForBusiness(businessId)) a.id: a
      };
      for (final raw in approvals) {
        final item = GovernanceApprovalRequest.fromMap(raw);
        if (item.businessId == businessId) {
          map[item.id] = item;
          EnterprisePersistenceService.saveApprovalRequest(item, enqueueSync: false);
          mergedCount++;
        }
      }
      ApprovalWorkflowEngine.hydrateFromDisk(map.values.toList());
    }

    return mergedCount;
  }

  static Future<void> clearQueueForTest() async {
    _memoryQueue.clear();
    if (_queueBox != null && _queueBox!.isOpen) {
      await _queueBox!.clear();
    }
  }
}
