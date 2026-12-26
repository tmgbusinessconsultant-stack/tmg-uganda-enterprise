import 'dart:convert';

import 'backup_models.dart';
import 'encrypted_backup_service.dart';

class RestoreValidationService {
  static String? validateRawBackup(String rawContent) {
    String jsonText = rawContent.trim();
    if (jsonText.isEmpty) return 'Invalid backup structure';
    try {
      final outer = jsonDecode(jsonText);
      if (outer is Map<String, dynamic> &&
          (outer.containsKey('hmac') || outer.containsKey('checksum')) &&
          outer.containsKey('payload')) {
        jsonText = EncryptedBackupService.unsealBackupEnvelope(jsonText);
      }
    } catch (e) {
      if (e.toString().contains('Corrupted backup')) return 'Corrupted backup';
      return 'Invalid backup structure';
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (_) {
      return 'Invalid backup structure';
    }
    if (decoded is! Map<String, dynamic>) {
      return 'Invalid backup structure';
    }
    if (!decoded.containsKey('version') ||
        (decoded['version'] ?? '').toString().trim().isEmpty) {
      return 'Backup version missing';
    }
    if (!decoded.containsKey('business') || decoded['business'] is! Map) {
      return 'Business data missing';
    }
    if (!decoded.containsKey('catalog') || decoded['catalog'] is! List) {
      return 'Catalog data missing';
    }
    if (decoded['version'].toString() != WorkspaceBackup.currentVersion) {
      return 'Unsupported backup version';
    }
    return null;
  }

  static BackupVerificationReport inspectBackup(String rawContent) {
    final err = validateRawBackup(rawContent);
    if (err != null) {
      return BackupVerificationReport(
        isValid: false,
        statusLabel: 'Invalid',
        version: 'UNKNOWN',
        exportDate: 'N/A',
        businessName: 'N/A',
        productCount: 0,
        workerCount: 0,
        saleCount: 0,
        errorMessage: err,
      );
    }
    String jsonText = rawContent.trim();
    final outer = jsonDecode(jsonText) as Map<String, dynamic>;
    if ((outer.containsKey('hmac') || outer.containsKey('checksum')) &&
        outer.containsKey('payload')) {
      jsonText = EncryptedBackupService.unsealBackupEnvelope(jsonText);
    }
    final backup = WorkspaceBackup.fromJson(
      jsonDecode(jsonText) as Map<String, dynamic>,
    );
    final bizName = (backup.business['bossName'] ?? 'Unknown Business')
        .toString();
    return BackupVerificationReport(
      isValid: true,
      statusLabel: 'Valid',
      version: backup.version,
      exportDate: backup.exportedAt,
      businessName: bizName,
      productCount: backup.catalog.length,
      workerCount: backup.workers.length,
      saleCount: backup.sales.length,
    );
  }
}
