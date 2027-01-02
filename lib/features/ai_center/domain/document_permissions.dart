import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../services/firebase/firebase_auth_guard.dart';
import '../../../services/offline/tmg_store.dart';

enum DocumentPermission {
  viewDocuments,
  createDocuments,
  editDocuments,
  deleteDocuments,
  shareDocuments,
  exportDocuments,
  approveDocuments,
  manageTemplates,
  manageVault,
  manageCompliance,
  globalSearch,
}

/// Time-limited, tamper-evident offline authorization lease issued only by
/// verified local session entry points (PIN/Biometric/Store session).
class TmgAuthorizationLease {
  static const String _leaseSealSecret = 'TMG_OFFLINE_AUTH_LEASE_V1_2026';

  final String leaseId;
  final String userId;
  final String businessId;
  final String branchId;
  final String roleCode;
  final DateTime issuedAtUtc;
  final DateTime expiresAtUtc;
  final String seal;

  TmgAuthorizationLease._({
    required this.leaseId,
    required this.userId,
    required this.businessId,
    required this.branchId,
    required this.roleCode,
    required this.issuedAtUtc,
    required this.expiresAtUtc,
    required this.seal,
  });

  factory TmgAuthorizationLease.issue({
    required String userId,
    required String businessId,
    required String roleCode,
    String branchId = 'ALL',
    Duration ttl = const Duration(hours: 8),
    DateTime? nowUtc,
  }) {
    final issued = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    final expires = issued.add(ttl);
    final cleanUser = userId.trim();
    final cleanBiz = businessId.trim();
    final cleanBranch = branchId.trim().isEmpty ? 'ALL' : branchId.trim();
    final cleanRole = roleCode.trim().toUpperCase();
    final id = 'LEASE-${issued.microsecondsSinceEpoch}';
    final seal = _computeSeal(
      leaseId: id,
      userId: cleanUser,
      businessId: cleanBiz,
      branchId: cleanBranch,
      roleCode: cleanRole,
      issuedAtUtc: issued,
      expiresAtUtc: expires,
    );
    return TmgAuthorizationLease._(
      leaseId: id,
      userId: cleanUser,
      businessId: cleanBiz,
      branchId: cleanBranch,
      roleCode: cleanRole,
      issuedAtUtc: issued,
      expiresAtUtc: expires,
      seal: seal,
    );
  }

  static String _computeSeal({
    required String leaseId,
    required String userId,
    required String businessId,
    required String branchId,
    required String roleCode,
    required DateTime issuedAtUtc,
    required DateTime expiresAtUtc,
  }) {
    final payload =
        '$_leaseSealSecret|$leaseId|$userId|$businessId|$branchId|$roleCode|${issuedAtUtc.toIso8601String()}|${expiresAtUtc.toIso8601String()}';
    return sha256.convert(utf8.encode(payload)).toString();
  }

  bool isValidFor({
    required String expectedUserId,
    required String expectedBusinessId,
    required String expectedRoleCode,
    DateTime? atUtc,
  }) {
    final now = (atUtc ?? DateTime.now().toUtc()).toUtc();
    if (now.isAfter(expiresAtUtc) || now.isBefore(issuedAtUtc)) {
      return false;
    }
    if (userId != expectedUserId.trim() ||
        businessId != expectedBusinessId.trim() ||
        roleCode != expectedRoleCode.trim().toUpperCase()) {
      return false;
    }
    final expectedSeal = _computeSeal(
      leaseId: leaseId,
      userId: userId,
      businessId: businessId,
      branchId: branchId,
      roleCode: roleCode,
      issuedAtUtc: issuedAtUtc,
      expiresAtUtc: expiresAtUtc,
    );
    return seal == expectedSeal;
  }
}

class TmgUserContext {
  final String userId;
  final String userName;
  final String roleCode;
  final String businessId;
  final String? branchId;
  final String? authenticatedUid;
  final TmgAuthorizationLease? authorizationLease;
  final Set<DocumentPermission> _permissions;

