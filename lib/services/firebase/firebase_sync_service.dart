import '../../models/domain_event_model.dart';
import 'firebase_auth_guard.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/business_types.dart';
import '../../models/business_model.dart';
import '../../models/catalog_item_model.dart';
import '../../models/daily_record_model.dart';
import '../../models/pos_receipt_model.dart';

class SyncResult {
  final bool success;
  final int branchesSynced;
  final int recordsSynced;
  final int itemsSynced;
  final DateTime syncedAt;
  final String? errorMessage;

  const SyncResult({
    required this.success,
    required this.branchesSynced,
    required this.recordsSynced,
    required this.itemsSynced,
    required this.syncedAt,
    this.errorMessage,
  });
}

class CloudBusinessSnapshot {
  final String businessId;
  final Map<String, dynamic>? businessDoc;
  final List<BranchModel>? branches;
  final List<MoMoPaymentModel>? momoPayments;
  final List<DailyRecordModel>? records;
  final List<CatalogItemModel>? items;
  final List<PosReceiptModel>? receipts;
  final List<CustomerModel>? customers;

  const CloudBusinessSnapshot({
    required this.businessId,
    this.businessDoc,
    this.branches,
    this.momoPayments,
    this.records,
    this.items,
    this.receipts,
    this.customers,
  });
}

class FirebaseSyncService {
  static bool get isFirebaseReady => Firebase.apps.isNotEmpty;

