import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

import 'backup_hash_service.dart';

class SealedBackupResult {
  final String envelopeJson;
  final String keyId;
  final String recoveryKeyBase64;
  final int envelopeVersion;

  const SealedBackupResult({
    required this.envelopeJson,
    required this.keyId,
    required this.recoveryKeyBase64,
    this.envelopeVersion = 2,
  });
}

class EncryptedBackupService {
  static const int currentEnvelopeVersion = 2;
  static const int _pbkdf2Iterations = 100000;

  /// Runtime key ring mapping keyId -> 32-byte master key (never stored in backup files).
  static final Map<String, Uint8List> _sessionKeyRing = <String, Uint8List>{};
  static String? lastGeneratedKeyId;
  static String? lastGeneratedRecoveryKeyBase64;

  static Uint8List generateSecureRandomBytes(int length) {
    final rng = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => rng.nextInt(256)),
    );
  }

  static void registerKeyInRing({
    required String keyId,
    required Uint8List masterKeyBytes,
  }) {
    if (keyId.trim().isEmpty || masterKeyBytes.length != 32) {
      throw ArgumentError(
        'Key ID must be non-empty and master key must be 32 bytes.',
      );
    }
    _sessionKeyRing[keyId.trim()] = Uint8List.fromList(masterKeyBytes);
  }

  static void clearSessionKeyRing() {
    _sessionKeyRing.clear();
  }

  static Uint8List _derivePbkdf2Key({
    required String passphrase,
    required Uint8List salt,
    int iterations = _pbkdf2Iterations,
    int keyLength = 32,
  }) {
    final passBytes = utf8.encode(passphrase);
    final hmac = Hmac(sha256, passBytes);
    final blockCount = (keyLength / 32).ceil();
    final out = BytesBuilder(copy: false);

    for (int blockIndex = 1; blockIndex <= blockCount; blockIndex++) {
      final saltWithIndex = Uint8List(salt.length + 4)
        ..setRange(0, salt.length, salt)
        ..[salt.length] = (blockIndex >> 24) & 0xff
        ..[salt.length + 1] = (blockIndex >> 16) & 0xff
        ..[salt.length + 2] = (blockIndex >> 8) & 0xff
        ..[salt.length + 3] = blockIndex & 0xff;

      var u = Uint8List.fromList(hmac.convert(saltWithIndex).bytes);
      final t = Uint8List.fromList(u);
      for (int i = 1; i < iterations; i++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (int j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      out.add(t);
    }
    return Uint8List.sublistView(out.toBytes(), 0, keyLength);
  }

  static ({enc.Key encKey, Uint8List macKey}) _deriveDomainSubkeys(
    Uint8List masterKey,
  ) {
    if (masterKey.length != 32) {
      throw const FormatException('Corrupted backup');
    }
    final kdf = Hmac(sha256, masterKey);
    final encBytes = Uint8List.fromList(
      kdf.convert(utf8.encode('TMG_BACKUP_V2_AES256_ENC')).bytes,
    );
    final macBytes = Uint8List.fromList(
      kdf.convert(utf8.encode('TMG_BACKUP_V2_HMAC_SHA256_AUTH')).bytes,
    );
    return (encKey: enc.Key(encBytes), macKey: macBytes);
  }

  static String _computeV2Hmac({
    required Uint8List macKey,
    required String keyId,
    required String ivBase64,
    required String cipherBase64,
  }) {
    final hmac = Hmac(sha256, macKey);
    final canonical = 'v2|$keyId|$ivBase64|$cipherBase64';
    return hmac.convert(utf8.encode(canonical)).toString();
  }

  static bool _constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    int diff = 0;
    for (int i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }

  static String defaultFileName([DateTime? now]) {
    final dt = now ?? DateTime.now();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return 'TMG_BACKUP_${y}_${m}_$d.tmgbackup';
  }

  static SealedBackupResult sealBackupEnvelopeWithKey(
    String plainJson, {
    String? passphrase,
    Uint8List? masterKeyBytes,
  }) {
    final cleanPass = passphrase?.trim() ?? '';
    late final Uint8List masterKey;
    late final String kdfMode;
    String? kdfSaltBase64;
    int? kdfIterations;

    if (cleanPass.isNotEmpty) {
      if (cleanPass.length < 8) {
        throw ArgumentError(
          'Backup recovery passphrase must be at least 8 characters.',
        );
      }
      final salt = generateSecureRandomBytes(16);
      kdfSaltBase64 = base64Encode(salt);
      kdfIterations = _pbkdf2Iterations;
      kdfMode = 'PBKDF2_HMAC_SHA256';
      masterKey = _derivePbkdf2Key(
        passphrase: cleanPass,
        salt: salt,
        iterations: _pbkdf2Iterations,
      );
    } else if (masterKeyBytes != null) {
      if (masterKeyBytes.length != 32) {
        throw ArgumentError('Master backup key must be exactly 32 bytes.');
      }
      kdfMode = 'RANDOM_SECURE_256';
      masterKey = Uint8List.fromList(masterKeyBytes);
    } else {
      kdfMode = 'RANDOM_SECURE_256';
      masterKey = generateSecureRandomBytes(32);
    }

    final keyId =
        'bkpkey_${DateTime.now().microsecondsSinceEpoch}_${base64UrlEncode(generateSecureRandomBytes(6))}';
    if (cleanPass.isEmpty) {
      registerKeyInRing(keyId: keyId, masterKeyBytes: masterKey);
    }

    final subkeys = _deriveDomainSubkeys(masterKey);
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(
      enc.AES(subkeys.encKey, mode: enc.AESMode.cbc),
    );
    final encrypted = encrypter.encrypt(plainJson, iv: iv);
    final ivBase64 = iv.base64;
    final cipherBase64 = encrypted.base64;
    final macTag = _computeV2Hmac(
      macKey: subkeys.macKey,
      keyId: keyId,
      ivBase64: ivBase64,
      cipherBase64: cipherBase64,
    );

    final envelope = <String, dynamic>{
      'envelopeVersion': currentEnvelopeVersion,
      'authMode': 'AES256_CBC_HMAC_SHA256_V2',
      'keyId': keyId,
      'kdf': kdfMode,
      'kdfSalt': ?kdfSaltBase64,
      'kdfIterations': ?kdfIterations,
      'iv': ivBase64,
      'hmac': macTag,
      'checksum': BackupHashService.computeSha256(cipherBase64),
      'payload': cipherBase64,
    };

    final recoveryKeyB64 = base64Encode(masterKey);
    lastGeneratedKeyId = keyId;
    lastGeneratedRecoveryKeyBase64 = recoveryKeyB64;

    return SealedBackupResult(
      envelopeJson: jsonEncode(envelope),
      keyId: keyId,
      recoveryKeyBase64: recoveryKeyB64,
      envelopeVersion: currentEnvelopeVersion,
    );
  }

  static String sealBackupEnvelope(
    String plainJson, {
    String? passphrase,
    Uint8List? masterKeyBytes,
  }) {
    return sealBackupEnvelopeWithKey(
      plainJson,
      passphrase: passphrase,
      masterKeyBytes: masterKeyBytes,
    ).envelopeJson;
  }

  static String unsealBackupEnvelope(
    String fileContents, {
    String? passphrase,
    String? recoveryKeyBase64,
    bool allowLegacyV1 = true,
  }) {
    dynamic decoded;
    try {
      decoded = jsonDecode(fileContents.trim());
    } catch (_) {
      throw const FormatException('Corrupted backup');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Corrupted backup');
    }

    final version = decoded['envelopeVersion'];
    if (version == 2) {
      final keyId = (decoded['keyId'] ?? '').toString().trim();
      final kdf = (decoded['kdf'] ?? '').toString().trim();
      final ivBase64 = (decoded['iv'] ?? '').toString().trim();
      final hmacTag = (decoded['hmac'] ?? '').toString().trim();
      final cipherBase64 = (decoded['payload'] ?? '').toString().trim();
      if (keyId.isEmpty ||
          ivBase64.isEmpty ||
          hmacTag.isEmpty ||
          cipherBase64.isEmpty) {
        throw const FormatException('Corrupted backup');
      }

      late final Uint8List masterKey;
      if (kdf == 'PBKDF2_HMAC_SHA256') {
        final cleanPass = passphrase?.trim() ?? '';
        final saltB64 = (decoded['kdfSalt'] ?? '').toString().trim();
        final iters =
            (decoded['kdfIterations'] as num?)?.toInt() ?? _pbkdf2Iterations;
        if (cleanPass.isEmpty || saltB64.isEmpty || iters < 10000) {
          throw const FormatException('Corrupted backup');
        }
        try {
          masterKey = _derivePbkdf2Key(
            passphrase: cleanPass,
            salt: base64Decode(saltB64),
            iterations: iters,
          );
        } catch (_) {
          throw const FormatException('Corrupted backup');
        }
      } else if (recoveryKeyBase64 != null &&
          recoveryKeyBase64.trim().isNotEmpty) {
        try {
          masterKey = Uint8List.fromList(
            base64Decode(recoveryKeyBase64.trim()),
          );
        } catch (_) {
          throw const FormatException('Corrupted backup');
        }
      } else if (_sessionKeyRing.containsKey(keyId)) {
        masterKey = _sessionKeyRing[keyId]!;
      } else {
        throw const FormatException('Corrupted backup');
      }

      final subkeys = _deriveDomainSubkeys(masterKey);
      final expectedMac = _computeV2Hmac(
        macKey: subkeys.macKey,
        keyId: keyId,
        ivBase64: ivBase64,
        cipherBase64: cipherBase64,
      );
      if (!_constantTimeEquals(expectedMac, hmacTag)) {
        throw const FormatException('Corrupted backup');
      }

      try {
        final iv = enc.IV.fromBase64(ivBase64);
        final encrypter = enc.Encrypter(
          enc.AES(subkeys.encKey, mode: enc.AESMode.cbc),
        );
        return encrypter.decrypt64(cipherBase64, iv: iv);
      } catch (_) {
        throw const FormatException('Corrupted backup');
      }
    }

    // Controlled backward-compatible migration for legacy V1 backups only
    if (!allowLegacyV1) {
      throw const FormatException('Corrupted backup');
    }
    return _unsealLegacyV1Envelope(fileContents);
  }

  static String _unsealLegacyV1Envelope(String fileContents) {
    final payload = BackupHashService.verifyAndExtractPayload(fileContents);
    if (payload == null) throw const FormatException('Corrupted backup');
    const legacyKeyMaterial = String.fromEnvironment('TMG_BACKUP_SALT');
    if (legacyKeyMaterial.isEmpty) {
      throw const FormatException('Corrupted backup');
    }
    try {
      final raw = base64Decode(payload.trim());
      if (raw.length <= 16) {
        throw const FormatException('Corrupted backup');
      }
      final iv = enc.IV(Uint8List.sublistView(raw, 0, 16));
      final cipherBytes = Uint8List.sublistView(raw, 16);
      final digest = sha256.convert(utf8.encode(legacyKeyMaterial)).bytes;
      final key = enc.Key(Uint8List.fromList(digest));
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      return encrypter.decrypt(enc.Encrypted(cipherBytes), iv: iv);
    } catch (_) {
      throw const FormatException('Corrupted backup');
    }
  }
}