  /// Audit 03 P0: Authoritative permissions are derived strictly from [roleCode].
  /// Any caller-supplied [permissions] set cannot escalate beyond role policy.
  TmgUserContext({
    required this.userId,
    required this.userName,
    required this.roleCode,
    required this.businessId,
    this.branchId,
    this.authenticatedUid,
    this.authorizationLease,
    Set<DocumentPermission>? permissions,
  }) : _permissions = Set<DocumentPermission>.unmodifiable(
         permissions == null
             ? permissionsForRole(roleCode)
             : permissions.intersection(permissionsForRole(roleCode)),
       );

  bool hasPermission(DocumentPermission permission) =>
      hasVerifiedIdentity && _permissions.contains(permission);

  bool get isPlatformWide => hasVerifiedIdentity && roleCode == 'ADMIN';

  /// Audit 03 P0: Never trusts raw non-empty strings. Requires either:
  /// 1. A live non-anonymous Firebase Auth UID matching [authenticatedUid], OR
  /// 2. A cryptographically sealed, unexpired [TmgAuthorizationLease] bound to
  ///    this actor's userId, businessId, and roleCode.
  bool get hasVerifiedIdentity {
    if (userId.trim().isEmpty ||
        userName.trim().isEmpty ||
        businessId.trim().isEmpty) {
      return false;
    }

    final liveUid = (FirebaseAuthGuard.currentUid ?? '').trim();
    final claimedUid = (authenticatedUid ?? '').trim();
    if (liveUid.isNotEmpty &&
        claimedUid.isNotEmpty &&
        liveUid == claimedUid &&
        !(FirebaseAuthGuard.currentUser?.isAnonymous ?? true)) {
      return true;
    }

    final lease = authorizationLease;
    if (lease != null &&
        lease.isValidFor(
          expectedUserId: userId,
          expectedBusinessId: businessId,
          expectedRoleCode: roleCode,
        )) {
      return true;
    }

    return false;
  }

