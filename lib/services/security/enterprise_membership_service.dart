import 'dart:convert';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:hive/hive.dart';

import '../../models/enterprise_membership_models.dart';
import 'audit_log_service.dart';
import 'device_session_service.dart';
import 'enterprise_rbac_engine.dart';
import 'tmg_workspace_authorization_service.dart';

abstract class TrustedMembershipRepository {
  Future<void> cacheSignedEnvelope(VerifiedAuthorityEnvelope envelope);
  Future<VerifiedAuthorityEnvelope?> getCachedEnvelope({
    required String businessId,
    required String userId,
  });
  Future<void> evictCachedEnvelope({
    required String businessId,
    required String userId,
  });
}

class HiveCachedMembershipRepository implements TrustedMembershipRepository {
  static const String _boxName = 'tmg_signed_authority_envelopes_v1';
  static final Map<String, VerifiedAuthorityEnvelope> _memoryCache = {};

  static String _key(String businessId, String userId) =>
      '${businessId.trim()}::${userId.trim()}';

  static void resetMemoryForTesting() {
    _memoryCache.clear();
  }

  Future<Box<String>?> _openBox() async {
    try {
      if (Hive.isBoxOpen(_boxName)) return Hive.box<String>(_boxName);
      return await Hive.openBox<String>(_boxName);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> cacheSignedEnvelope(VerifiedAuthorityEnvelope envelope) async {
    final k = _key(envelope.businessId, envelope.userId);
    _memoryCache[k] = envelope;
    final box = await _openBox();
    await box?.put(k, jsonEncode(envelope.toJson()));
  }

  @override
  Future<VerifiedAuthorityEnvelope?> getCachedEnvelope({
    required String businessId,
    required String userId,
  }) async {
    final k = _key(businessId, userId);
    final box = await _openBox();
    final raw = box?.get(k);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        return VerifiedAuthorityEnvelope.fromJson(decoded);
      } catch (_) {
        return null;
      }
    }
    return _memoryCache[k];
  }

  @override
  Future<void> evictCachedEnvelope({
    required String businessId,
    required String userId,
  }) async {
    final k = _key(businessId, userId);
    _memoryCache.remove(k);
    final box = await _openBox();
    await box?.delete(k);
  }
}

class RoleGrantValidationResult {
  final bool isValid;
  final String reason;

  const RoleGrantValidationResult({required this.isValid, this.reason = ''});
}

/// Verifies server-issued enterprise membership & role authority envelopes,
/// resolves scoped multi-role permissions, and enforces revocation boundaries.
class EnterpriseMembershipService {
  static const String _revocationBoxName =
      'enterprise_membership_revocations_v1';
  static TrustedMembershipRepository _repository =
      HiveCachedMembershipRepository();

  static final Map<String, int> _highestRevisionByMember = {};
  static final Map<String, DateTime> _highestClockByMember = {};
  static final Set<String> _revokedEnvelopeIds = <String>{};
  static final Set<String> _revokedMemberKeys = <String>{};

  static String _memberKey(String businessId, String userId) =>
      '${businessId.trim()}::${userId.trim()}';

  static bool isMemberRevoked(String businessId, String userId) =>
      _revokedMemberKeys.contains(_memberKey(businessId, userId));

  static Future<void> hydrateFromDisk() async {
    try {
      final box = Hive.isBoxOpen(_revocationBoxName)
          ? Hive.box<String>(_revocationBoxName)
          : await Hive.openBox<String>(_revocationBoxName);
      final raw = box.get('state');
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final revs = decoded['revisions'] as Map<String, dynamic>? ?? const {};
      _highestRevisionByMember
        ..clear()
        ..addAll(revs.map((k, v) => MapEntry(k, (v as num).toInt())));
      _revokedEnvelopeIds
        ..clear()
        ..addAll(
          (decoded['revokedEnvelopeIds'] as List<dynamic>? ?? const []).map(
            (e) => e.toString(),
          ),
        );
      _revokedMemberKeys
        ..clear()
        ..addAll(
          (decoded['revokedMemberKeys'] as List<dynamic>? ?? const []).map(
            (e) => e.toString(),
          ),
        );
    } catch (_) {
      // Safe offline fallback
    }
  }

