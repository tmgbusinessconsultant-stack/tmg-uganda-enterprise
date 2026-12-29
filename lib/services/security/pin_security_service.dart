import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class PinCredential {
  final String hash;
  final String salt;
  final int iterations;
  final String algorithm;
  final int algorithmVersion;

  const PinCredential({
    required this.hash,
    required this.salt,
    this.iterations = PinSecurityService.defaultIterations,
    this.algorithm = PinSecurityService.defaultAlgorithm,
    this.algorithmVersion = PinSecurityService.currentAlgorithmVersion,
  });

  bool get isValid => hash.isNotEmpty && salt.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'hash': hash,
    'salt': salt,
    'iterations': iterations,
    'algorithm': algorithm,
    'algorithmVersion': algorithmVersion,
  };

  factory PinCredential.fromJson(Map<String, dynamic> json) {
    return PinCredential(
      hash: (json['hash'] ?? '').toString(),
      salt: (json['salt'] ?? '').toString(),
      iterations:
          (json['iterations'] as num?)?.toInt() ??
          PinSecurityService.defaultIterations,
      algorithm: (json['algorithm'] ?? PinSecurityService.defaultAlgorithm)
          .toString(),
      algorithmVersion: (json['algorithmVersion'] as num?)?.toInt() ?? 1,
    );
  }
}

class PinSecurityService {
  static const String defaultAlgorithm = 'pbkdf2_hmac_sha256_v1';
  static const int currentAlgorithmVersion = 1;
  static const int defaultIterations = 120000;
  static const int testFastIterations = 1000;
  static const int _dkLen = 32;

  static String generateSaltHex([int byteLength = 16]) {
    final rng = Random.secure();
    final bytes = Uint8List(byteLength);
    for (var i = 0; i < byteLength; i++) {
      bytes[i] = rng.nextInt(256);
    }
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static PinCredential createCredential(
    String plainPin, {
    int iterations = defaultIterations,
    String? saltOverride,
  }) {
    final clean = plainPin.trim();
    final salt = saltOverride ?? generateSaltHex();
    final derived = _pbkdf2HmacSha256(
      password: utf8.encode(clean),
      salt: utf8.encode(salt),
      iterations: iterations,
      dkLen: _dkLen,
    );
    final hexHash = derived
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return PinCredential(
      hash: hexHash,
      salt: salt,
      iterations: iterations,
      algorithm: defaultAlgorithm,
      algorithmVersion: currentAlgorithmVersion,
    );
  }

  static bool verifyPin(
    String candidatePin, {
    required String? hash,
    required String? salt,
    int iterations = defaultIterations,
    String? legacyPlainPin,
  }) {
    final cleanCandidate = candidatePin.trim();
    if (cleanCandidate.isEmpty) return false;

    if (hash != null && hash.isNotEmpty && salt != null && salt.isNotEmpty) {
      final computed = createCredential(
        cleanCandidate,
        iterations: iterations > 0 ? iterations : defaultIterations,
        saltOverride: salt,
      );
      return _constantTimeEquals(computed.hash, hash);
    }

    if (legacyPlainPin != null && legacyPlainPin.trim().isNotEmpty) {
      return _constantTimeEquals(cleanCandidate, legacyPlainPin.trim());
    }

    return false;
  }

  static bool needsRehash(PinCredential cred) {
    return cred.algorithm != defaultAlgorithm ||
        cred.algorithmVersion < currentAlgorithmVersion ||
        cred.iterations < defaultIterations;
  }

  static Uint8List _pbkdf2HmacSha256({
    required List<int> password,
    required List<int> salt,
    required int iterations,
    required int dkLen,
  }) {
    final hmac = Hmac(sha256, password);
    const hLen = 32;
    final l = (dkLen / hLen).ceil();
    final out = BytesBuilder(copy: false);

    for (var blockIndex = 1; blockIndex <= l; blockIndex++) {
      final blockBytes = Uint8List(4)
        ..[0] = (blockIndex >> 24) & 0xff
        ..[1] = (blockIndex >> 16) & 0xff
        ..[2] = (blockIndex >> 8) & 0xff
        ..[3] = blockIndex & 0xff;

      final initInput = BytesBuilder(copy: false)
        ..add(salt)
        ..add(blockBytes);

      var u = Uint8List.fromList(hmac.convert(initInput.takeBytes()).bytes);
      final t = Uint8List.fromList(u);

      for (var i = 1; i < iterations; i++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (var j = 0; j < hLen; j++) {
          t[j] ^= u[j];
        }
      }
      out.add(t);
    }

    final full = out.takeBytes();
    return Uint8List.sublistView(full, 0, dkLen);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
