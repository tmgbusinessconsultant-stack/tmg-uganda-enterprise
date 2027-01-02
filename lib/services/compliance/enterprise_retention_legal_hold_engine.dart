import 'package:hive/hive.dart';

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../security/audit_log_service.dart';

enum RetentionDomain {
  financialLedgers('FINANCIAL_GL', 'Accounting & Tax Ledgers', 2555), // 7 years
  auditLogs('AUDIT_LOGS', 'Immutable Governance Audit Logs', 2555), // 7 years
  healthcarePharmacy(
    'HEALTHCARE_PHARMACY',
    'Pharmacy & Clinical Compliance Logs',
    3650,
  ), // 10 years
  hrEmployeeFiles(
    'HR_FILES',
    'Employee Contracts & Payroll Records',
    1825,
  ), // 5 years
  posReceipts(
    'POS_RECEIPTS',
    'POS Receipts & Commercial Invoices',
    1825,
  ); // 5 years

  final String code;
  final String label;
  final int defaultRetentionDays;
  const RetentionDomain(this.code, this.label, this.defaultRetentionDays);
}

class LegalHoldOrder {
  final String holdId;
  final String businessId;
  final String caseReference;
  final String? recordReference;
  final String reason;
  final String placedBy;
  final DateTime placedAtUtc;
  bool active;
  String? releasedBy;
  DateTime? releasedAtUtc;

  LegalHoldOrder({
    required this.holdId,
    required this.businessId,
    required this.caseReference,
    this.recordReference,
    required this.reason,
    required this.placedBy,
    required this.placedAtUtc,
    this.active = true,
    this.releasedBy,
    this.releasedAtUtc,
  });

  Map<String, dynamic> toJson() => {
    'holdId': holdId,
    'businessId': businessId,
    'caseReference': caseReference,
    'recordReference': recordReference,
    'reason': reason,
    'placedBy': placedBy,
    'placedAtUtc': placedAtUtc.toIso8601String(),
    'active': active,
    'releasedBy': releasedBy,
    'releasedAtUtc': releasedAtUtc?.toIso8601String(),
  };

  factory LegalHoldOrder.fromJson(Map<String, dynamic> m) => LegalHoldOrder(
    holdId: (m['holdId'] ?? '').toString(),
    businessId: (m['businessId'] ?? '').toString(),
    caseReference: (m['caseReference'] ?? '').toString(),
    recordReference: m['recordReference']?.toString(),
    reason: (m['reason'] ?? '').toString(),
    placedBy: (m['placedBy'] ?? '').toString(),
    placedAtUtc:
        DateTime.tryParse((m['placedAtUtc'] ?? '').toString()) ??
        DateTime.now().toUtc(),
    active: m['active'] != false,
    releasedBy: m['releasedBy']?.toString(),
    releasedAtUtc: m['releasedAtUtc'] == null
        ? null
        : DateTime.tryParse(m['releasedAtUtc'].toString()),
  );
}

class DestructionCertificateRecord {
  final String certificateId;
  final String businessId;
  final RetentionDomain domain;
  final String recordReference;
  final String certificateHash;
  final String authorizedBy;
  final DateTime destroyedAtUtc;

  const DestructionCertificateRecord({
    required this.certificateId,
    required this.businessId,
    required this.domain,
    required this.recordReference,
    required this.certificateHash,
    required this.authorizedBy,
    required this.destroyedAtUtc,
  });
}

class RetentionComplianceException implements Exception {
  final String message;
  const RetentionComplianceException(this.message);
  @override
  String toString() => 'RetentionComplianceException: $message';
}

/// Phase 11.6 (v3.86.0): Data Retention Schedules, Legal Hold & SHA-256 Destruction Certificates
class EnterpriseRetentionLegalHoldEngine {
  static const String _boxName = 'enterprise_retention_holds_v1';
  static final Map<String, Map<RetentionDomain, int>> _customDays =
      <String, Map<RetentionDomain, int>>{};
  static final List<LegalHoldOrder> _holds = <LegalHoldOrder>[];
  static final List<DestructionCertificateRecord> _certificates =
      <DestructionCertificateRecord>[];

  static bool isRecordUnderHold(String businessId, String recordRef) {
    final cleanBiz = businessId.trim();
    final cleanRef = recordRef.trim();
    if (cleanBiz.isEmpty || cleanRef.isEmpty) return false;
    return _holds.any(
      (h) =>
          h.businessId == cleanBiz &&
          h.active &&
          h.recordReference != null &&
          h.recordReference!.trim() == cleanRef,
    );
  }

