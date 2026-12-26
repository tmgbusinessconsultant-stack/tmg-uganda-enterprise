import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../../models/supplier_model.dart';

class SupplierSession {
  final String token;
  final String supplierId;
  final String supplierCode;
  final String businessId;
  final String deviceId;
  final DateTime createdAt;
  DateTime lastActivityAt;
  final DateTime expiresAt;

  SupplierSession({
    required this.token,
    required this.supplierId,
    required this.supplierCode,
    required this.businessId,
    required this.deviceId,
    required this.createdAt,
    required this.lastActivityAt,
    required this.expiresAt,
  });

  bool isExpired([DateTime? now]) {
    final t = now ?? DateTime.now();
    if (t.isAfter(expiresAt)) {
      return true;
    }
    if (t.difference(lastActivityAt) >= const Duration(minutes: 30)) {
      return true;
    }
    return false;
  }

  void touch([DateTime? now]) {
    lastActivityAt = now ?? DateTime.now();
  }
}

class SupplierAuthResult {
  final bool success;
  final String? error;
  final SupplierModel? supplier;
  final SupplierSession? session;
  final bool requiresPinChange;
  final Duration? lockoutRemaining;

  const SupplierAuthResult({
    required this.success,
    this.error,
    this.supplier,
    this.session,
    this.requiresPinChange = false,
    this.lockoutRemaining,
  });
}

class SupplierAuthService {
  static const int maxFailedAttempts = 3;
  static const Duration lockoutDuration = Duration(minutes: 15);
  static const int maxAttemptsPerMinute = 5;
  static const Duration sessionMaxLifetime = Duration(hours: 24);
  static const Duration sessionInactivityLimit = Duration(minutes: 30);

  final Map<String, List<DateTime>> _accountAttemptTimestamps = {};
  final Map<String, List<DateTime>> _deviceAttemptTimestamps = {};
  final List<String> securityLogs = [];
  SupplierSession? _activeSession;

  SupplierSession? get activeSession {
    if (_activeSession != null && _activeSession!.isExpired()) {
      logout();
    }
    return _activeSession;
  }

  static String generateSalt([int byteLength = 16]) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String generateTemporaryPin() {
    final rng = Random.secure();
    while (true) {
      final candidate = (100000 + rng.nextInt(900000)).toString();
      if (validateNewPin(candidate) == null) {
        return candidate;
      }
    }
  }

  static String hashPin(String pin, String salt) {
    final normalized = '${salt.trim()}:${pin.trim()}';
    return sha256.convert(utf8.encode(normalized)).toString();
  }

  static bool verifyPin({
    required String plainPin,
    required String storedHash,
    required String storedSalt,
  }) {
    if (storedHash.isEmpty || storedSalt.isEmpty) return false;
    final computed = hashPin(plainPin, storedSalt);
    if (computed.length != storedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < computed.length; i++) {
      diff |= computed.codeUnitAt(i) ^ storedHash.codeUnitAt(i);
    }
    return diff == 0;
  }

