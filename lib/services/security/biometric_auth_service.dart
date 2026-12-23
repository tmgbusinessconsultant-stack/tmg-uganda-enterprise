import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:local_auth/local_auth.dart';

class SavedBiometricProfile {
  const SavedBiometricProfile({
    required this.displayName,
    required this.role,
    required this.identifier,
    this.pin = '',
    this.companyPhone = '',
    this.branchId = '',
    this.workerId = '',
  });
  final String displayName;
  final String role;
  final String identifier;
  final String pin;
  final String companyPhone;
  final String branchId;
  final String workerId;

  /// Never persists plaintext PINs to disk.
  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'role': role,
    'identifier': identifier,
    'companyPhone': companyPhone,
    'branchId': branchId,
    'workerId': workerId,
  };

  factory SavedBiometricProfile.fromJson(Map<String, dynamic> m) {
    return SavedBiometricProfile(
      displayName: (m['displayName'] ?? 'TMG User').toString(),
      role: (m['role'] ?? 'BOSS').toString(),
      identifier: (m['identifier'] ?? '').toString(),
      pin: '',
      companyPhone: (m['companyPhone'] ?? '').toString(),
      branchId: (m['branchId'] ?? '').toString(),
      workerId: (m['workerId'] ?? '').toString(),
    );
  }
}

class BiometricAuthService {
  static const String _boxName = 'tmg_biometric_vault_v1';
  static final LocalAuthentication _auth = LocalAuthentication();
  static SavedBiometricProfile? _cachedProfile;
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final raw = box.get('lastProfile');
      if (raw is String && raw.isNotEmpty) {
        final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        final hadLegacyPin = (decoded['pin'] ?? '').toString().isNotEmpty;
        _cachedProfile = SavedBiometricProfile.fromJson(decoded);
        if (hadLegacyPin) {
          // Scrub legacy plaintext PIN from disk immediately
          await box.put('lastProfile', jsonEncode(_cachedProfile!.toJson()));
        }
      }
    } catch (_) {}
    _loaded = true;
  }

  static SavedBiometricProfile? get savedProfile => _cachedProfile;

  static Future<void> rememberProfile(SavedBiometricProfile profile) async {
    if (profile.identifier.trim().isEmpty && profile.workerId.trim().isEmpty) {
      return;
    }
    final sanitized = SavedBiometricProfile(
      displayName: profile.displayName,
      role: profile.role,
      identifier: profile.identifier,
      pin: '',
      companyPhone: profile.companyPhone,
      branchId: profile.branchId,
      workerId: profile.workerId,
    );
    _cachedProfile = sanitized;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.put('lastProfile', jsonEncode(sanitized.toJson()));
    } catch (_) {}
  }

  static Future<void> clearProfile() async {
    _cachedProfile = null;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.delete('lastProfile');
    } catch (_) {}
  }

  static Future<bool> isBiometricHardwareAvailable() async {
    if (kIsWeb) return false;
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final supported = await _auth.isDeviceSupported();
      return canCheck || supported;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticateUser({
    String reason = 'Verify your Fingerprint or Face ID to unlock TMG',
  }) async {
    if (kIsWeb) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
      );
    } catch (_) {
      return false;
    }
  }
}
