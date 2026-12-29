import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'pin_security_service.dart';

class PinPolicyService {
  static const String _legacyStaticSalt = 'TMG_PIN_SHA256_SALT_V1';

  static String hashPin(String rawPin) {
    final clean = rawPin.trim();
    if (clean.startsWith('pbkdf2:') || clean.startsWith('sha256:')) {
      return clean;
    }
    final cred = PinSecurityService.createCredential(clean);
    return 'pbkdf2:${cred.iterations}:${cred.salt}:${cred.hash}';
  }

  static bool verifyPin(String enteredPin, String storedPinOrHash) {
    final cleanEntered = enteredPin.trim();
    final cleanStored = storedPinOrHash.trim();
    if (cleanEntered.isEmpty || cleanStored.isEmpty) return false;
    if (cleanStored.startsWith('pbkdf2:')) {
      final parts = cleanStored.split(':');
      if (parts.length == 4) {
        final iter =
            int.tryParse(parts[1]) ?? PinSecurityService.defaultIterations;
        return PinSecurityService.verifyPin(
          cleanEntered,
          hash: parts[3],
          salt: parts[2],
          iterations: iter,
        );
      }
      return false;
    }
    if (cleanStored.startsWith('sha256:')) {
      final legacyDigest = sha256
          .convert(utf8.encode('$_legacyStaticSalt:$cleanEntered'))
          .toString();
      return 'sha256:$legacyDigest' == cleanStored;
    }
    return cleanEntered == cleanStored;
  }

  static const Set<String> blockedPins = {
    '0000',
    '1111',
    '2222',
    '3333',
    '4444',
    '5555',
    '6666',
    '7777',
    '8888',
    '9999',
    '1234',
    '4321',
    '0123',
    '3210',
  };

  static String? validatePin(String rawPin, {String roleLabel = 'PIN'}) {
    final pin = rawPin.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      return '$roleLabel must be exactly 4 digits (0-9).';
    }
    if (blockedPins.contains(pin)) {
      return '$roleLabel "$pin" is blocked for security. Choose a non-sequential, non-repeated 4-digit PIN.';
    }
    if (pin.split('').toSet().length == 1) {
      return '$roleLabel cannot repeat the same digit four times.';
    }
    final d = pin.codeUnits.map((c) => c - 48).toList();
    final isAsc = d[1] == d[0] + 1 && d[2] == d[1] + 1 && d[3] == d[2] + 1;
    final isDesc = d[1] == d[0] - 1 && d[2] == d[1] - 1 && d[3] == d[2] - 1;
    if (isAsc || isDesc) {
      return '$roleLabel cannot be a sequential number like $pin.';
    }
    return null;
  }

  static String? validateBossAndWorkerPins({
    required String bossPin,
    required String workerPin,
  }) {
    final bossErr = validatePin(bossPin, roleLabel: 'Owner PIN');
    if (bossErr != null) return bossErr;
    final workerErr = validatePin(workerPin, roleLabel: 'Worker PIN');
    if (workerErr != null) return workerErr;
    if (bossPin.trim() == workerPin.trim()) {
      return 'Worker PIN must be different from Owner PIN for security.';
    }
    return null;
  }
}