  static Future<void> hydrateFromDisk() async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      final raw = box.get('state');
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _holds
        ..clear()
        ..addAll(
          (decoded['holds'] as List? ?? []).whereType<Map>().map(
            (e) => LegalHoldOrder.fromJson(Map<String, dynamic>.from(e)),
          ),
        );
    } catch (_) {}
  }

  static Future<void> _persist() async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      await box.put(
        'state',
        jsonEncode({'holds': _holds.map((h) => h.toJson()).toList()}),
      );
    } catch (_) {}
  }

  static int retentionDaysFor(String businessId, RetentionDomain domain) {
    return _customDays[businessId.trim()]?[domain] ??
        domain.defaultRetentionDays;
  }

  static void setRetentionDays({
    required String businessId,
    required RetentionDomain domain,
    required int days,
  }) {
    final clean = businessId.trim();
    _customDays.putIfAbsent(clean, () => <RetentionDomain, int>{})[domain] =
        days;
  }

  static List<LegalHoldOrder> activeHoldsForBusiness(String businessId) =>
      _holds
          .where((h) => h.businessId == businessId.trim() && h.active)
          .toList();

  static List<DestructionCertificateRecord> certificatesForBusiness(
    String businessId,
  ) => _certificates.where((c) => c.businessId == businessId.trim()).toList();

  static Future<LegalHoldOrder> placeLegalHold({
    required String businessId,
    required String caseReference,
    String? recordReference,
    required String reason,
    required String placedBy,
  }) async {
    final now = DateTime.now().toUtc();
    final hold = LegalHoldOrder(
      holdId: 'HOLD-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      caseReference: caseReference.trim(),
      recordReference: recordReference?.trim(),
      reason: reason.trim(),
      placedBy: placedBy.trim(),
      placedAtUtc: now,
    );
    _holds.insert(0, hold);
    await _persist();
    await AuditLogService.record(
      businessId: businessId,
      actorName: placedBy,
      actorRole: 'COMPLIANCE_OFFICER',
      action: 'LEGAL_HOLD_PLACED',
      details:
          'Placed Legal Hold ${hold.holdId} (${hold.caseReference}): ${hold.reason}',
    );
    return hold;
  }

  static Future<bool> releaseLegalHold({
    required String businessId,
    required String holdId,
    required String releasedBy,
  }) async {
    for (final h in _holds) {
      if (h.businessId == businessId.trim() && h.holdId == holdId && h.active) {
        h.active = false;
        h.releasedBy = releasedBy;
        h.releasedAtUtc = DateTime.now().toUtc();
        await _persist();
        await AuditLogService.record(
          businessId: businessId,
          actorName: releasedBy,
          actorRole: 'COMPLIANCE_OFFICER',
          action: 'LEGAL_HOLD_RELEASED',
          details: 'Released Legal Hold ${h.holdId} (${h.caseReference})',
        );
        return true;
      }
    }
    return false;
  }

  /// Evaluates Legal Hold + Statutory Retention Period before authorizing record purge & issuing SHA-256 certificate.
  static Future<DestructionCertificateRecord> purgeExpiredRecord({
    required String businessId,
    required RetentionDomain domain,
    required String recordReference,
    required DateTime recordCreatedAtUtc,
    required String authorizedBy,
    DateTime? nowOverride,
  }) async {
    final clean = businessId.trim();
    final holds = activeHoldsForBusiness(clean);
    if (holds.isNotEmpty) {
      throw RetentionComplianceException(
        'LEGAL HOLD BLOCK: Active hold "${holds.first.caseReference}" prohibits destruction of $recordReference.',
      );
    }

    final now = (nowOverride ?? DateTime.now()).toUtc();
    final requiredDays = retentionDaysFor(clean, domain);
    final ageDays = now.difference(recordCreatedAtUtc.toUtc()).inDays;
    if (ageDays < requiredDays) {
      throw RetentionComplianceException(
        'RETENTION BLOCK: ${domain.label} requires $requiredDays days retention (record age: $ageDays days).',
      );
    }

    final certHash = sha256
        .convert(
          utf8.encode(
            '$clean|${domain.code}|$recordReference|$authorizedBy|${now.toIso8601String()}',
          ),
        )
        .toString();
    final cert = DestructionCertificateRecord(
      certificateId: 'DEST-${certHash.substring(0, 10).toUpperCase()}',
      businessId: clean,
      domain: domain,
      recordReference: recordReference.trim(),
      certificateHash: certHash,
      authorizedBy: authorizedBy.trim(),
      destroyedAtUtc: now,
    );
    _certificates.insert(0, cert);

    await AuditLogService.record(
      businessId: clean,
      actorName: authorizedBy,
      actorRole: 'COMPLIANCE_OFFICER',
      action: 'RECORD_PURGED_WITH_CERTIFICATE',
      details:
          'Issued Destruction Certificate ${cert.certificateId} for $recordReference (${domain.code})',
    );
    return cert;
  }

  static void resetForTesting() {
    _customDays.clear();
    _holds.clear();
    _certificates.clear();
  }
}
