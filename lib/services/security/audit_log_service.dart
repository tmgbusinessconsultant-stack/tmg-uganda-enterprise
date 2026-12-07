import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:hive_flutter/hive_flutter.dart';

class AuditEvents {
  static const String businessCreated = 'BUSINESS_CREATED';
  static const String onboardingCompleted = 'ONBOARDING_COMPLETED';
  static const String bossRegistered = 'BOSS_REGISTERED';
  static const String workerCreated = 'WORKER_CREATED';
  static const String firstProductCreated = 'FIRST_PRODUCT_CREATED';
  static const String firstLogin = 'FIRST_LOGIN';
  static const String userLogin = 'USER_LOGIN';
  static const String ssoLogin = 'SSO_LOGIN';
  static const String passwordChange = 'PASSWORD_CHANGE';
  static const String roleChange = 'ROLE_CHANGE';
  static const String mfaPolicyUpdated = 'MFA_POLICY_UPDATED';
  static const String sessionRevoked = 'SESSION_REVOKED';
  static const String deviceTrusted = 'DEVICE_TRUSTED';
  static const String pinChanged = 'PIN_CHANGED';
  static const String businessUpdated = 'BUSINESS_UPDATED';
  static const String currencyChanged = 'CURRENCY_CHANGED';
  static const String businessProfileChanged = 'BUSINESS_PROFILE_CHANGED';
  static const String saleCompleted = 'SALE_COMPLETED';
  static const String saleCreated = 'SALE_CREATED';
  static const String invoiceDeleted = 'INVOICE_DELETED';
  static const String receiptEdited = 'RECEIPT_EDITED';
  static const String documentExported = 'DOCUMENT_EXPORTED';
  static const String documentApproved = 'DOCUMENT_APPROVED';
  static const String paymentVerified = 'PAYMENT_VERIFIED';
  static const String workerAdded = 'WORKER_ADDED';
  static const String workerRemoved = 'WORKER_REMOVED';
  static const String settingsChanged = 'SETTINGS_CHANGED';
  static const String pinSuccess = 'PIN_SUCCESS';
  static const String pinFailed = 'PIN_FAILED';
  static const String pinLocked = 'PIN_LOCKED';
  static const String pinReset = 'PIN_RESET';
  static const String saleVoided = 'SALE_VOIDED';
  static const String discountApplied = 'DISCOUNT_APPLIED';
  static const String cartCleared = 'CART_CLEARED';
  static const String itemCreated = 'ITEM_CREATED';
  static const String itemUpdated = 'ITEM_UPDATED';
  static const String itemDeleted = 'ITEM_DELETED';
  static const String priceChanged = 'PRICE_CHANGED';
  static const String paymentSubmitted = 'PAYMENT_SUBMITTED';
  static const String paymentRejected = 'PAYMENT_REJECTED';
  static const String planUpgraded = 'PLAN_UPGRADED';
  static const String sellerVerified = 'SELLER_VERIFIED';
  static const String sellerSuspended = 'SELLER_SUSPENDED';
  static const String sellerRejected = 'SELLER_REJECTED';
  static const String listingApproved = 'LISTING_APPROVED';
  static const String listingRejected = 'LISTING_REJECTED';
  static const String listingSuspended = 'LISTING_SUSPENDED';
  static const String saleRefunded = 'SALE_REFUNDED';
  static const String backupCreated = 'BACKUP_CREATED';
  static const String backupVerified = 'BACKUP_VERIFIED';
  static const String backupRestoreStarted = 'BACKUP_RESTORE_STARTED';
  static const String backupRestoreCompleted = 'BACKUP_RESTORE_COMPLETED';
  static const String backupRestoreFailed = 'BACKUP_RESTORE_FAILED';
  static const String websiteExported = 'WEBSITE_EXPORTED';
  static const String websitePublished = 'WEBSITE_PUBLISHED';
  static const String domainVerified = 'CUSTOM_DOMAIN_DNS_VERIFIED';
}

class AuditLogEntry {
  final String id;
  final DateTime timestamp;
  final String actorRole;
  final String actorName;
  final String businessId;
  final String action;
  final String details;
  final String prevHash;
  final String entryHash;

  const AuditLogEntry({
    required this.id,
    required this.timestamp,
    required this.actorRole,
    required this.actorName,
    required this.businessId,
    required this.action,
    required this.details,
    this.prevHash = 'GENESIS',
    this.entryHash = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'actorRole': actorRole,
    'actorName': actorName,
    'businessId': businessId,
    'action': action,
    'details': details,
    'prevHash': prevHash,
    'entryHash': entryHash,
  };

  factory AuditLogEntry.fromJson(Map<String, dynamic> map) => AuditLogEntry(
    id: (map['id'] ?? '').toString(),
    timestamp:
        DateTime.tryParse((map['timestamp'] ?? '').toString()) ??
        DateTime.now(),
    actorRole: (map['actorRole'] ?? 'SYSTEM').toString(),
    actorName: (map['actorName'] ?? 'System').toString(),
    businessId: (map['businessId'] ?? 'GLOBAL').toString(),
    action: (map['action'] ?? '').toString(),
    details: (map['details'] ?? '').toString(),
    prevHash: (map['prevHash'] ?? 'GENESIS').toString(),
    entryHash: (map['entryHash'] ?? '').toString(),
  );
}

class AuditLogService {
  static const String boxName = 'tmg_audit_logs';
  static final List<AuditLogEntry> _memoryFallback = [];
  static int _seq = 0;

