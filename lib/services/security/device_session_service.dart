import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase/firebase_auth_guard.dart';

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

  factory TrustedDeviceRecord.fromMap(String id, Map<String, dynamic> map) =>
      TrustedDeviceRecord(
        deviceId: id,
        platform: map['platform']?.toString() ?? 'Unknown',
        actorName: map['actorName']?.toString() ?? 'User',
        actorRole: map['actorRole']?.toString() ?? 'CASHIER',
        branchId: map['branchId']?.toString() ?? 'ALL',
        lastLoginUtc:
            DateTime.tryParse(map['lastLoginUtc']?.toString() ?? '') ??
            DateTime.now().toUtc(),
        revoked: map['revoked'] == true,
        riskScore: (map['riskScore'] as num?)?.toInt() ?? 0,
      );
}

class DeviceSessionService {
  static const _functionsBaseUrl = String.fromEnvironment(
    'TMG_FUNCTIONS_BASE_URL',
    defaultValue: 'https://tmg-render-backend.onrender.com',
  );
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

  static String detectLocationSummary({String fallbackCountry = ''}) {
    final now = DateTime.now();
    final offset = now.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final hrs = offset.inHours.abs().toString().padLeft(2, '0');
    final mins = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
    final utcTag = 'UTC$sign$hrs:$mins';
    final tzName = now.timeZoneName.trim();
    final locale = PlatformDispatcher.instance.locale;
    final region = (locale.countryCode ?? '').trim().isNotEmpty
        ? locale.countryCode!.trim().toUpperCase()
        : fallbackCountry.trim().toUpperCase();
    final regionLabel = switch (region) {
      'QA' => 'Doha, Qatar (QA)',
      'UG' => 'Kampala, Uganda (UG)',
      'AE' => 'Dubai, UAE (AE)',
      'SA' => 'Riyadh, Saudi Arabia (SA)',
      'KE' => 'Nairobi, Kenya (KE)',
      'US' => 'United States (US)',
      'GB' => 'United Kingdom (GB)',
      _ => region.isNotEmpty ? 'Region: $region' : 'Local Workstation',
    };
    return tzName.isNotEmpty
        ? '$regionLabel • $tzName ($utcTag)'
        : '$regionLabel ($utcTag)';
  }

  static String? _fallbackDeviceId;
  static Future<String> getOrCreateDeviceId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getString(_prefsDeviceIdKey);
      if (existing != null && existing.isNotEmpty) return existing;
      final rng = Random.secure();
      final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
      final generated =
          'dev_${sha256.convert(bytes).toString().substring(0, 20)}';
      await prefs.setString(_prefsDeviceIdKey, generated);
      return generated;
    } catch (_) {
      final rng = Random.secure();
      final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
      _fallbackDeviceId ??=
          'dev_${sha256.convert(bytes).toString().substring(0, 20)}';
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
        final lockMs = DateTime.now()
            .add(const Duration(minutes: 5))
            .millisecondsSinceEpoch;
        await prefs.setInt(_prefsLockUntilKey, lockMs);
        await prefs.setInt(_prefsFailedPinCountKey, 0);
      }
    } catch (_) {}
  }

  static Future<String> registerCurrentDevice({
    required String businessId,
    required String actorId,
    required String actorPin,
    required String branchId,
  }) async {
    if (businessId.isEmpty) {
      throw ArgumentError.value(businessId, 'businessId', 'Must not be empty.');
    }
    if (actorId.trim().isEmpty ||
        !RegExp(r'^\d{4,12}$').hasMatch(actorPin.trim())) {
      throw ArgumentError('A valid local actor ID and PIN are required.');
    }
    if (FirebaseAuthGuard.currentUser == null ||
        FirebaseAuthGuard.currentUser!.isAnonymous) {
      throw StateError(
        'A verified cloud identity is required for actor authentication.',
      );
    }
    final deviceId = await getOrCreateDeviceId();
    final response = await _postFunction('issueTenantSession', {
      'businessId': businessId,
      'actorId': actorId,
      'actorPin': actorPin.trim(),
      'deviceId': deviceId,
      'branchId': branchId,
      'platform': detectPlatformLabel(),
    });
    final customToken = response['customToken'];
    if (customToken is! String || customToken.isEmpty) {
      throw StateError(
        'Tenant security endpoint did not issue an actor session.',
      );
    }
    final signedIn = await FirebaseAuth.instance.signInWithCustomToken(
      customToken,
    );
    final claims = await signedIn.user?.getIdTokenResult(true);
    if (claims?.claims?['actorSession'] != true ||
        claims?.claims?['businessId'] != businessId ||
        claims?.claims?['branchId'] != branchId) {
      await FirebaseAuth.instance.signOut();
      throw StateError(
        'The issued cloud session does not match the local actor scope.',
      );
    }
    final role = claims?.claims?['role'];
    if (role is! String || role.isEmpty) {
      await FirebaseAuth.instance.signOut();
      throw StateError(
        'The issued cloud session has no server-authorized role.',
      );
    }
    return role;
  }

  static Future<void> syncTenantActors({
    required String businessId,
    required List<Map<String, dynamic>> actors,
  }) async {
    for (var start = 0; start < actors.length; start += 200) {
      await _postFunction('syncTenantActors', {
        'businessId': businessId,
        'actors': actors.skip(start).take(200).toList(),
      });
    }
  }

  static Future<void> revokeDevice({
    required String businessId,
    required String targetDeviceId,
    required String revokedBy,
  }) async {
    final user = FirebaseAuthGuard.currentUser;
    final claims =
        (await user?.getIdTokenResult())?.claims ?? const <String, dynamic>{};
    if (user == null ||
        user.isAnonymous ||
        claims['actorSession'] != true ||
        claims['businessId'] != businessId ||
        businessId.isEmpty ||
        targetDeviceId.isEmpty) {
      throw StateError(
        'An active tenant actor and target device are required.',
      );
    }
    if (revokedBy.trim().isEmpty) {
      throw ArgumentError.value(revokedBy, 'revokedBy', 'Must not be empty.');
    }
    await _postFunction('revokeTenantDevice', {
      'businessId': businessId,
      'targetDeviceId': targetDeviceId,
    });
  }

  static Future<Map<String, dynamic>> _postFunction(
    String functionName,
    Map<String, dynamic> body,
  ) async {
    final baseUri = Uri.tryParse(_functionsBaseUrl.trim());
    if (baseUri == null ||
        !baseUri.hasAuthority ||
        baseUri.hasQuery ||
        baseUri.hasFragment ||
        (baseUri.scheme != 'https' && baseUri.scheme != 'http') ||
        (baseUri.scheme == 'http' &&
            !const {'localhost', '127.0.0.1'}.contains(baseUri.host))) {
      throw StateError('Tenant security endpoint configuration is invalid.');
    }
    final user = FirebaseAuthGuard.currentUser;
    final token = await user?.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw StateError('Could not obtain a verified Firebase identity token.');
    }
    final endpoint = Uri.parse(
      '${baseUri.toString().replaceFirst(RegExp(r'/+$'), '')}/$functionName',
    );
    final response = await http.post(
      endpoint,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw StateError(
        'Tenant security endpoint returned an invalid response.',
      );
    }
    var message = 'Tenant security request failed.';
    try {
      final payload = jsonDecode(response.body);
      if (payload is Map && payload['error'] is String) {
        message = payload['error'] as String;
      }
    } on FormatException {
      message = 'Tenant security endpoint returned an invalid response.';
    }
    throw StateError(message);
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
