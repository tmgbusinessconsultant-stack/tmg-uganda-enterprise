import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'backup_hash_service.dart';
class EncryptedBackupService {
  static const String _runtimeKeySalt = String.fromEnvironment('TMG_BACKUP_SALT', defaultValue: 'TMG_WORKSPACE_V1_SALT');
  static enc.Key _deriveAesKey() {
    final digest = sha256.convert(utf8.encode(_runtimeKeySalt)).bytes;
    return enc.Key(Uint8List.fromList(digest));
  }
  static String defaultFileName([DateTime? now]) {
    final dt = now ?? DateTime.now();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return 'TMG_BACKUP_${y}_${m}_$d.tmgbackup';
  }
  static String encryptJson(String plainJson) {
    final key = _deriveAesKey();
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encrypt(plainJson, iv: iv);
    final combined = Uint8List.fromList([...iv.bytes, ...encrypted.bytes]);
    return base64Encode(combined);
  }
  static String decryptJson(String encryptedBase64) {
    final raw = base64Decode(encryptedBase64.trim());
    if (raw.length <= 16) throw const FormatException('Encrypted backup payload is truncated.');
    final iv = enc.IV(Uint8List.sublistView(raw, 0, 16));
    final cipherBytes = Uint8List.sublistView(raw, 16);
    final key = _deriveAesKey();
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    return encrypter.decrypt(enc.Encrypted(cipherBytes), iv: iv);
  }
  static String sealBackupEnvelope(String plainJson) {
    final encryptedPayload = encryptJson(plainJson);
    return BackupHashService.wrapWithChecksum(encryptedPayload);
  }
  static String unsealBackupEnvelope(String fileContents) {
    final payload = BackupHashService.verifyAndExtractPayload(fileContents);
    if (payload == null) throw const FormatException('Corrupted backup');
    return decryptJson(payload);
  }
}