  static Future<void> _persistRevocations() async {
    try {
      final box = Hive.isBoxOpen(_revocationBoxName)
          ? Hive.box<String>(_revocationBoxName)
          : await Hive.openBox<String>(_revocationBoxName);
      await box.put(
        'state',
        jsonEncode({
          'revisions': _highestRevisionByMember,
          'revokedEnvelopeIds': _revokedEnvelopeIds.toList(),
          'revokedMemberKeys': _revokedMemberKeys.toList(),
        }),
      );
    } catch (_) {
      // Safe offline fallback
    }
  }

  static void configureRepositoryForTesting(
    TrustedMembershipRepository repository,
  ) {
    _repository = repository;
  }

  static void resetForTesting() {
    _highestRevisionByMember.clear();
    _highestClockByMember.clear();
    _revokedEnvelopeIds.clear();
    _revokedMemberKeys.clear();
    HiveCachedMembershipRepository.resetMemoryForTesting();
    _repository = HiveCachedMembershipRepository();
  }

  /// Verifies the asymmetric RSA-SHA256 signature on a server-issued envelope.
  /// Private signing keys remain strictly on the server.
  static bool verifyEnvelopeSignature(
    VerifiedAuthorityEnvelope envelope, {
    String? overridePublicKeyPem,
  }) {
    if (envelope.signatureBase64.trim().isEmpty ||
        envelope.businessId.trim().isEmpty ||
        envelope.userId.trim().isEmpty ||
        envelope.envelopeId.trim().isEmpty) {
      return false;
    }
    if (envelope.membership.businessId.trim() != envelope.businessId.trim() ||
        envelope.membership.userId.trim() != envelope.userId.trim()) {
      return false;
    }
    for (final assignment in envelope.assignments) {
      if (assignment.businessId.trim() != envelope.businessId.trim() ||
          assignment.userId.trim() != envelope.userId.trim() ||
          assignment.membershipId.trim() !=
              envelope.membership.membershipId.trim()) {
        return false;
      }
    }
    try {
      final parser = enc.RSAKeyParser();
      final dynamic pubKey = parser.parse(
        overridePublicKeyPem ?? TmgWorkspaceAuthorizationService.publicKeyPem,
      );
      final signer = enc.Signer(
        enc.RSASigner(enc.RSASignDigest.SHA256, publicKey: pubKey),
      );
      final sigBytes = base64Decode(envelope.signatureBase64.trim());
      return signer.verifyBytes(
        Uint8List.fromList(utf8.encode(envelope.canonicalPayload())),
        enc.Encrypted(sigBytes),
      );
    } catch (_) {
      return false;
    }
  }

  /// Validates and stores a server-signed authority envelope in the local cache.
  /// Rejects unsigned, tampered, or stale-revision replay envelopes.
  static Future<bool> ingestServerAuthorityEnvelope(
    VerifiedAuthorityEnvelope envelope, {
    String? overridePublicKeyPem,
  }) async {
    if (!verifyEnvelopeSignature(
      envelope,
      overridePublicKeyPem: overridePublicKeyPem,
    )) {
      await AuditLogService.record(
        businessId: envelope.businessId,
        actorName: envelope.userId,
        actorRole: 'UNVERIFIED',
        action: 'AUTHORITY_ENVELOPE_SIGNATURE_REJECTED',
        details:
            'Rejected invalid or tampered authority envelope ${envelope.envelopeId}',
      );
      return false;
    }

    if (_revokedEnvelopeIds.contains(envelope.envelopeId.trim())) {
      return false;
    }

    final mKey = _memberKey(envelope.businessId, envelope.userId);
    final knownRev = _highestRevisionByMember[mKey] ?? 0;
    if (_revokedMemberKeys.contains(mKey) &&
        envelope.authorityRevision <= knownRev) {
      return false;
    }
    if (envelope.authorityRevision < knownRev) {
      return false;
    }

    _revokedMemberKeys.remove(mKey);
    _highestRevisionByMember[mKey] = envelope.authorityRevision;
    await _persistRevocations();
    await _repository.cacheSignedEnvelope(envelope);
    return true;
  }

