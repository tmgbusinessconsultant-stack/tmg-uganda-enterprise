import '../../models/partners/partner_profile.dart';
import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_wallet.dart';
import '../../models/partners/partner_withdrawal_request.dart';
import '../../models/partners/partner_review.dart';
import '../../models/partners/partner_dispute.dart';
import '../../models/partners/partner_notification.dart';
import '../../models/partners/partner_job_message.dart';
import '../../models/domain_event_model.dart';
import 'firebase_auth_guard.dart';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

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

class DomainEventSyncResult {
  final Set<String> acknowledgedEventIds;
  final Map<String, String> rejectedEventReasons;

  const DomainEventSyncResult({
    this.acknowledgedEventIds = const {},
    this.rejectedEventReasons = const {},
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
    if (!await FirebaseAuthGuard.hasActiveLocalActor(businessId: business.id)) {
      return SyncResult(
        success: false,
        branchesSynced: 0,
        recordsSynced: 0,
        itemsSynced: 0,
        syncedAt: DateTime.now(),
        errorMessage: 'A server-issued local actor session is required for cloud sync. Local/offline use is available.',
      );
    }
    try {
      final db = FirebaseFirestore.instance;
      final bizRef = db.collection('businesses').doc(business.id);
      final batch = db.batch();
      batch.set(bizRef, {
        'displayName': business.businessName.isNotEmpty
            ? business.businessName
            : business.bossName,
        'businessName': business.businessName,
        'bossName': business.bossName,
        'phone': business.phone,
        'businessType': business.businessType.name,
        'businessTypeIndex': business.businessType.index,
        'currencyCode': business.currencyCode,
        'countryCode': business.countryCode,
        'bossPin': FieldValue.delete(),
        'bossPinHash': FieldValue.delete(),
        'bossPinSalt': FieldValue.delete(),
        'bossPinIterations': FieldValue.delete(),
        'bossPinAlgorithm': FieldValue.delete(),
        'branchCount': business.branches.length,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      for (final branch in business.branches) {
        final branchRef = bizRef.collection('branches').doc(branch.id);
        batch.set(branchRef, {
          'id': branch.id,
          'branchId': branch.id,
          'name': branch.name,
          'openTime': branch.openTime,
          'closeTime': branch.closeTime,
          'workerCount': branch.workers.length,
          'workers': branch.workers
              .map(
                (w) => {
                  'id': w.id,
                  'name': w.name,
                  'branchId': w.branchId,
                  'role': w.role,
                },
              )
              .toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      for (final p in business.momoPayments) {
        final payRef = bizRef.collection('momo_payments').doc(p.id);
        batch.set(payRef, {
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
        }, SetOptions(merge: true));
      }
      for (final r in records) {
        final recRef = bizRef.collection('daily_records').doc(r.id);
        batch.set(recRef, {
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
        }, SetOptions(merge: true));
      }
      for (final item in items) {
        final itemRef = bizRef.collection('catalog_items').doc(item.id);
        batch.set(itemRef, {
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
          'currencyCode': item.currencyCode,
          'description': item.description,
          'imageUrl': item.imageUrl,
          'isPublishedToMarketplace': item.isPublishedToMarketplace,
          'expiryDate': item.expiryDate?.toIso8601String(),
          'expiryAlertLevel': item.expiryAlertLevel,
          'syncedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      for (final rcp in receipts) {
        final rcpRef = bizRef.collection('pos_receipts').doc(rcp.id);
        batch.set(rcpRef, rcp.toMap(), SetOptions(merge: true));
      }
      for (final cust in customers) {
        final custRef = bizRef.collection('customers').doc(cust.id);
        batch.set(custRef, cust.toMap(), SetOptions(merge: true));
      }
      await batch.commit();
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

  static Future<List<String>> loadAuthorizedBranchIds({
    required String businessId,
  }) async {
    final user = FirebaseAuthGuard.currentUser;
    if (!isFirebaseReady ||
        businessId.isEmpty ||
        user == null ||
        user.isAnonymous) {
      throw StateError('A tenant actor identity is required for cloud sync.');
    }
    final tokenResult = await user.getIdTokenResult();
    final claims = tokenResult.claims ?? const <String, dynamic>{};
    final authorizedBranchId = claims['branchId'];
    if (claims['actorSession'] != true ||
        claims['businessId'] != businessId ||
        authorizedBranchId is! String ||
        authorizedBranchId.trim().isEmpty) {
      throw StateError(
        'A server-issued local actor session is required for cloud sync.',
      );
    }
    return [authorizedBranchId];
  }

  static List<StreamSubscription<dynamic>> attachRealtimeBusinessStreams({
    required String businessId,
    required void Function(CloudBusinessSnapshot snapshot) onCloudUpdate,
    List<String>? authorizedBranchIds,
    void Function(Object error, StackTrace stackTrace)? onError,
  }) {
    if (!isFirebaseReady) return const [];
    final branchIds = authorizedBranchIds?.toSet().toList() ?? const <String>[];
    if (businessId.isEmpty || branchIds.isEmpty) {
      onError?.call(
        StateError(
          'A non-empty server-managed tenant branch scope is required.',
        ),
        StackTrace.current,
      );
      return const [];
    }
    final db = FirebaseFirestore.instance;
    final bizRef = db.collection('businesses').doc(businessId);
    final subs = <StreamSubscription<dynamic>>[];
    final hasTenantWideScope = branchIds.contains('ALL');
    final tenantWideIds = hasTenantWideScope ? const <String>[] : branchIds;
    void reportError(Object error, StackTrace stackTrace) {
      if (onError != null) {
        onError(error, stackTrace);
      } else {
        debugPrint('Realtime tenant sync failed: $error');
      }
    }

    subs.add(
      bizRef.snapshots().listen((doc) {
        if (!doc.exists || doc.data() == null) return;
        onCloudUpdate(
          CloudBusinessSnapshot(
            businessId: businessId,
            businessDoc: doc.data(),
          ),
        );
      }, onError: reportError),
    );

    void attachScopedCollection<T>({
      required CollectionReference<Map<String, dynamic>> collection,
      required List<String> scopedBranchIds,
      required bool allowTenantWide,
      required int limit,
      String? orderBy,
      required T Function(QueryDocumentSnapshot<Map<String, dynamic>> doc)
      parse,
      required void Function(List<T> values) onValues,
    }) {
      final queryGroups = allowTenantWide
          ? [const <String>[]]
          : [
              for (var start = 0; start < scopedBranchIds.length; start += 30)
                scopedBranchIds.skip(start).take(30).toList(),
            ];
      final cachedGroups = List<Map<String, T>>.generate(
        queryGroups.length,
        (_) => <String, T>{},
      );
      for (var groupIndex = 0; groupIndex < queryGroups.length; groupIndex++) {
        Query<Map<String, dynamic>> query = collection;
        if (!allowTenantWide) {
          query = query.where('branchId', whereIn: queryGroups[groupIndex]);
        }
        if (orderBy != null && allowTenantWide) {
          query = query.orderBy(orderBy, descending: true);
        }
        query = query.limit(limit);
        final index = groupIndex;
        subs.add(
          query.snapshots().listen((snapshot) {
            cachedGroups[index] = {
              for (final doc in snapshot.docs) doc.id: parse(doc),
            };
            onValues(cachedGroups.expand((group) => group.values).toList());
          }, onError: reportError),
        );
      }
    }

    final branchCollection = bizRef.collection('branches');
    attachScopedCollection(
      collection: branchCollection,
      scopedBranchIds: tenantWideIds,
      allowTenantWide: hasTenantWideScope,
      limit: 500,
      parse: (doc) {
        final map = doc.data();
        final workersRaw = map['workers'] as List<dynamic>? ?? [];
        final workers = workersRaw.map((worker) {
          final workerMap = Map<String, dynamic>.from(worker as Map);
          return WorkerModel(
            id:
                workerMap['id'] as String? ??
                'w_${DateTime.now().microsecondsSinceEpoch}',
            name: workerMap['name'] as String? ?? 'Staff',
            branchId: workerMap['branchId'] as String? ?? doc.id,
            role: workerMap['role'] as String? ?? 'WORKER',
          );
        }).toList();
        return BranchModel(
          id: doc.id,
          name: map['name'] as String? ?? 'Main Branch',
          openTime: map['openTime'] as String? ?? '08:00',
          closeTime: map['closeTime'] as String? ?? '20:00',
          workers: workers,
        );
      },
      onValues: (values) => onCloudUpdate(
        CloudBusinessSnapshot(businessId: businessId, branches: values),
      ),
    );

    if (hasTenantWideScope) {
      subs.add(
        bizRef.collection('momo_payments').snapshots().listen((snap) {
          final list = snap.docs.map((doc) {
            final map = doc.data();
            return MoMoPaymentModel(
              id: doc.id,
              payerPhone: map['payerPhone'] as String? ?? '',
              transactionRef: map['transactionRef'] as String? ?? '',
              amountUGX: (map['amountUGX'] as num?)?.toDouble() ?? 0,
              submittedAt: map['submittedAt'] != null
                  ? DateTime.tryParse(map['submittedAt'] as String) ??
                        DateTime.now()
                  : DateTime.now(),
              requestedPlanName: map['requestedPlanName'] as String?,
              requestedPlanFeeUGX: (map['requestedPlanFeeUGX'] as num?)
                  ?.toDouble(),
              status: map['status'] as String?,
              isVerified: map['isVerified'] as bool? ?? false,
              verifiedAt: map['verifiedAt'] != null
                  ? DateTime.tryParse(map['verifiedAt'] as String)
                  : null,
            );
          }).toList();
          onCloudUpdate(
            CloudBusinessSnapshot(businessId: businessId, momoPayments: list),
          );
        }, onError: reportError),
      );
    }

    attachScopedCollection(
      collection: bizRef.collection('daily_records'),
      scopedBranchIds: tenantWideIds,
      allowTenantWide: hasTenantWideScope,
      limit: 180,
      orderBy: 'date',
      parse: (doc) {
        final map = doc.data();
        return DailyRecordModel(
          id: doc.id,
          businessId: businessId,
          branchId: map['branchId'] as String? ?? '',
          date: map['date'] != null
              ? DateTime.tryParse(map['date'] as String) ?? DateTime.now()
              : DateTime.now(),
          totalSalesUGX: (map['totalSalesUGX'] as num?)?.toDouble() ?? 0,
          totalExpensesUGX: (map['totalExpensesUGX'] as num?)?.toDouble() ?? 0,
          isClosedDay: map['isClosedDay'] as bool? ?? false,
          closedReason: map['closedReason'] as String?,
          closedPressedAt: map['closedPressedAt'] != null
              ? DateTime.tryParse(map['closedPressedAt'] as String)
              : null,
          recordedByWorkerName: map['worker'] as String? ?? 'Staff',
        );
      },
      onValues: (values) {
        values.sort((a, b) => b.date.compareTo(a.date));
        onCloudUpdate(
          CloudBusinessSnapshot(businessId: businessId, records: values),
        );
      },
    );

    attachScopedCollection(
      collection: bizRef.collection('catalog_items'),
      scopedBranchIds: hasTenantWideScope
          ? tenantWideIds
          : [...tenantWideIds, 'ALL'],
      allowTenantWide: hasTenantWideScope,
      limit: 500,
      parse: (doc) {
        final map = doc.data();
        return CatalogItemModel(
          id: doc.id,
          businessId: businessId,
          branchId: map['branchId'] as String? ?? 'ALL',
          name: map['name'] as String? ?? 'Item',
          category: map['category'] as String? ?? 'General',
          costPriceUGX: (map['costPriceUGX'] as num?)?.toDouble() ?? 0,
          sellingPriceUGX: (map['sellingPriceUGX'] as num?)?.toDouble() ?? 0,
          trackStock: map['trackStock'] as bool? ?? true,
          stockQty: (map['stockQty'] as num?)?.toInt() ?? 0,
          reorderLevel: (map['reorderLevel'] as num?)?.toInt() ?? 10,
          unitsSold: (map['unitsSold'] as num?)?.toInt() ?? 0,
          supplierName: map['supplierName'] as String?,
          supplierPhone: map['supplierPhone'] as String?,
          barcode: map['barcode'] as String?,
          batchNumber: map['batchNumber'] as String?,
          currencyCode: map['currencyCode'] as String? ?? 'UGX',
          description: map['description'] as String?,
          imageUrl: map['imageUrl'] as String?,
          isPublishedToMarketplace:
              map['isPublishedToMarketplace'] as bool? ?? false,
          expiryDate: map['expiryDate'] != null
              ? DateTime.tryParse(map['expiryDate'] as String)
              : null,
        );
      },
      onValues: (values) => onCloudUpdate(
        CloudBusinessSnapshot(businessId: businessId, items: values),
      ),
    );

    attachScopedCollection(
      collection: bizRef.collection('pos_receipts'),
      scopedBranchIds: tenantWideIds,
      allowTenantWide: hasTenantWideScope,
      limit: 250,
      orderBy: 'createdAt',
      parse: (doc) => PosReceiptModel.fromMap({
        ...doc.data(),
        'id': doc.id,
        'businessId': businessId,
      }),
      onValues: (values) {
        values.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        onCloudUpdate(
          CloudBusinessSnapshot(businessId: businessId, receipts: values),
        );
      },
    );

    if (hasTenantWideScope) {
      subs.add(
        bizRef.collection('customers').limit(500).snapshots().listen((snap) {
          final list = snap.docs
              .map(
                (doc) => CustomerModel.fromMap({
                  ...doc.data(),
                  'id': doc.id,
                  'businessId': businessId,
                }),
              )
              .toList();
          onCloudUpdate(
            CloudBusinessSnapshot(businessId: businessId, customers: list),
          );
        }, onError: reportError),
      );
    }

    return subs;
  }

  static const int defaultReceiptPageSize = 50;
  static const int maxReceiptPageSize = 100;

  static int clampPageSize(int requested) {
    if (requested < 1) return 1;
    if (requested > maxReceiptPageSize) return maxReceiptPageSize;
    return requested;
  }

  static Future<Map<String, dynamic>?> fetchServerAnalyticsRollup(
    String businessId,
  ) async {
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

  static Future<({List<PosReceiptModel> items, String? nextCursor})>
  fetchReceiptsPage({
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
          .map(
            (d) => PosReceiptModel.fromMap({
              ...d.data(),
              'id': d.id,
              'businessId': businessId,
            }),
          )
          .toList();
      final nextCursor = items.length == safeSize
          ? items.last.createdAt.toIso8601String()
          : null;
      return (items: items, nextCursor: nextCursor);
    } catch (_) {
      return (items: <PosReceiptModel>[], nextCursor: null);
    }
  }

  /// Phase 4 Security (ARCHITECTURE.md #3): Provider AI keys are server-only; never push/pull to clients.
  static Future<void> pushGlobalAiKey(String apiKey) async {}

  static Future<String?> pullGlobalAiKey() async => null;

  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  watchGlobalAiKey(void Function(String newKey) onKeyUpdated) => null;

  static BusinessType parseBusinessType(String? rawName, int? rawIndex) {
    if (rawName != null) {
      for (final v in BusinessType.values) {
        if (v.name == rawName) return v;
      }
    }
    if (rawIndex != null &&
        rawIndex >= 0 &&
        rawIndex < BusinessType.values.length) {
      return BusinessType.values[rawIndex];
    }
    return BusinessType.retail;
  }

  /// Sprint 2 / Phase 2 (P0-007): Exact per-event Outbox flush returning
  /// strictly the eventIds acknowledged by cloud persistence.
  static Future<DomainEventSyncResult> pushDomainEventsDetailed({
    required String businessId,
    required List<DomainEvent> unsyncedEvents,
  }) async {
    if (!isFirebaseReady || businessId.isEmpty || unsyncedEvents.isEmpty) {
      return const DomainEventSyncResult();
    }
    final acknowledged = <String>{};
    final rejected = <String, String>{};
    try {
      final db = FirebaseFirestore.instance;
      final eventsCol = db
          .collection('businesses')
          .doc(businessId)
          .collection('domain_events');
      final batch = db.batch();
      for (final ev in unsyncedEvents) {
        if (ev.businessId != businessId) {
          rejected[ev.eventId] = 'Tenant mismatch';
          continue;
        }
        if (!ev.isDoubleEntryBalanced) {
          rejected[ev.eventId] = 'Unbalanced or empty journal lines';
          continue;
        }
        final docRef = eventsCol.doc(ev.eventId);
        batch.set(docRef, {
          ...ev.toJson(),
          'syncedToCloud': true,
          'serverSyncedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        acknowledged.add(ev.eventId);
      }
      if (acknowledged.isNotEmpty) {
        await batch.commit();
      }
      return DomainEventSyncResult(
        acknowledgedEventIds: Set<String>.unmodifiable(acknowledged),
        rejectedEventReasons: Map<String, String>.unmodifiable(rejected),
      );
    } catch (e) {
      return DomainEventSyncResult(
        rejectedEventReasons: {
          for (final ev in unsyncedEvents) ev.eventId: 'Sync commit failed: $e',
        },
      );
    }
  }

  static Future<int> pushDomainEvents({
    required String businessId,
    required List<DomainEvent> unsyncedEvents,
  }) async {
    final res = await pushDomainEventsDetailed(
      businessId: businessId,
      unsyncedEvents: unsyncedEvents,
    );
    return res.acknowledgedEventIds.length;
  }

  /// Syncs TMG Partner Network entities (profiles, jobs, wallets, withdrawals, reviews, disputes, revenue) to Firestore.
  static Future<bool> pushPartnerEcosystem({
    required List<PartnerProfile> partners,
    required List<PartnerJob> jobs,
    required Map<String, PartnerWallet> wallets,
    required List<PartnerWithdrawalRequest> withdrawals,
    required List<PartnerReview> reviews,
    required List<PartnerDispute> disputes,
    required List<Map<String, dynamic>> revenueLedger,
  }) async {
    if (!isFirebaseReady) return false;
    try {
      final db = FirebaseFirestore.instance;
      var batch = db.batch();
      int opCount = 0;

      Future<void> enqueue(
        DocumentReference<Map<String, dynamic>> ref,
        Map<String, dynamic> data,
      ) async {
        batch.set(ref, data, SetOptions(merge: true));
        opCount++;
        if (opCount >= 400) {
          await batch.commit();
          batch = db.batch();
          opCount = 0;
        }
      }

      for (final p in partners) {
        await enqueue(
          db.collection('marketplace_partners').doc(p.partnerId),
          p.toJson()
            ..['accessPin'] = ''
            ..['payoutAccount'] = ''
            ..['nationalIdRef'] = null
            ..['licenseOrRegRef'] = null
            ..['lastLat'] = null
            ..['lastLng'] = null,
        );
      }
      for (final j in jobs) {
        await enqueue(
          db.collection('marketplace_partner_jobs').doc(j.jobId),
          j.toJson(),
        );
      }
      for (final entry in wallets.entries) {
        await enqueue(
          db.collection('marketplace_partner_wallets').doc(entry.key),
          entry.value.toJson(),
        );
      }
      for (final wReq in withdrawals) {
        await enqueue(
          db.collection('marketplace_partner_withdrawals').doc(wReq.requestId),
          wReq.toJson(),
        );
      }
      for (final rev in reviews) {
        await enqueue(
          db.collection('marketplace_partner_reviews').doc(rev.reviewId),
          rev.toJson(),
        );
      }
      for (final dsp in disputes) {
        await enqueue(
          db.collection('marketplace_partner_disputes').doc(dsp.disputeId),
          dsp.toJson(),
        );
      }
      for (final entry in revenueLedger) {
        final revId = (entry['revId'] ?? '').toString();
        if (revId.isNotEmpty) {
          await enqueue(
            db.collection('marketplace_partner_revenue').doc(revId),
            entry,
          );
        }
      }

      if (opCount > 0) {
        await batch.commit();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Pulls Partner Network collections a business member may read.
  /// Wallets/withdrawals/revenue are partner/admin-only: excluded.
  static Future<Map<String, dynamic>?> pullPartnerEcosystem({
    required String businessId,
  }) async {
    if (!isFirebaseReady || businessId.trim().isEmpty) return null;
    try {
      final db = FirebaseFirestore.instance;
      final partnersSnap = await db.collection('marketplace_partners').get();
      final jobsSnap = await db
          .collection('marketplace_partner_jobs')
          .where('businessId', isEqualTo: businessId)
          .get();
      final reviewsSnap = await db
          .collection('marketplace_partner_reviews')
          .get();
      final disputesSnap = await db
          .collection('marketplace_partner_disputes')
          .where('businessId', isEqualTo: businessId)
          .get();
      return {
        'partners': partnersSnap.docs
            .map((d) => PartnerProfile.fromJson(d.data()))
            .toList(),
        'jobs': jobsSnap.docs
            .map((d) => PartnerJob.fromJson(d.data()))
            .toList(),
        'reviews': reviewsSnap.docs
            .map((d) => PartnerReview.fromJson(d.data()))
            .toList(),
        'disputes': disputesSnap.docs
            .map((d) => PartnerDispute.fromJson(d.data()))
            .toList(),
      };
    } catch (e) {
      debugPrint('pullPartnerEcosystem failed: $e');
      return null;
    }
  }

  /// Live Partner Network updates scoped to what a business member may
  /// read under firestore.rules. Wallets/withdrawals/revenue are
  /// partner/admin-only and intentionally not listened to here.
  static List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
  watchPartnerEcosystem({
    required void Function(Map<String, dynamic> delta) onDelta,
    required String businessId,
  }) {
    if (!isFirebaseReady || businessId.trim().isEmpty) {
      return <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    }
    final db = FirebaseFirestore.instance;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>> sub(
      String name,
      Query<Map<String, dynamic>> q,
      Map<String, dynamic> Function(QuerySnapshot<Map<String, dynamic>>) map,
    ) => q.snapshots().listen(
      (snap) => onDelta(map(snap)),
      onError: (Object e) =>
          debugPrint('Partner live sync [$name] denied/failed: $e'),
    );
    return [
      sub(
        'partners',
        db.collection('marketplace_partners'),
        (snap) => {
          'partners': snap.docs
              .map((d) => PartnerProfile.fromJson(d.data()))
              .toList(),
        },
      ),
      sub(
        'jobs',
        db
            .collection('marketplace_partner_jobs')
            .where('businessId', isEqualTo: businessId),
        (snap) => {
          'jobs': snap.docs.map((d) => PartnerJob.fromJson(d.data())).toList(),
        },
      ),
      sub(
        'reviews',
        db.collection('marketplace_partner_reviews'),
        (snap) => {
          'reviews': snap.docs
              .map((d) => PartnerReview.fromJson(d.data()))
              .toList(),
        },
      ),
      sub(
        'disputes',
        db
            .collection('marketplace_partner_disputes')
            .where('businessId', isEqualTo: businessId),
        (snap) => {
          'disputes': snap.docs
              .map((d) => PartnerDispute.fromJson(d.data()))
              .toList(),
        },
      ),
      sub(
        'notifications',
        db
            .collection('marketplace_partner_notifications')
            .where('recipientRole', isEqualTo: 'BUSINESS')
            .where('recipientId', isEqualTo: businessId),
        (snap) => {
          'notifications': snap.docs
              .map((d) => PartnerNotification.fromJson(d.data()))
              .toList(),
        },
      ),
      sub(
        'messages',
        db
            .collection('marketplace_partner_messages')
            .where('businessId', isEqualTo: businessId),
        (snap) => {
          'messages': snap.docs
              .map((d) => PartnerJobMessage.fromJson(d.data()))
              .toList(),
        },
      ),
    ];
  }
}
