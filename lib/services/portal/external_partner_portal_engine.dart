import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../security/audit_log_service.dart';

enum PartnerPortalRole {
  client('CLIENT'),
  supplier('SUPPLIER'),
  auditor('AUDITOR');

  final String code;
  const PartnerPortalRole(this.code);
}

class PartnerPortalSession {
  final String token;
  final String businessId;
  final String partnerName;
  final PartnerPortalRole role;
  final DateTime expiresAtUtc;
  bool revoked;

  PartnerPortalSession({
    required this.token,
    required this.businessId,
    required this.partnerName,
    required this.role,
    required this.expiresAtUtc,
    this.revoked = false,
  });

  bool isActive([DateTime? nowOverride]) {
    final now = (nowOverride ?? DateTime.now()).toUtc();
    return !revoked && expiresAtUtc.isAfter(now);
  }
}

class PartnerPortalActivity {
  final String id;
  final String businessId;
  final String partnerName;
  final PartnerPortalRole role;
  final String actionType; // CONTRACT_SIGNED | INVOICE_APPROVED | FILE_UPLOADED | ORDER_TRACKED
  final String referenceTitle;
  final String verificationHash;
  final DateTime timestampUtc;

  const PartnerPortalActivity({
    required this.id,
    required this.businessId,
    required this.partnerName,
    required this.role,
    required this.actionType,
    required this.referenceTitle,
    required this.verificationHash,
    required this.timestampUtc,
  });
}

/// Phase 11.0 (v3.80.0): External Client, Supplier & Auditor Self-Service Portal Engine
class ExternalPartnerPortalEngine {
  static final List<PartnerPortalSession> _sessions = <PartnerPortalSession>[];
  static final List<PartnerPortalActivity> _activities =
      <PartnerPortalActivity>[];

  static List<PartnerPortalSession> sessionsForBusiness(String businessId) =>
      _sessions.where((s) => s.businessId == businessId.trim()).toList();

  static List<PartnerPortalActivity> activitiesForBusiness(String businessId) =>
      _activities.where((a) => a.businessId == businessId.trim()).toList();

  static PartnerPortalSession issuePartnerSession({
    required String businessId,
    required String partnerName,
    required PartnerPortalRole role,
    int validHours = 72,
  }) {
    final now = DateTime.now().toUtc();
    final raw =
        '$businessId|$partnerName|${role.code}|${now.microsecondsSinceEpoch}';
    final digest = sha256
        .convert(utf8.encode(raw))
        .toString()
        .substring(0, 12)
        .toUpperCase();
    final session = PartnerPortalSession(
      token: 'PRT-$digest',
      businessId: businessId.trim(),
      partnerName: partnerName.trim(),
      role: role,
      expiresAtUtc: now.add(Duration(hours: validHours)),
    );
    _sessions.insert(0, session);
    return session;
  }

  static PartnerPortalSession? _requireActiveSession(
    String token, {
    PartnerPortalRole? requiredRole,
  }) {
    for (final s in _sessions) {
      if (s.token == token.trim() && s.isActive()) {
        if (requiredRole != null && s.role != requiredRole) return null;
        return s;
      }
    }
    return null;
  }

  static Future<PartnerPortalActivity?> signContractExternally({
    required String sessionToken,
    required String contractTitle,
    required String signerFullName,
  }) async {
    final session = _requireActiveSession(
      sessionToken,
      requiredRole: PartnerPortalRole.client,
    );
    if (session == null) return null;
    final now = DateTime.now().toUtc();
    final sigHash = sha256
        .convert(
          utf8.encode(
            '${session.businessId}|$contractTitle|$signerFullName|${now.toIso8601String()}',
          ),
        )
        .toString();

    final act = PartnerPortalActivity(
      id: 'PACT-${now.microsecondsSinceEpoch}',
      businessId: session.businessId,
      partnerName: session.partnerName,
      role: session.role,
      actionType: 'CONTRACT_SIGNED',
      referenceTitle: '$contractTitle (Signed by $signerFullName)',
      verificationHash: sigHash,
      timestampUtc: now,
    );
    _activities.insert(0, act);

    await AuditLogService.record(
      businessId: session.businessId,
      actorName: signerFullName,
      actorRole: 'EXTERNAL_CLIENT',
      action: 'EXTERNAL_CONTRACT_ESIGNED',
      details:
          '${session.partnerName} e-signed "$contractTitle" • SHA256:${sigHash.substring(0, 12)}',
    );
    return act;
  }

  static Future<PartnerPortalActivity?> approveInvoiceExternally({
    required String sessionToken,
    required String invoiceRef,
    required double amount,
    required String currencyCode,
  }) async {
    final session = _requireActiveSession(
      sessionToken,
      requiredRole: PartnerPortalRole.client,
    );
    if (session == null) return null;
    final now = DateTime.now().toUtc();
    final hash = sha256
        .convert(utf8.encode('$invoiceRef|$amount|$currencyCode'))
        .toString();

    final act = PartnerPortalActivity(
      id: 'PACT-${now.microsecondsSinceEpoch}',
      businessId: session.businessId,
      partnerName: session.partnerName,
      role: session.role,
      actionType: 'INVOICE_APPROVED',
      referenceTitle:
          '$invoiceRef ($currencyCode ${amount.toStringAsFixed(0)})',
      verificationHash: hash,
      timestampUtc: now,
    );
    _activities.insert(0, act);

    await AuditLogService.record(
      businessId: session.businessId,
      actorName: session.partnerName,
      actorRole: 'EXTERNAL_CLIENT',
      action: 'EXTERNAL_INVOICE_APPROVED',
      details:
          '${session.partnerName} approved $invoiceRef ($currencyCode ${amount.toStringAsFixed(0)})',
    );
    return act;
  }

  static Future<PartnerPortalActivity?> uploadSupplierComplianceDocument({
    required String sessionToken,
    required String documentTitle,
    required String fileName,
  }) async {
    final session = _requireActiveSession(
      sessionToken,
      requiredRole: PartnerPortalRole.supplier,
    );
    if (session == null) return null;
    final now = DateTime.now().toUtc();
    final hash = sha256
        .convert(
          utf8.encode('$documentTitle|$fileName|${now.toIso8601String()}'),
        )
        .toString();

    final act = PartnerPortalActivity(
      id: 'PACT-${now.microsecondsSinceEpoch}',
      businessId: session.businessId,
      partnerName: session.partnerName,
      role: session.role,
      actionType: 'FILE_UPLOADED',
      referenceTitle: '$documentTitle ($fileName)',
      verificationHash: hash,
      timestampUtc: now,
    );
    _activities.insert(0, act);

    await AuditLogService.record(
      businessId: session.businessId,
      actorName: session.partnerName,
      actorRole: 'EXTERNAL_SUPPLIER',
      action: 'EXTERNAL_SUPPLIER_DOC_UPLOADED',
      details: '${session.partnerName} uploaded "$documentTitle" ($fileName)',
    );
    return act;
  }

  static void resetForTesting() {
    _sessions.clear();
    _activities.clear();
  }
}