  static String? validateNewPin(String newPin, {String supplierPhone = ''}) {
    final clean = newPin.trim();
    if (clean.length < 6 || !RegExp(r'^[0-9]+$').hasMatch(clean)) {
      return 'PIN must be at least 6 digits.';
    }
    const weakPins = {
      '123456',
      '654321',
      '000000',
      '111111',
      '222222',
      '333333',
      '444444',
      '555555',
      '666666',
      '777777',
      '888888',
      '999999',
    };
    if (weakPins.contains(clean)) {
      return 'Choose a stronger 6-digit PIN (avoid 123456 or repeated digits).';
    }
    final digitsOnlyPhone = supplierPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnlyPhone.length >= 6 &&
        digitsOnlyPhone.endsWith(clean.substring(clean.length - 6))) {
      return 'PIN cannot match the last 6 digits of your phone number.';
    }
    return null;
  }

  static bool isLocked(SupplierModel supplier, [DateTime? now]) {
    final t = now ?? DateTime.now();
    return supplier.lockedUntil != null && t.isBefore(supplier.lockedUntil!);
  }

  static Duration? lockoutRemaining(SupplierModel supplier, [DateTime? now]) {
    final t = now ?? DateTime.now();
    if (supplier.lockedUntil == null || !t.isBefore(supplier.lockedUntil!)) {
      return null;
    }
    return supplier.lockedUntil!.difference(t);
  }

  bool _isRateLimited(String accountKey, String deviceId, DateTime now) {
    final cutoff = now.subtract(const Duration(minutes: 1));
    final accList = (_accountAttemptTimestamps[accountKey] ?? [])
        .where((ts) => ts.isAfter(cutoff))
        .toList();
    final devList = (_deviceAttemptTimestamps[deviceId] ?? [])
        .where((ts) => ts.isAfter(cutoff))
        .toList();
    _accountAttemptTimestamps[accountKey] = accList;
    _deviceAttemptTimestamps[deviceId] = devList;
    return accList.length >= maxAttemptsPerMinute ||
        devList.length >= maxAttemptsPerMinute;
  }

  void _recordRateAttempt(String accountKey, String deviceId, DateTime now) {
    _accountAttemptTimestamps.putIfAbsent(accountKey, () => []).add(now);
    _deviceAttemptTimestamps.putIfAbsent(deviceId, () => []).add(now);
  }

  SupplierModel recordFailedAttempt(
    SupplierModel supplier, {
    DateTime? now,
    String deviceId = 'unknown',
  }) {
    final t = now ?? DateTime.now();
    final nextFails = supplier.failedAttempts + 1;
    if (nextFails >= maxFailedAttempts) {
      final until = t.add(lockoutDuration);
      securityLogs.add(
        '[${t.toIso8601String()}] LOCKOUT supplier=${supplier.id} device=$deviceId until=${until.toIso8601String()}',
      );
      return supplier.copyWith(failedAttempts: nextFails, lockedUntil: until);
    }
    securityLogs.add(
      '[${t.toIso8601String()}] FAILED_LOGIN supplier=${supplier.id} attempt=$nextFails/$maxFailedAttempts device=$deviceId',
    );
    return supplier.copyWith(failedAttempts: nextFails);
  }

  SupplierAuthResult login({
    required SupplierModel supplier,
    required String plainPin,
    required void Function(SupplierModel updated) onUpdateSupplier,
    String deviceId = 'device_default',
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    if (_isRateLimited(supplier.id, deviceId, t)) {
      securityLogs.add(
        '[${t.toIso8601String()}] RATE_LIMITED supplier=${supplier.id} device=$deviceId',
      );
      return const SupplierAuthResult(
        success: false,
        error: 'Too many login attempts. Please wait 1 minute and try again.',
      );
    }
    _recordRateAttempt(supplier.id, deviceId, t);
    if (supplier.status != SupplierAccountStatus.active) {
      securityLogs.add(
        '[${t.toIso8601String()}] BLOCKED_STATUS supplier=${supplier.id} status=${supplier.status}',
      );
      return SupplierAuthResult(
        success: false,
        error:
            'Supplier account is ${supplier.status}. Contact Owner to reactivate.',
      );
    }
    if (isLocked(supplier, t)) {
      final rem = lockoutRemaining(supplier, t)!;
      final mins = rem.inMinutes + (rem.inSeconds % 60 > 0 ? 1 : 0);
      return SupplierAuthResult(
        success: false,
        error:
            'Account locked due to 3 failed attempts. Try again in $mins minute(s).',
        lockoutRemaining: rem,
      );
    }
    var current = supplier;
    if (current.lockedUntil != null && !t.isBefore(current.lockedUntil!)) {
      current = current.copyWith(failedAttempts: 0, clearLockout: true);
    }
    final ok = verifyPin(
      plainPin: plainPin,
      storedHash: current.pinHash,
      storedSalt: current.pinSalt,
    );
    if (!ok) {
      final updated = recordFailedAttempt(current, now: t, deviceId: deviceId);
      onUpdateSupplier(updated);
      final rem = lockoutRemaining(updated, t);
      if (rem != null) {
        return SupplierAuthResult(
          success: false,
          error: 'Account locked for 15 minutes after 3 failed PIN attempts.',
          supplier: updated,
          lockoutRemaining: rem,
        );
      }
      final left = maxFailedAttempts - updated.failedAttempts;
      return SupplierAuthResult(
        success: false,
        error: 'Invalid PIN. $left attempt(s) remaining before 15-minute lock.',
        supplier: updated,
      );
    }
    final cleaned = current.copyWith(
      failedAttempts: 0,
      clearLockout: true,
      deviceId: deviceId,
    );
    onUpdateSupplier(cleaned);
    final session = SupplierSession(
      token: 'sess_${generateSalt(24)}',
      supplierId: cleaned.id,
      supplierCode: cleaned.supplierCode,
      businessId: cleaned.businessId,
      deviceId: deviceId,
      createdAt: t,
      lastActivityAt: t,
      expiresAt: t.add(sessionMaxLifetime),
    );
    _activeSession = session;
    securityLogs.add(
      '[${t.toIso8601String()}] LOGIN_SUCCESS supplier=${cleaned.id} device=$deviceId mustChangePin=${cleaned.mustChangePin}',
    );
    return SupplierAuthResult(
      success: true,
      supplier: cleaned,
      session: session,
      requiresPinChange: cleaned.mustChangePin,
    );
  }

  SupplierAuthResult changePin({
    required SupplierModel supplier,
    required String currentPlainPin,
    required String newPlainPin,
    required void Function(SupplierModel updated) onUpdateSupplier,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    if (!verifyPin(
      plainPin: currentPlainPin,
      storedHash: supplier.pinHash,
      storedSalt: supplier.pinSalt,
    )) {
      return const SupplierAuthResult(
        success: false,
        error: 'Current PIN is incorrect.',
      );
    }
    if (currentPlainPin.trim() == newPlainPin.trim()) {
      return const SupplierAuthResult(
        success: false,
        error: 'New PIN must be different from initial PIN.',
      );
    }
    final policyErr = validateNewPin(
      newPlainPin,
      supplierPhone: supplier.phone,
    );
    if (policyErr != null) {
      return SupplierAuthResult(success: false, error: policyErr);
    }
    final newSalt = generateSalt();
    final newHash = hashPin(newPlainPin, newSalt);
    final updated = supplier.copyWith(
      pinHash: newHash,
      pinSalt: newSalt,
      mustChangePin: false,
      failedAttempts: 0,
      clearLockout: true,
    );
    onUpdateSupplier(updated);
    securityLogs.add(
      '[${t.toIso8601String()}] PIN_CHANGED supplier=${supplier.id}',
    );
    return SupplierAuthResult(
      success: true,
      supplier: updated,
      session: _activeSession,
      requiresPinChange: false,
    );
  }

  void logout({void Function()? onClearSupplierCache}) {
    if (_activeSession != null) {
      securityLogs.add(
        '[${DateTime.now().toIso8601String()}] LOGOUT supplier=${_activeSession!.supplierId}',
      );
    }
    _activeSession = null;
    onClearSupplierCache?.call();
  }
}
