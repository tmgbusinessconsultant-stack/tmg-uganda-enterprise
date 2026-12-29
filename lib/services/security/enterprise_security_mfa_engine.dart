import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'audit_log_service.dart';
import 'enterprise_rbac_engine.dart';

enum EnterpriseRoleTier {
  platformSuperAdmin('PLATFORM_OWNER', 'SaaS Platform Owner / Super Admin'),
  tenantExecutive(
    'TENANT_EXECUTIVE',
    'Tenant Business Owner & Department Managers',
  ),
  frontlineAndExternal(
    'FRONTLINE_EXTERNAL',
    'Branch Staff, Auditors & External Partners',
  );

  final String code;
  final String label;
  const EnterpriseRoleTier(this.code, this.label);
}

class TrustedDeviceRecord {
  final String deviceId;
  final String businessId;
  final String userId;
  final String deviceLabel;
  final String fingerprintHash;
  final DateTime registeredAtUtc;
  bool revoked;

  TrustedDeviceRecord({
    required this.deviceId,
    required this.businessId,
    required this.userId,
    required this.deviceLabel,
    required this.fingerprintHash,
    required this.registeredAtUtc,
    this.revoked = false,
  });
}

class SecurityPolicyConfig {
  final bool enforceExecutiveMfa;
  final int sessionTimeoutMinutes;
  final int maxFailedLoginAttempts;
  final int minPinLength;

  const SecurityPolicyConfig({
    this.enforceExecutiveMfa = true,
    this.sessionTimeoutMinutes = 30,
    this.maxFailedLoginAttempts = 5,
    this.minPinLength = 4,
  });
}

class TenantIsolationViolationException implements Exception {
  final String message;
  const TenantIsolationViolationException(this.message);
  @override
  String toString() => 'TenantIsolationViolationException: $message';
}

/// Phase 11.4 (v3.84.0): Enterprise Security, MFA, Trusted Devices & Zero-Trust Role-Tier Isolation
class EnterpriseSecurityMfaEngine {
  static final Map<String, SecurityPolicyConfig> _policies =
      <String, SecurityPolicyConfig>{};
  static final Map<String, String> _mfaSecretsByUser = <String, String>{};
  static final List<TrustedDeviceRecord> _trustedDevices =
      <TrustedDeviceRecord>[];
  static final Map<String, int> _failedLogins = <String, int>{};

  static SecurityPolicyConfig policyFor(String businessId) =>
      _policies[businessId.trim()] ?? const SecurityPolicyConfig();

  static void updatePolicy(String businessId, SecurityPolicyConfig config) {
    _policies[businessId.trim()] = config;
  }

  /// Classifies any role string into its strict architectural tier so Platform Admin & Tenant Owner are never mixed.
  static EnterpriseRoleTier classifyRoleTier(String rawRole) {
    final norm = rawRole.trim().toUpperCase();
    if (norm == 'ADMIN' || norm == 'PLATFORM_ADMIN' || norm == 'SUPER_ADMIN') {
      return EnterpriseRoleTier.platformSuperAdmin;
    }
    final role = EnterpriseRole.fromCode(norm);
    switch (role) {
      case EnterpriseRole.systemAdmin:
      case EnterpriseRole.bossOwner:
      case EnterpriseRole.branchManager:
      case EnterpriseRole.accountingManager:
      case EnterpriseRole.procurementManager:
      case EnterpriseRole.hrManager:
      case EnterpriseRole.complianceOfficer:
      case EnterpriseRole.documentController:
        return EnterpriseRoleTier.tenantExecutive;
      case EnterpriseRole.supervisor:
      case EnterpriseRole.workerCashier:
      case EnterpriseRole.auditorReadOnly:
      case EnterpriseRole.externalPartner:
        return EnterpriseRoleTier.frontlineAndExternal;
    }
  }

