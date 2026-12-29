import 'dart:convert';

import 'package:crypto/crypto.dart';

class BackupHashService {
  static String computeSha256(String payload) {
    return sha256.convert(utf8.encode(payload)).toString();
  }

  static String wrapWithChecksum(String encryptedPayload) {
    final envelope = <String, dynamic>{
      'checksum': computeSha256(encryptedPayload),
      'payload': encryptedPayload,
    };
    return jsonEncode(envelope);
  }

  static String? verifyAndExtractPayload(String envelopeJson) {
    try {
      final decoded = jsonDecode(envelopeJson);
      if (decoded is! Map<String, dynamic>) return null;
      final checksum = (decoded['checksum'] ?? '').toString();
      final payload = (decoded['payload'] ?? '').toString();
      if (checksum.isEmpty || payload.isEmpty) return null;
      if (computeSha256(payload) != checksum) return null;
      return payload;
    } catch (_) {
      return null;
    }
  }
}