  static Set<DocumentPermission> permissionsForRole(String roleCode) {
    final normalized = roleCode.trim().toUpperCase();
    return switch (normalized) {
      'ADMIN' => Set<DocumentPermission>.from(DocumentPermission.values),
      'BOSS' || 'OWNER' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.createDocuments,
        DocumentPermission.editDocuments,
        DocumentPermission.deleteDocuments,
        DocumentPermission.shareDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.approveDocuments,
        DocumentPermission.manageTemplates,
        DocumentPermission.manageVault,
        DocumentPermission.globalSearch,
      },
      'DOCUMENT_CONTROLLER' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.createDocuments,
        DocumentPermission.editDocuments,
        DocumentPermission.shareDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.manageTemplates,
        DocumentPermission.manageVault,
        DocumentPermission.globalSearch,
      },
      'COMPLIANCE_OFFICER' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.createDocuments,
        DocumentPermission.editDocuments,
        DocumentPermission.approveDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.manageVault,
        DocumentPermission.globalSearch,
      },
      'HR_MANAGER' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.createDocuments,
        DocumentPermission.editDocuments,
        DocumentPermission.shareDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.globalSearch,
      },
      'ACCOUNTING_MANAGER' || 'PROCUREMENT_MANAGER' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.createDocuments,
        DocumentPermission.editDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.globalSearch,
      },
      'AUDITOR' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.globalSearch,
      },
      'MANAGER' || 'SUPERVISOR' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.createDocuments,
        DocumentPermission.editDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.globalSearch,
      },
      _ => {DocumentPermission.viewDocuments},
    };
  }

  /// Issues a verified actor context with a sealed time-limited authorization lease.
  factory TmgUserContext.verified({
    required String userId,
    required String userName,
    required String roleCode,
    required String businessId,
    String? branchId,
    String? authenticatedUid,
    Duration leaseTtl = const Duration(hours: 8),
  }) {
    final cleanUser = userId.trim();
    final cleanBiz = businessId.trim();
    final cleanRole = roleCode.trim().toUpperCase();
    final lease =
        (cleanUser.isNotEmpty && cleanBiz.isNotEmpty && cleanRole.isNotEmpty)
        ? TmgAuthorizationLease.issue(
            userId: cleanUser,
            businessId: cleanBiz,
            branchId: branchId ?? 'ALL',
            roleCode: cleanRole,
            ttl: leaseTtl,
          )
        : null;
    return TmgUserContext(
      userId: cleanUser,
      userName: userName.trim(),
      roleCode: cleanRole,
      businessId: cleanBiz,
      branchId: branchId,
      authenticatedUid: authenticatedUid,
      authorizationLease: lease,
    );
  }

  /// Least-privilege read-only viewer with NO active authorization lease.
  factory TmgUserContext.readOnlyViewer({
    required String businessId,
    String userName = 'Read-Only Viewer',
    String? branchId,
  }) {
    final cleanBiz = businessId.trim();
    return TmgUserContext(
      userId: cleanBiz.isEmpty ? '' : '${cleanBiz}_VIEWER',
      userName: userName.trim().isEmpty ? 'Read-Only Viewer' : userName.trim(),
      roleCode: 'WORKER',
      businessId: cleanBiz,
      branchId: branchId,
      permissions: const {DocumentPermission.viewDocuments},
    );
  }

  /// Resolves an authoritative actor from the active [TmgStore] session and
  /// binds either the live Firebase UID or a sealed 8-hour offline lease.
  factory TmgUserContext.fromStore(TmgStore store) {
    final rawRole = (store.currentUserRole ?? '').trim().toUpperCase();
    if (rawRole.isEmpty) {
      return TmgUserContext.readOnlyViewer(
        businessId: store.activeBusiness.id,
        userName: 'Unauthenticated Session',
      );
    }

    final biz = store.activeBusiness;
    if (biz.isBlocked) {
      return TmgUserContext.readOnlyViewer(
        businessId: biz.id,
        userName: 'Suspended Session',
      );
    }

    final actorName = store.loggedInUserName.trim().isNotEmpty
        ? store.loggedInUserName.trim()
        : (rawRole == 'ADMIN'
              ? 'TMG Super Admin'
              : (rawRole == 'BOSS' || rawRole == 'OWNER'
                    ? biz.bossName
                    : 'Staff Member'));

    final verifiedUid = (FirebaseAuthGuard.currentUid ?? '').trim();
    final stableUserId = verifiedUid.isNotEmpty
        ? verifiedUid
        : '${biz.id}_${rawRole}_${actorName.toLowerCase().replaceAll(RegExp(r'\s+'), '_')}';

    final lease = TmgAuthorizationLease.issue(
      userId: stableUserId,
      businessId: biz.id,
      branchId: store.loggedInBranchId ?? 'ALL',
      roleCode: rawRole,
    );

    return TmgUserContext(
      userId: stableUserId,
      userName: actorName,
      roleCode: rawRole,
      businessId: biz.id,
      branchId: store.loggedInBranchId,
      authenticatedUid: verifiedUid.isEmpty ? null : verifiedUid,
      authorizationLease: lease,
      permissions: permissionsForRole(rawRole),
    );
  }

  /// Online resolver that validates Firebase custom claims via [FirebaseAuthGuard].
  static Future<TmgUserContext> resolveVerifiedFromFirebase({
    required String expectedBusinessId,
    required String fallbackDisplayName,
  }) async {
    final claims = await FirebaseAuthGuard.resolveVerifiedActorClaims(
      expectedBusinessId: expectedBusinessId,
    );
    if (claims == null) {
      return TmgUserContext.readOnlyViewer(
        businessId: expectedBusinessId,
        userName: 'Unverified Firebase Session',
      );
    }
    final uid = claims['uid'] as String;
    final bizId = claims['businessId'] as String;
    final role = claims['role'] as String;
    final branchId = claims['branchId'] as String;
    final lease = TmgAuthorizationLease.issue(
      userId: uid,
      businessId: bizId,
      branchId: branchId,
      roleCode: role,
    );
    return TmgUserContext(
      userId: uid,
      userName: fallbackDisplayName.trim().isEmpty
          ? (claims['email']?.toString() ?? uid)
          : fallbackDisplayName.trim(),
      roleCode: role,
      businessId: bizId,
      branchId: branchId,
      authenticatedUid: uid,
      authorizationLease: lease,
      permissions: permissionsForRole(role),
    );
  }
}