  /// Enforces Zero-Trust Multi-Tenant Isolation & Platform Admin Separation of Duties.
  static Future<void> assertTenantAccess({
    required String actorRole,
    required String actorBusinessId,
    required String targetBusinessId,
    required String actorName,
    bool isTenantLedgerMutation = false,
  }) async {
    final tier = classifyRoleTier(actorRole);
    if (tier == EnterpriseRoleTier.platformSuperAdmin &&
        isTenantLedgerMutation) {
      await AuditLogService.record(
        businessId: targetBusinessId,
        actorName: actorName,
        actorRole: actorRole,
        action: 'ZERO_TRUST_PLATFORM_ADMIN_BLOCKED',
        details: 'Platform Super Admin blocked from mutating tenant financial/operational records.',
      );
      throw const TenantIsolationViolationException(
        'Zero-Trust Policy: Platform Owner (ADMIN) cannot mutate tenant financial or POS records.',
      );
    }

    if (tier != EnterpriseRoleTier.platformSuperAdmin &&
        actorBusinessId.trim() != targetBusinessId.trim()) {
      await AuditLogService.record(
        businessId: targetBusinessId,
        actorName: actorName,
        actorRole: actorRole,
        action: 'CROSS_TENANT_ACCESS_BLOCKED',
        details:
            'Blocked cross-tenant access from ${actorBusinessId.trim()} to ${targetBusinessId.trim()}',
      );
      throw TenantIsolationViolationException(
        'Multi-Tenant Violation: Actor belongs to $actorBusinessId and cannot access $targetBusinessId.',
      );
    }
  }

  static bool requiresMfa(String businessId, String rawRole) {
    final pol = policyFor(businessId);
    if (!pol.enforceExecutiveMfa) return false;
    final tier = classifyRoleTier(rawRole);
    return tier == EnterpriseRoleTier.platformSuperAdmin ||
        tier == EnterpriseRoleTier.tenantExecutive;
  }

  static String enrollMfa({
    required String businessId,
    required String userId,
    required String secretCode,
  }) {
    final hash = sha256
        .convert(
          utf8.encode(
            '${businessId.trim()}|${userId.trim()}|${secretCode.trim()}',
          ),
        )
        .toString();
    _mfaSecretsByUser['${businessId.trim()}:${userId.trim()}'] = hash;
    return hash.substring(0, 12).toUpperCase();
  }

  static bool isMfaEnrolled(String businessId, String userId) =>
      _mfaSecretsByUser.containsKey('${businessId.trim()}:${userId.trim()}');

  static bool verifyMfa({
    required String businessId,
    required String userId,
    required String candidateCode,
  }) {
    final stored = _mfaSecretsByUser['${businessId.trim()}:${userId.trim()}'];
    if (stored == null) return false;
    final candidateHash = sha256
        .convert(
          utf8.encode(
            '${businessId.trim()}|${userId.trim()}|${candidateCode.trim()}',
          ),
        )
        .toString();
    return stored == candidateHash;
  }

  static Future<TrustedDeviceRecord> registerTrustedDevice({
    required String businessId,
    required String userId,
    required String deviceLabel,
    required String actorName,
  }) async {
    final now = DateTime.now().toUtc();
    final fp = sha256
        .convert(
          utf8.encode(
            '$businessId|$userId|$deviceLabel|${now.microsecondsSinceEpoch}',
          ),
        )
        .toString();
    final rec = TrustedDeviceRecord(
      deviceId: 'DEV-${fp.substring(0, 8).toUpperCase()}',
      businessId: businessId.trim(),
      userId: userId.trim(),
      deviceLabel: deviceLabel.trim(),
      fingerprintHash: fp,
      registeredAtUtc: now,
    );
    _trustedDevices.insert(0, rec);
    await AuditLogService.record(
      businessId: businessId,
      actorName: actorName,
      actorRole: 'SECURITY',
      action: 'TRUSTED_DEVICE_REGISTERED',
      details:
          'Registered trusted terminal "${rec.deviceLabel}" (${rec.deviceId})',
    );
    return rec;
  }

  static List<TrustedDeviceRecord> trustedDevicesFor(String businessId) =>
      _trustedDevices
          .where((d) => d.businessId == businessId.trim() && !d.revoked)
          .toList();

  static Future<bool> recordFailedLogin({
    required String businessId,
    required String userId,
  }) async {
    final key = '${businessId.trim()}:${userId.trim()}';
    final count = (_failedLogins[key] ?? 0) + 1;
    _failedLogins[key] = count;
    final locked = count >= policyFor(businessId).maxFailedLoginAttempts;
    if (locked) {
      await AuditLogService.record(
        businessId: businessId,
        actorName: userId,
        actorRole: 'SECURITY',
        action: 'SUSPICIOUS_LOGIN_LOCKOUT',
        details:
            'Account $userId locked after $count consecutive failed attempts.',
      );
    }
    return locked;
  }

  static bool isAccountLocked(String businessId, String userId) =>
      (_failedLogins['${businessId.trim()}:${userId.trim()}'] ?? 0) >=
      policyFor(businessId).maxFailedLoginAttempts;

  static void resetForTesting() {
    _policies.clear();
    _mfaSecretsByUser.clear();
    _trustedDevices.clear();
    _failedLogins.clear();
  }
}