  static Future<Box?> openBox() async {
    try {
      if (Hive.isBoxOpen(boxName)) return Hive.box(boxName);
      final home = (Hive as dynamic).homePath;
      if (home == null) return null;
      return await Hive.openBox(boxName);
    } catch (_) {
      return null;
    }
  }

  static String _computeHash({
    required String id,
    required DateTime timestamp,
    required String actorRole,
    required String actorName,
    required String businessId,
    required String action,
    required String details,
    required String prevHash,
  }) {
    final payload =
        '$id|${timestamp.toUtc().toIso8601String()}|$actorRole|$actorName|$businessId|$action|$details|$prevHash';
    return sha256.convert(utf8.encode(payload)).toString();
  }

  static Future<bool> verifyChainIntegrity({String? businessId}) async {
    final entries = await all(businessId: businessId);
    final chronological = entries.reversed.toList();
    String expectedPrev = 'GENESIS';
    for (final e in chronological) {
      if (e.entryHash.isEmpty) continue;
      if (e.prevHash != expectedPrev) return false;
      final recomputed = _computeHash(
        id: e.id,
        timestamp: e.timestamp,
        actorRole: e.actorRole,
        actorName: e.actorName,
        businessId: e.businessId,
        action: e.action,
        details: e.details,
        prevHash: e.prevHash,
      );
      if (recomputed != e.entryHash) return false;
      expectedPrev = e.entryHash;
    }
    return true;
  }

  static Future<void> _recordQueue = Future<void>.value();

  static Future<AuditLogEntry> record({
    required String actorRole,
    required String actorName,
    required String businessId,
    required String action,
    required String details,
  }) {
    _seq++;
    final syncId = 'aud${DateTime.now().microsecondsSinceEpoch}_$_seq';
    final syncNow = DateTime.now();
    final syncPrev = _memoryFallback.isNotEmpty
        ? _memoryFallback.first.entryHash
        : 'GENESIS';
    final syncHash = _computeHash(
      id: syncId,
      timestamp: syncNow,
      actorRole: actorRole,
      actorName: actorName,
      businessId: businessId,
      action: action,
      details: details,
      prevHash: syncPrev,
    );
    final syncEntry = AuditLogEntry(
      id: syncId,
      timestamp: syncNow,
      actorRole: actorRole,
      actorName: actorName,
      businessId: businessId,
      action: action,
      details: details,
      prevHash: syncPrev,
      entryHash: syncHash,
    );
    _memoryFallback.insert(0, syncEntry);
    if (_memoryFallback.length > 1000) _memoryFallback.removeLast();

    final next = _recordQueue.then((_) async {
      final existing = await _readAllInternal(businessId: businessId);
      final prevHash =
          existing.isNotEmpty && existing.first.entryHash.isNotEmpty
          ? existing.first.entryHash
          : 'GENESIS';
      final id = 'aud${DateTime.now().microsecondsSinceEpoch}_$_seq';
      final now = DateTime.now();
      final entryHash = _computeHash(
        id: id,
        timestamp: now,
        actorRole: actorRole,
        actorName: actorName,
        businessId: businessId,
        action: action,
        details: details,
        prevHash: prevHash,
      );
      final entry = AuditLogEntry(
        id: id,
        timestamp: now,
        actorRole: actorRole,
        actorName: actorName,
        businessId: businessId,
        action: action,
        details: details,
        prevHash: prevHash,
        entryHash: entryHash,
      );
      _memoryFallback.insert(0, entry);
      if (_memoryFallback.length > 1000) _memoryFallback.removeLast();
      final box = await openBox();
      if (box != null && !box.containsKey(entry.id)) {
        await box.put(entry.id, jsonEncode(entry.toJson()));
      }
      return entry;
    });
    _recordQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  static Future<List<AuditLogEntry>> all({String? businessId}) async {
    return _readAllInternal(businessId: businessId);
  }

  static Future<List<AuditLogEntry>> _readAllInternal({
    String? businessId,
  }) async {
    final box = await openBox();
    final byId = <String, AuditLogEntry>{};
    if (box != null && box.isNotEmpty) {
      for (final raw in box.values) {
        try {
          final parsed = AuditLogEntry.fromJson(
            Map<String, dynamic>.from(jsonDecode(raw) as Map),
          );
          byId[parsed.id] = parsed;
        } catch (_) {}
      }
    }
    for (final mem in _memoryFallback) {
      byId.putIfAbsent(mem.id, () => mem);
    }
    final items = byId.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    if (businessId != null && businessId.isNotEmpty) {
      return items.where((e) => e.businessId == businessId).toList();
    }
    return items;
  }

  static Future<String> exportAuditJson({String? businessId}) async {
    final list = await all(businessId: businessId);
    return const JsonEncoder.withIndent('  ')
        .convert(list.map((e) => e.toJson()).toList());
  }

  static Future<String> exportLogsJson({String? businessId}) =>
      exportAuditJson(businessId: businessId);

  static Future<List<AuditLogEntry>> recentLogs({
    int limit = 150,
    String? businessId,
  }) async {
    final map = <String, AuditLogEntry>{};
    for (final e in _memoryFallback) {
      map[e.id] = e;
    }
    final box = await openBox();
    if (box != null) {
      for (final raw in box.values) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            final entry = AuditLogEntry.fromJson(decoded);
            map[entry.id] = entry;
          }
        } catch (_) {}
      }
    }
    final sorted = map.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final scoped = (businessId != null && businessId.isNotEmpty)
        ? sorted.where((e) => e.businessId == businessId).toList()
        : sorted;
    return scoped.take(limit).toList();
  }
}