  /// Resolves effective permissions for a verified [userId] inside [businessId].
  /// Fails closed if signature, tenant scope, freshness, or revocation checks fail.
  static Future<EffectiveAuthorityDecision> resolveEffectiveAuthority({
    required String businessId,
    required String userId,
    String? branchId,
    String? department,
    bool isOffline = false,
    DateTime? nowUtc,
    String? overridePublicKeyPem,
  }) async {
    final cleanBiz = businessId.trim();
    final cleanUser = userId.trim();
    if (cleanBiz.isEmpty || cleanUser.isEmpty) {
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason: 'Missing tenant or user identity.',
      );
    }

    final mKey = _memberKey(cleanBiz, cleanUser);
    if (_revokedMemberKeys.contains(mKey)) {
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason: 'Member authority has been revoked.',
      );
    }

    final envelope = await _repository.getCachedEnvelope(
      businessId: cleanBiz,
      userId: cleanUser,
    );
    if (envelope == null) {
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason: 'No signed authority envelope found for member.',
      );
    }

    if (!verifyEnvelopeSignature(
      envelope,
      overridePublicKeyPem: overridePublicKeyPem,
    )) {
      await _repository.evictCachedEnvelope(
        businessId: cleanBiz,
        userId: cleanUser,
      );
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason: 'Authority envelope signature verification failed.',
      );
    }

    if (_revokedEnvelopeIds.contains(envelope.envelopeId.trim())) {
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason: 'Authority envelope has been revoked.',
      );
    }

    final knownRev = _highestRevisionByMember[mKey] ?? 0;
    if (envelope.authorityRevision < knownRev) {
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason: 'Stale authority revision rejected (replay protection).',
      );
    }

    if (envelope.businessId.trim() != cleanBiz ||
        envelope.userId.trim() != cleanUser) {
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason: 'Cross-tenant or user identity mismatch.',
      );
    }

    if (!envelope.membership.isActive) {
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason:
            'Tenant membership is ${envelope.membership.status.name}; access denied.',
      );
    }

    final now = (nowUtc ?? DateTime.now()).toUtc();
    final highestSeen = _highestClockByMember[mKey];
    if (highestSeen != null &&
        now.isBefore(highestSeen.subtract(const Duration(minutes: 5)))) {
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason: 'System clock rollback detected; authority rejected.',
      );
    }
    if (highestSeen == null || now.isAfter(highestSeen)) {
      _highestClockByMember[mKey] = now;
    }

    bool usingOfflineGrace = false;
    if (!now.isBefore(envelope.expiresAtUtc)) {
      final graceDeadline = envelope.expiresAtUtc.add(
        Duration(minutes: envelope.offlineGraceMinutes),
      );
      if (isOffline && now.isBefore(graceDeadline)) {
        usingOfflineGrace = true;
      } else {
        return EffectiveAuthorityDecision.denied(
          businessId: cleanBiz,
          userId: cleanUser,
          reason: 'Authority envelope expired.',
        );
      }
    }

    final matchingAssignments = envelope.assignments
        .where(
          (a) =>
              a.isEffectiveAt(now) &&
              a.matchesScope(branchId: branchId, department: department),
        )
        .toList();

    if (matchingAssignments.isEmpty) {
      return EffectiveAuthorityDecision.denied(
        businessId: cleanBiz,
        userId: cleanUser,
        reason: 'No active role assignments match the requested scope.',
      );
    }

    final activeRoles = matchingAssignments.map((a) => a.role).toSet().toList();
    final hasAuditorReadOnlyConstraint = activeRoles.contains(
      EnterpriseRole.auditorReadOnly,
    );

    final effectiveMap = <EnterpriseModule, Set<PermissionAction>>{};
    for (final role in activeRoles) {
      for (final module in EnterpriseModule.values) {
        final perms = EnterpriseRbacEngine.defaultPermissionsFor(role, module);
        if (perms.isEmpty) continue;
        final bucket = effectiveMap.putIfAbsent(
          module,
          () => <PermissionAction>{},
        );
        for (final action in perms) {
          // Separation-of-duties: if an active assignment carries auditorReadOnly,
          // mutating actions are suppressed across all modules.
          if (hasAuditorReadOnlyConstraint &&
              action != PermissionAction.view &&
              action != PermissionAction.export) {
            continue;
          }
          // Bounded offline grace restricts high-risk admin/delete actions.
          if (usingOfflineGrace &&
              (action == PermissionAction.admin ||
                  action == PermissionAction.delete)) {
            continue;
          }
          bucket.add(action);
        }
      }
    }

    return EffectiveAuthorityDecision(
      isAuthorized: true,
      businessId: cleanBiz,
      userId: cleanUser,
      department: envelope.membership.department,
      activeRoles: List.unmodifiable(activeRoles),
      effectivePermissions: Map.unmodifiable(
        effectiveMap.map((k, v) => MapEntry(k, Set.unmodifiable(v))),
      ),
      isOfflineGrace: usingOfflineGrace,
    );
  }

  /// Validates whether [grantor] is authorized to grant [targetRole] inside [targetBusinessId].
  /// Blocks self-escalation, non-owner grants, and cross-tenant role grants.
  static RoleGrantValidationResult validateRoleGrantRequest({
    required EffectiveAuthorityDecision grantor,
    required String targetBusinessId,
    required String targetUserId,
    required EnterpriseRole targetRole,
  }) {
    if (!grantor.isAuthorized) {
      return const RoleGrantValidationResult(
        isValid: false,
        reason: 'Grantor does not hold a valid, active authority session.',
      );
    }
    if (grantor.businessId.trim() != targetBusinessId.trim()) {
      return const RoleGrantValidationResult(
        isValid: false,
        reason: 'Cross-tenant role grant is strictly prohibited.',
      );
    }
    final isTenantOwner = grantor.activeRoles.contains(
      EnterpriseRole.bossOwner,
    );
    final isSystemAdmin = grantor.activeRoles.contains(
      EnterpriseRole.systemAdmin,
    );
    if (!isTenantOwner && !isSystemAdmin) {
      return const RoleGrantValidationResult(
        isValid: false,
        reason: 'Only an authorized Business Owner or scoped System Administrator may grant roles.',
      );
    }
    if (grantor.userId.trim() == targetUserId.trim() && !isTenantOwner) {
      return const RoleGrantValidationResult(
        isValid: false,
        reason: 'Self-granting or self-escalation of roles is prohibited.',
      );
    }
    if (targetRole == EnterpriseRole.systemAdmin && !isSystemAdmin) {
      return const RoleGrantValidationResult(
        isValid: false,
        reason: 'Tenant owners cannot grant platform SYSTEM_ADMIN privileges.',
      );
    }
    return const RoleGrantValidationResult(isValid: true);
  }

  /// Processes a server revocation event: bumps revision floor, evicts cached
  /// authority envelope, revokes active device sessions, and writes an audit record.
  static Future<void> applyServerRevocationEvent({
    required String businessId,
    required String targetUserId,
    required int newAuthorityRevision,
    required String revokedByUserId,
    required String revokedByRoleCode,
    String? revokedEnvelopeId,
    String? deviceIdToRevoke,
    String reason = 'Role or membership revoked by administrator',
  }) async {
    final cleanBiz = businessId.trim();
    final cleanUser = targetUserId.trim();
    final mKey = _memberKey(cleanBiz, cleanUser);

    final prevRev = _highestRevisionByMember[mKey] ?? 0;
    _highestRevisionByMember[mKey] = newAuthorityRevision > prevRev
        ? newAuthorityRevision
        : prevRev + 1;
    _revokedMemberKeys.add(mKey);
    if (revokedEnvelopeId != null && revokedEnvelopeId.trim().isNotEmpty) {
      _revokedEnvelopeIds.add(revokedEnvelopeId.trim());
    }

    await _persistRevocations();
    await _repository.evictCachedEnvelope(
      businessId: cleanBiz,
      userId: cleanUser,
    );

    if (deviceIdToRevoke != null && deviceIdToRevoke.trim().isNotEmpty) {
      await DeviceSessionService.revokeDevice(
        businessId: cleanBiz,
        targetDeviceId: deviceIdToRevoke.trim(),
        revokedBy: revokedByUserId.trim(),
      );
    }

    await AuditLogService.record(
      businessId: cleanBiz,
      actorName: revokedByUserId.trim(),
      actorRole: EnterpriseRole.fromCode(revokedByRoleCode).code,
      action: 'ENTERPRISE_AUTHORITY_REVOKED',
      details: 'Revoked enterprise authority for user=$cleanUser ($reason)',
    );
  }
}
