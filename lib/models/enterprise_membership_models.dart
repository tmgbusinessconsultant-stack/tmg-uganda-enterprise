import '../services/security/enterprise_rbac_engine.dart';

enum MembershipStatus {
  active,
  suspended,
  revoked;

  static MembershipStatus fromCode(String? raw) {
    final norm = (raw ?? '').trim().toLowerCase();
    return MembershipStatus.values.firstWhere(
      (s) => s.name == norm,
      orElse: () => MembershipStatus.revoked,
    );
  }
}

enum AssignmentStatus {
  active,
  revoked,
  expired;

  static AssignmentStatus fromCode(String? raw) {
    final norm = (raw ?? '').trim().toLowerCase();
    return AssignmentStatus.values.firstWhere(
      (s) => s.name == norm,
      orElse: () => AssignmentStatus.revoked,
    );
  }
}

class EnterpriseTenantMembership {
  final String membershipId;
  final String businessId;
  final String userId;
  final String displayName;
  final String? verifiedEmail;
  final String department;
  final String jobTitle;
  final MembershipStatus status;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  const EnterpriseTenantMembership({
    required this.membershipId,
    required this.businessId,
    required this.userId,
    required this.displayName,
    this.verifiedEmail,
    required this.department,
    required this.jobTitle,
    this.status = MembershipStatus.active,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  bool get isActive => status == MembershipStatus.active;

  String canonicalString() =>
      '${membershipId.trim()}|${businessId.trim()}|${userId.trim()}|${department.trim()}|${jobTitle.trim()}|${status.name}|${updatedAtUtc.toUtc().toIso8601String()}';

  Map<String, dynamic> toJson() => {
    'membershipId': membershipId,
    'businessId': businessId,
    'userId': userId,
    'displayName': displayName,
    if (verifiedEmail != null) 'verifiedEmail': verifiedEmail,
    'department': department,
    'jobTitle': jobTitle,
    'status': status.name,
    'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
    'updatedAtUtc': updatedAtUtc.toUtc().toIso8601String(),
  };

  static EnterpriseTenantMembership? fromJson(Map<String, dynamic> map) {
    try {
      final membershipId = (map['membershipId'] ?? '').toString().trim();
      final businessId = (map['businessId'] ?? '').toString().trim();
      final userId = (map['userId'] ?? '').toString().trim();
      if (membershipId.isEmpty || businessId.isEmpty || userId.isEmpty) {
        return null;
      }
      return EnterpriseTenantMembership(
        membershipId: membershipId,
        businessId: businessId,
        userId: userId,
        displayName: (map['displayName'] ?? '').toString().trim(),
        verifiedEmail: map['verifiedEmail']?.toString().trim(),
        department: (map['department'] ?? 'General').toString().trim(),
        jobTitle: (map['jobTitle'] ?? 'Staff').toString().trim(),
        status: MembershipStatus.fromCode(map['status']?.toString()),
        createdAtUtc: DateTime.parse(map['createdAtUtc'].toString()).toUtc(),
        updatedAtUtc: DateTime.parse(map['updatedAtUtc'].toString()).toUtc(),
      );
    } catch (_) {
      return null;
    }
  }
}

class EnterpriseRoleAssignment {
  final String assignmentId;
  final String membershipId;
  final String businessId;
  final String userId;
  final EnterpriseRole role;
  final String branchScopeId;
  final String? departmentScope;
  final AssignmentStatus status;
  final String grantedByUserId;
  final DateTime grantedAtUtc;
  final DateTime? expiresAtUtc;
  final String? revokedByUserId;
  final DateTime? revokedAtUtc;
  final String? revocationReason;

  const EnterpriseRoleAssignment({
    required this.assignmentId,
    required this.membershipId,
    required this.businessId,
    required this.userId,
    required this.role,
    this.branchScopeId = 'ALL',
    this.departmentScope,
    this.status = AssignmentStatus.active,
    required this.grantedByUserId,
    required this.grantedAtUtc,
    this.expiresAtUtc,
    this.revokedByUserId,
    this.revokedAtUtc,
    this.revocationReason,
  });

  bool isEffectiveAt(DateTime atUtc) {
    if (status != AssignmentStatus.active) return false;
    if (revokedAtUtc != null) return false;
    if (expiresAtUtc != null &&
        !atUtc.toUtc().isBefore(expiresAtUtc!.toUtc())) {
      return false;
    }
    return true;
  }

  bool matchesScope({String? branchId, String? department}) {
    final normBranchScope = branchScopeId.trim();
    if (normBranchScope.isNotEmpty &&
        normBranchScope.toUpperCase() != 'ALL' &&
        branchId != null &&
        branchId.trim().isNotEmpty &&
        branchId.trim() != normBranchScope) {
      return false;
    }
    final normDeptScope = (departmentScope ?? '').trim();
    if (normDeptScope.isNotEmpty &&
        normDeptScope.toUpperCase() != 'ALL' &&
        department != null &&
        department.trim().isNotEmpty &&
        department.trim().toLowerCase() != normDeptScope.toLowerCase()) {
      return false;
    }
    return true;
  }

  String canonicalString() =>
      '${assignmentId.trim()}|${membershipId.trim()}|${businessId.trim()}|${userId.trim()}|${role.code}|${branchScopeId.trim()}|${(departmentScope ?? '').trim()}|${status.name}|${grantedByUserId.trim()}|${grantedAtUtc.toUtc().toIso8601String()}|${expiresAtUtc?.toUtc().toIso8601String() ?? ''}|${revokedAtUtc?.toUtc().toIso8601String() ?? ''}';

  Map<String, dynamic> toJson() => {
    'assignmentId': assignmentId,
    'membershipId': membershipId,
    'businessId': businessId,
    'userId': userId,
    'role': role.code,
    'branchScopeId': branchScopeId,
    if (departmentScope != null) 'departmentScope': departmentScope,
    'status': status.name,
    'grantedByUserId': grantedByUserId,
    'grantedAtUtc': grantedAtUtc.toUtc().toIso8601String(),
    if (expiresAtUtc != null)
      'expiresAtUtc': expiresAtUtc!.toUtc().toIso8601String(),
    if (revokedByUserId != null) 'revokedByUserId': revokedByUserId,
    if (revokedAtUtc != null)
      'revokedAtUtc': revokedAtUtc!.toUtc().toIso8601String(),
    if (revocationReason != null) 'revocationReason': revocationReason,
  };

  static EnterpriseRoleAssignment? fromJson(Map<String, dynamic> map) {
    try {
      final assignmentId = (map['assignmentId'] ?? '').toString().trim();
      final membershipId = (map['membershipId'] ?? '').toString().trim();
      final businessId = (map['businessId'] ?? '').toString().trim();
      final userId = (map['userId'] ?? '').toString().trim();
      final rawRole = (map['role'] ?? '').toString().trim();
      if (assignmentId.isEmpty ||
          membershipId.isEmpty ||
          businessId.isEmpty ||
          userId.isEmpty ||
          rawRole.isEmpty) {
        return null;
      }
      return EnterpriseRoleAssignment(
        assignmentId: assignmentId,
        membershipId: membershipId,
        businessId: businessId,
        userId: userId,
        role: EnterpriseRole.fromCode(rawRole),
        branchScopeId: (map['branchScopeId'] ?? 'ALL').toString().trim(),
        departmentScope: map['departmentScope']?.toString().trim(),
        status: AssignmentStatus.fromCode(map['status']?.toString()),
        grantedByUserId: (map['grantedByUserId'] ?? '').toString().trim(),
        grantedAtUtc: DateTime.parse(map['grantedAtUtc'].toString()).toUtc(),
        expiresAtUtc: map['expiresAtUtc'] != null
            ? DateTime.parse(map['expiresAtUtc'].toString()).toUtc()
            : null,
        revokedByUserId: map['revokedByUserId']?.toString().trim(),
        revokedAtUtc: map['revokedAtUtc'] != null
            ? DateTime.parse(map['revokedAtUtc'].toString()).toUtc()
            : null,
        revocationReason: map['revocationReason']?.toString().trim(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Server-signed, time-bounded authority envelope.
/// Private signing keys reside strictly server-side; Flutter only verifies signatures.
class VerifiedAuthorityEnvelope {
  final String envelopeId;
  final String businessId;
  final String userId;
  final int authorityRevision;
  final DateTime issuedAtUtc;
  final DateTime expiresAtUtc;
  final int offlineGraceMinutes;
  final EnterpriseTenantMembership membership;
  final List<EnterpriseRoleAssignment> assignments;
  final String signatureBase64;

  const VerifiedAuthorityEnvelope({
    required this.envelopeId,
    required this.businessId,
    required this.userId,
    required this.authorityRevision,
    required this.issuedAtUtc,
    required this.expiresAtUtc,
    this.offlineGraceMinutes = 60,
    required this.membership,
    required this.assignments,
    required this.signatureBase64,
  });

  String canonicalPayload() {
    final sortedAssignments = [...assignments]
      ..sort((a, b) => a.assignmentId.compareTo(b.assignmentId));
    final assignmentsJoined = sortedAssignments
        .map((a) => a.canonicalString())
        .join(';');
    return '${envelopeId.trim()}|${businessId.trim()}|${userId.trim()}|$authorityRevision|${issuedAtUtc.toUtc().toIso8601String()}|${expiresAtUtc.toUtc().toIso8601String()}|$offlineGraceMinutes|${membership.canonicalString()}|$assignmentsJoined';
  }

  Map<String, dynamic> toJson() => {
    'envelopeId': envelopeId,
    'businessId': businessId,
    'userId': userId,
    'authorityRevision': authorityRevision,
    'issuedAtUtc': issuedAtUtc.toUtc().toIso8601String(),
    'expiresAtUtc': expiresAtUtc.toUtc().toIso8601String(),
    'offlineGraceMinutes': offlineGraceMinutes,
    'membership': membership.toJson(),
    'assignments': assignments.map((a) => a.toJson()).toList(),
    'signatureBase64': signatureBase64,
  };

  static VerifiedAuthorityEnvelope? fromJson(Map<String, dynamic> map) {
    try {
      final envelopeId = (map['envelopeId'] ?? '').toString().trim();
      final businessId = (map['businessId'] ?? '').toString().trim();
      final userId = (map['userId'] ?? '').toString().trim();
      final sig = (map['signatureBase64'] ?? '').toString().trim();
      final memRaw = map['membership'];
      if (envelopeId.isEmpty ||
          businessId.isEmpty ||
          userId.isEmpty ||
          sig.isEmpty ||
          memRaw is! Map) {
        return null;
      }
      final membership = EnterpriseTenantMembership.fromJson(
        Map<String, dynamic>.from(memRaw),
      );
      if (membership == null) return null;

      final rawList = map['assignments'];
      final parsedAssignments = <EnterpriseRoleAssignment>[];
      if (rawList is List) {
        for (final item in rawList) {
          if (item is Map) {
            final parsed = EnterpriseRoleAssignment.fromJson(
              Map<String, dynamic>.from(item),
            );
            if (parsed == null) return null;
            parsedAssignments.add(parsed);
          }
        }
      }

      return VerifiedAuthorityEnvelope(
        envelopeId: envelopeId,
        businessId: businessId,
        userId: userId,
        authorityRevision:
            int.tryParse((map['authorityRevision'] ?? '1').toString()) ?? 1,
        issuedAtUtc: DateTime.parse(map['issuedAtUtc'].toString()).toUtc(),
        expiresAtUtc: DateTime.parse(map['expiresAtUtc'].toString()).toUtc(),
        offlineGraceMinutes:
            int.tryParse((map['offlineGraceMinutes'] ?? '60').toString()) ?? 60,
        membership: membership,
        assignments: List.unmodifiable(parsedAssignments),
        signatureBase64: sig,
      );
    } catch (_) {
      return null;
    }
  }
}

class EffectiveAuthorityDecision {
  final bool isAuthorized;
  final String businessId;
  final String userId;
  final String department;
  final List<EnterpriseRole> activeRoles;
  final Map<EnterpriseModule, Set<PermissionAction>> effectivePermissions;
  final bool isOfflineGrace;
  final String denialReason;

  const EffectiveAuthorityDecision({
    required this.isAuthorized,
    required this.businessId,
    required this.userId,
    this.department = '',
    this.activeRoles = const <EnterpriseRole>[],
    this.effectivePermissions =
        const <EnterpriseModule, Set<PermissionAction>>{},
    this.isOfflineGrace = false,
    this.denialReason = '',
  });

  factory EffectiveAuthorityDecision.denied({
    required String businessId,
    required String userId,
    required String reason,
  }) {
    return EffectiveAuthorityDecision(
      isAuthorized: false,
      businessId: businessId,
      userId: userId,
      denialReason: reason,
    );
  }

  bool canPerform(EnterpriseModule module, PermissionAction action) {
    if (!isAuthorized) return false;
    final allowed = effectivePermissions[module];
    if (allowed == null) return false;
    return allowed.contains(action);
  }
}
