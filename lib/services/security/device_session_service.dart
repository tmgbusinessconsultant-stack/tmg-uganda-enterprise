import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TrustedDeviceRecord {
  final String deviceId;
  final String platform;
  final String actorName;
  final String actorRole;
  final String branchId;
  final DateTime lastLoginUtc;
  final bool revoked;
  final int riskScore;

  const TrustedDeviceRecord({
    required this.deviceId,
    required this.platform,
    required this.actorName,
    required this.actorRole,
    required this.branchId,
    required this.lastLoginUtc,
    required this.revoked,
    this.riskScore = 0,
  });

  factory TrustedDeviceRecord.fromMap(String id, Map<String, dynamic> map) => TrustedDeviceRecord(
        deviceId: id,
        platform: map['platform']?.toString() ?? 'Unknown',
        actorName: map['actorName']?.toString() ?? 'User',
        actorRole: map['actorRole']?.toString() ?? 'CASHIER',
        branchId: map['branchId']?.toString() ?? 'ALL',
        lastLoginUtc: DateTime.tryParse(map['lastLoginUtc']?.toString() ?? '') ?? DateTime.now().toUtc(),
        revoked: map['revoked'] == true,
        riskScore: (map['riskScore'] as num?)?.toInt() ?? 0,
      );
}

class DeviceSessionService {
  static const _prefsDeviceIdKey = 'tmg_trusted_device_id_v1';
  static const _prefsFailedPinCountKey = 'tmg_failed_pin_attempts_v1';
  static const _prefsLockUntilKey = 'tmg_pin_lock_until_ms_v1';

  static String detectPlatformLabel() {
    if (kIsWeb) return 'Web Browser';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android';
      case TargetPlatform.iOS:
        return 'iPhone / iPad';
      case TargetPlatform.windows:
        return 'Windows Desktop';
      case TargetPlatform.macOS:
        return 'macOS';
      case TargetPlatform.linux:
        return 'Linux';
      default:
        return 'Unknown Device';
    }
  }

  static String? _fallbackDeviceId;
  static Future<String> getOrCreateDeviceId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getString(_prefsDeviceIdKey);
      if (existing != null && existing.isNotEmpty) return existing;
      final rng = Random.secure();
      final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
      final generated = 'dev_${sha256.convert(bytes).toString().substring(0, 20)}';
      await prefs.setString(_prefsDeviceIdKey, generated);
      return generated;
    } catch (_) {
      final rng = Random.secure();
      final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
      _fallbackDeviceId ??= 'dev_${sha256.convert(bytes).toString().substring(0, 20)}';
      return _fallbackDeviceId!;
    }
  }

  /// Generates a salted SHA-256 hash so raw PINs are never persisted in cloud docs
  static String hashPinWithSalt({required String pin, required String salt}) {
    final normalized = '${salt.trim()}:${pin.trim()}';
    return sha256.convert(utf8.encode(normalized)).toString();
  }

  static bool verifyPinHash({
    required String inputPin,
    required String salt,
    required String expectedHash,
  }) {
    return hashPinWithSalt(pin: inputPin, salt: salt) == expectedHash;
  }

  /// Enforces 5-attempt lockout on PIN entry
  static Future<String?> checkPinLockout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lockUntilMs = prefs.getInt(_prefsLockUntilKey) ?? 0;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (lockUntilMs > nowMs) {
        final secsLeft = ((lockUntilMs - nowMs) / 1000).ceil();
        return 'Too many failed PIN attempts. Try again in ${secsLeft}s.';
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> recordPinAttemptResult({required bool success}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (success) {
        await prefs.setInt(_prefsFailedPinCountKey, 0);
        await prefs.remove(_prefsLockUntilKey);
        return;
      }
      final nextCount = (prefs.getInt(_prefsFailedPinCountKey) ?? 0) + 1;
      await prefs.setInt(_prefsFailedPinCountKey, nextCount);
      if (nextCount >= 5) {
        final lockMs = DateTime.now().add(const Duration(minutes: 5)).millisecondsSinceEpoch;
        await prefs.setInt(_prefsLockUntilKey, lockMs);
        await prefs.setInt(_prefsFailedPinCountKey, 0);
      }
    } catch (_) {}
  }

  static Future<void> registerCurrentDevice({
    required String businessId,
    required String actorName,
    required String actorRole,
    required String branchId,
  }) async {
    if (Firebase.apps.isEmpty || businessId.isEmpty) return;
    try {
      final deviceId = await getOrCreateDeviceId();
      final db = FirebaseFirestore.instance;
      await db
          .collection('businesses')
          .doc(businessId)
          .collection('trusted_devices')
          .doc(deviceId)
          .set({
        'deviceId': deviceId,
        'businessId': businessId,
        'platform': detectPlatformLabel(),
        'actorName': actorName,
        'actorRole': actorRole,
        'branchId': branchId,
        'lastLoginUtc': DateTime.now().toUtc().toIso8601String(),
        'revoked': false,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Future<void> revokeDevice({
    required String businessId,
    required String targetDeviceId,
    required String revokedBy,
  }) async {
    if (Firebase.apps.isEmpty || businessId.isEmpty || targetDeviceId.isEmpty) return;
    final db = FirebaseFirestore.instance;
    final bizRef = db.collection('businesses').doc(businessId);
    final batch = db.batch();
    batch.set(
      bizRef.collection('trusted_devices').doc(targetDeviceId),
      {
        'revoked': true,
        'revokedBy': revokedBy,
        'revokedAtUtc': DateTime.now().toUtc().toIso8601String(),
      },
      SetOptions(merge: true),
    );
    batch.set(
      bizRef.collection('security_events').doc(),
      {
        'eventType': 'DEVICE_REVOKED',
        'businessId': businessId,
        'targetDeviceId': targetDeviceId,
        'revokedBy': revokedBy,
        'timestampUtc': DateTime.now().toUtc().toIso8601String(),
      },
    );
    await batch.commit();
  }

  static Stream<bool> watchCurrentDeviceRevoked({
    required String businessId,
    required String deviceId,
  }) {
    if (Firebase.apps.isEmpty || businessId.isEmpty || deviceId.isEmpty) {
      return Stream<bool>.value(false);
    }
    return FirebaseFirestore.instance
        .collection('businesses')
        .doc(businessId)
        .collection('trusted_devices')
        .doc(deviceId)
        .snapshots()
        .map((snap) => snap.exists && (snap.data()?['revoked'] == true));
  }
}