  static Future<SyncResult> pushBusinessAndRecords({
    required BusinessModel business,
    required List<DailyRecordModel> records,
    List<CatalogItemModel> items = const [],
    List<PosReceiptModel> receipts = const [],
    List<CustomerModel> customers = const [],
  }) async {
    if (!isFirebaseReady) {
      return SyncResult(
        success: false,
        branchesSynced: 0,
        recordsSynced: 0,
        itemsSynced: 0,
        syncedAt: DateTime.now(),
        errorMessage: 'Firebase not initialized on this device yet.',
      );
    }
    try {
      final db = FirebaseFirestore.instance;
      final bizRef = db.collection('businesses').doc(business.id);
      final batch = db.batch();
      batch.set(
        bizRef,
        {
          'bossName': business.bossName,
          'phone': business.phone,
          'bossPin': business.bossPin,
          'businessType': business.businessType.name,
          'businessTypeIndex': business.businessType.index,
          'planName': business.planName,
          'ownerUid': business.ownerUid ?? FirebaseAuthGuard.currentUid,
          'monthlyFeeUGX': business.monthlyFeeUGX,
          'amountPaidUGX': business.amountPaidUGX,
          'balanceRemainingUGX': business.balanceRemainingUGX,
          'paymentStatusBadge': business.paymentStatusBadge,
          'isBlocked': business.isBlocked,
          'graceDaysRemaining': business.graceDaysRemaining,
          'pendingPriceNotice': business.pendingPriceNotice,
          'trialEndsAt': business.trialEndsAt.toIso8601String(),
          'branchCount': business.branches.length,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      for (final branch in business.branches) {
        final branchRef = bizRef.collection('branches').doc(branch.id);
        batch.set(
          branchRef,
          {
            'id': branch.id,
            'name': branch.name,
            'openTime': branch.openTime,
            'closeTime': branch.closeTime,
            'workerCount': branch.workers.length,
            'workers': branch.workers
                .map((w) => {'id': w.id, 'name': w.name, 'branchId': w.branchId, 'pin': w.pin})
                .toList(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
      for (final p in business.momoPayments) {
        final payRef = bizRef.collection('momo_payments').doc(p.id);
        batch.set(
          payRef,
          {
            'id': p.id,
            'payerPhone': p.payerPhone,
            'transactionRef': p.transactionRef,
            'amountUGX': p.amountUGX,
            'submittedAt': p.submittedAt.toIso8601String(),
            'requestedPlanName': p.requestedPlanName,
            'requestedPlanFeeUGX': p.requestedPlanFeeUGX,
            'status': p.status,
            'isVerified': p.isVerified,
            'verifiedAt': p.verifiedAt?.toIso8601String(),
          },
          SetOptions(merge: true),
        );
      }
      for (final r in records) {
        final recRef = bizRef.collection('daily_records').doc(r.id);
        batch.set(
          recRef,
          {
            'id': r.id,
            'businessId': r.businessId,
            'branchId': r.branchId,
            'date': r.date.toIso8601String(),
            'totalSalesUGX': r.totalSalesUGX,
            'totalExpensesUGX': r.totalExpensesUGX,
            'netProfitUGX': r.netProfitUGX,
            'isClosedDay': r.isClosedDay,
            'closedReason': r.closedReason,
            'closedPressedAt': r.closedPressedAt?.toIso8601String(),
            'status': r.computedStatus.name,
            'worker': r.recordedByWorkerName,
            'syncedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
      for (final item in items) {
        final itemRef = bizRef.collection('catalog_items').doc(item.id);
        batch.set(
          itemRef,
          {
            'id': item.id,
            'businessId': item.businessId,
            'branchId': item.branchId,
            'name': item.name,
            'category': item.category,
            'barcode': item.barcode,
            'costPriceUGX': item.costPriceUGX,
            'sellingPriceUGX': item.sellingPriceUGX,
            'trackStock': item.trackStock,
            'stockQty': item.stockQty,
            'reorderLevel': item.reorderLevel,
            'unitsSold': item.unitsSold,
            'supplierName': item.supplierName,
            'supplierPhone': item.supplierPhone,
            'inventoryValueUGX': item.inventoryValueUGX,
            'inventoryStatus': item.inventoryStatus,
            'batchNumber': item.batchNumber,
            'expiryDate': item.expiryDate?.toIso8601String(),
            'expiryAlertLevel': item.expiryAlertLevel,
            'syncedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
      for (final rcp in receipts) {
        final rcpRef = bizRef.collection('pos_receipts').doc(rcp.id);
        batch.set(rcpRef, rcp.toMap(), SetOptions(merge: true));
      }
      for (final cust in customers) {
        final custRef = bizRef.collection('customers').doc(cust.id);
        batch.set(custRef, cust.toMap(), SetOptions(merge: true));
      }
      await batch  .commit();
      return SyncResult(
        success: true,
        branchesSynced: business.branches.length,
        recordsSynced: records.length,
        itemsSynced: items.length,
        syncedAt: DateTime.now(),
      );
    } catch (e) {
      return SyncResult(
        success: false,
        branchesSynced: 0,
        recordsSynced: 0,
        itemsSynced: 0,
        syncedAt: DateTime.now(),
        errorMessage: e.toString(),
      );
    }
  }

  static List<StreamSubscription<dynamic>> attachRealtimeBusinessStreams({
    required String businessId,
    required void Function(CloudBusinessSnapshot snapshot) onCloudUpdate,
  }) {
    if (!isFirebaseReady) return const [];
    final db = FirebaseFirestore.instance;
    final bizRef = db.collection('businesses').doc(businessId);
    final subs = <StreamSubscription<dynamic>>[];

    subs.add(bizRef.snapshots().listen((doc) {
      if (!doc.exists || doc.data() == null) return;
      onCloudUpdate(CloudBusinessSnapshot(businessId: businessId, businessDoc: doc.data()));
    }, onError: (_) {}));

    subs.add(bizRef.collection('branches').snapshots().listen((snap) {
      final list = snap.docs.map((d) {
        final m = d.data();
        final workersRaw = (m['workers'] as List<dynamic>? ?? []);
        final workers = workersRaw.map((w) {
          final wm = Map<String, dynamic>.from(w as Map);
          return WorkerModel(
            id: (wm['id'] as String?) ?? 'w_${DateTime.now().microsecondsSinceEpoch}',
            name: (wm['name'] as String?) ?? 'Staff',
            branchId: (wm['branchId'] as String?) ?? d.id,
            pin: (wm['pin'] as String?) ?? '1234',
          );
        }).toList();
        return BranchModel(
          id: d.id,
          name: (m['name'] as String?) ?? 'Main Branch',
          openTime: (m['openTime'] as String?) ?? '08:00',
          closeTime: (m['closeTime'] as String?) ?? '20:00',
          workers: workers,
        );
      }).toList();
      if (list.isNotEmpty) {
        onCloudUpdate(CloudBusinessSnapshot(businessId: businessId, branches: list));
      }
    }, onError: (_) {}));

    subs.add(bizRef.collection('momo_payments').snapshots().listen((snap) {
      final list = snap.docs.map((d) {
        final m = d.data();
        return MoMoPaymentModel(
          id: d.id,
          payerPhone: (m['payerPhone'] as String?) ?? '',
          transactionRef: (m['transactionRef'] as String?) ?? '',
          amountUGX: (m['amountUGX'] as num?)?.toDouble() ?? 0,
          submittedAt: m['submittedAt'] != null ? DateTime.tryParse(m['submittedAt'] as String) ?? DateTime.now() : DateTime.now(),
          requestedPlanName: m['requestedPlanName'] as String?,
          requestedPlanFeeUGX: (m['requestedPlanFeeUGX'] as num?)?.toDouble(),
          status: m['status'] as String?,
          isVerified: (m['isVerified'] as bool?) ?? false,
          verifiedAt: m['verifiedAt'] != null ? DateTime.tryParse(m['verifiedAt'] as String) : null,
        );
      }).toList();
      onCloudUpdate(CloudBusinessSnapshot(businessId: businessId, momoPayments: list));
    }, onError: (_) {}));

    subs.add(bizRef.collection('daily_records').orderBy('date', descending: true).limit(180).snapshots().listen((snap) {
      final list = snap.docs.map((d) {
        final m = d.data();
        return DailyRecordModel(
          id: d.id,
          businessId: businessId,
          branchId: (m['branchId'] as String?) ?? 'br_001',
          date: m['date'] != null ? DateTime.tryParse(m['date'] as String) ?? DateTime.now() : DateTime.now(),
          totalSalesUGX: (m['totalSalesUGX'] as num?)?.toDouble() ?? 0,
          totalExpensesUGX: (m['totalExpensesUGX'] as num?)?.toDouble() ?? 0,
          isClosedDay: (m['isClosedDay'] as bool?) ?? false,
          closedReason: m['closedReason'] as String?,
          closedPressedAt: m['closedPressedAt'] != null ? DateTime.tryParse(m['closedPressedAt'] as String) : null,
          recordedByWorkerName: (m['worker'] as String?) ?? 'Staff',
        );
      }).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      onCloudUpdate(CloudBusinessSnapshot(businessId: businessId, records: list));
    }, onError: (_) {}));

    subs.add(bizRef.collection('catalog_items').snapshots().listen((snap) {
      final list = snap.docs.map((d) {
        final m = d.data();
        return CatalogItemModel(
          id: d.id,
          businessId: businessId,
          branchId: (m['branchId'] as String?) ?? 'ALL',
          name: (m['name'] as String?) ?? 'Item',
          category: (m['category'] as String?) ?? 'General',
          costPriceUGX: (m['costPriceUGX'] as num?)?.toDouble() ?? 0,
          sellingPriceUGX: (m['sellingPriceUGX'] as num?)?.toDouble() ?? 0,
          trackStock: (m['trackStock'] as bool?) ?? true,
          stockQty: (m['stockQty'] as num?)?.toInt() ?? 0,
          reorderLevel: (m['reorderLevel'] as num?)?.toInt() ?? 10,
          unitsSold: (m['unitsSold'] as num?)?.toInt() ?? 0,
          supplierName: m['supplierName'] as String?,
          supplierPhone: m['supplierPhone'] as String?,
          barcode: m['barcode'] as String?,
          batchNumber: m['batchNumber'] as String?,
          expiryDate: m['expiryDate'] != null ? DateTime.tryParse(m['expiryDate'] as String) : null,
        );
      }).toList();
      onCloudUpdate(CloudBusinessSnapshot(businessId: businessId, items: list));
    }, onError: (_) {}));

    subs.add(bizRef.collection('pos_receipts').orderBy('createdAt', descending: true).limit(250).snapshots().listen((snap) {
      final list = snap.docs.map((d) => PosReceiptModel.fromMap({...d.data(), 'id': d.id, 'businessId': businessId})).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      onCloudUpdate(CloudBusinessSnapshot(businessId: businessId, receipts: list));
    }, onError: (_) {}));

    subs.add(bizRef.collection('customers').limit(500).snapshots().listen((snap) {
      final list = snap.docs.map((d) => CustomerModel.fromMap({...d.data(), 'id': d.id, 'businessId': businessId})).toList();
      onCloudUpdate(CloudBusinessSnapshot(businessId: businessId, customers: list));
    }, onError: (_) {}));

    return subs;
  }

  static const int defaultReceiptPageSize = 50;
  static const int maxReceiptPageSize = 100;

  static int clampPageSize(int requested) {
    if (requested < 1) return 1;
    if (requested > maxReceiptPageSize) return maxReceiptPageSize;
    return requested;
  }

  static Future<Map<String, dynamic>?> fetchServerAnalyticsRollup(String businessId) async {
    if (!isFirebaseReady || businessId.isEmpty) return null;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('businesses')
          .doc(businessId)
          .collection('analytics_rollups')
          .doc('summary')
          .get();
      return doc.data();
    } catch (_) {
      return null;
    }
  }

  static Future<({List<PosReceiptModel> items, String? nextCursor})> fetchReceiptsPage({
    required String businessId,
    int pageSize = defaultReceiptPageSize,
    String? startAfterCreatedAtIso,
  }) async {
    final safeSize = clampPageSize(pageSize);
    if (!isFirebaseReady || businessId.isEmpty) {
      return (items: <PosReceiptModel>[], nextCursor: null);
    }
    try {
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance
          .collection('businesses')
          .doc(businessId)
          .collection('pos_receipts')
          .orderBy('createdAt', descending: true)
          .limit(safeSize);

      if (startAfterCreatedAtIso != null && startAfterCreatedAtIso.isNotEmpty) {
        query = query.startAfter([startAfterCreatedAtIso]);
      }

      final snap = await query.get();
      final items = snap.docs
          .map((d) => PosReceiptModel.fromMap({...d.data(), 'id': d.id, 'businessId': businessId}))
          .toList();
      final nextCursor = items.length == safeSize ? items.last.createdAt.toIso8601String() : null;
      return (items: items, nextCursor: nextCursor);
    } catch (_) {
      return (items: <PosReceiptModel>[], nextCursor: null);
    }
  }
  static Future<void> pushGlobalAiKey(String apiKey) async {
    if (!isFirebaseReady) return;
    try {
      await FirebaseFirestore.instance.collection('config').doc('platform_ai').set({
        'geminiApiKey': apiKey.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Future<String?> pullGlobalAiKey() async {
    if (!isFirebaseReady) return null;
    try {
      final doc = await FirebaseFirestore.instance.collection('config').doc('platform_ai').get();
      if (!doc.exists) return null;
      final key = (doc.data()?['geminiApiKey'] as String?)?.trim() ?? '';
      return key.isEmpty ? null : key;
    } catch (_) {
      return null;
    }
  }
  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? watchGlobalAiKey(
    void Function(String newKey) onKeyUpdated,
  ) {
    if (!isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance
          .collection('config')
          .doc('platform_ai')
          .snapshots()
          .listen((doc) {
        if (!doc.exists) return;
        final key = (doc.data()?['geminiApiKey'] as String?)?.trim() ?? '';
        if (key.isNotEmpty) {
          onKeyUpdated(key);
        }
      }, onError: (_) {});
    } catch (_) {
      return null;
    }
  }

  static BusinessType parseBusinessType(String? rawName, int? rawIndex) {
    if (rawName != null) {
      for (final v in BusinessType.values) {
        if (v.name == rawName) return v;
      }
    }
    if (rawIndex != null && rawIndex >= 0 && rawIndex < BusinessType.values.length) {
      return BusinessType.values[rawIndex];
    }
    return BusinessType.retail;
  }

  /// Sprint 2: Idempotent single-write Outbox flush to businesses/{businessId}/domain_events/{eventId}
  static Future<int> pushDomainEvents({
    required String businessId,
    required List<DomainEvent> unsyncedEvents,
  }) async {
    if (!isFirebaseReady || businessId.isEmpty || unsyncedEvents.isEmpty) return 0;
    try {
      final db = FirebaseFirestore.instance;
      final eventsCol = db.collection('businesses').doc(businessId).collection('domain_events');
      final batch = db.batch();
      int count = 0;
      for (final ev in unsyncedEvents) {
        if (!ev.isDoubleEntryBalanced) continue;
        final docRef = eventsCol.doc(ev.eventId);
        batch.set(docRef, {
          ...ev.toJson(),
          'syncedToCloud': true,
          'serverSyncedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        count++;
      }
      if (count > 0) {
        await batch.commit();
      }
      return count;
    } catch (_) {
      return 0;
    }
  }
}

