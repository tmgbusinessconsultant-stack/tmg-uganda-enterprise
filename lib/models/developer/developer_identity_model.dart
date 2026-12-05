class DeveloperIdentity {
  final String developerId;
  final String firebaseUid;
  final String organizationId;
  final String ownerUserId;
  final String companyName;
  final String email;
  final bool emailVerified;
  final bool mfaEnabled;
  final bool suspended;
  final String status; // PENDING_KYC, APPROVED, SUSPENDED
  final DateTime registeredAtUtc;

  const DeveloperIdentity({
    required this.developerId,
    required this.firebaseUid,
    required this.organizationId,
    required this.ownerUserId,
    required this.companyName,
    required this.email,
    this.emailVerified = false,
    this.mfaEnabled = false,
    this.suspended = false,
    this.status = 'APPROVED',
    required this.registeredAtUtc,
  });

  bool get isActiveSession => !suspended && status != 'SUSPENDED';

  Map<String, dynamic> toMap() => {
        'developerId': developerId,
        'firebaseUid': firebaseUid,
        'organizationId': organizationId,
        'ownerUserId': ownerUserId,
        'companyName': companyName,
        'email': email,
        'emailVerified': emailVerified,
        'mfaEnabled': mfaEnabled,
        'suspended': suspended,
        'status': status,
        'registeredAtUtc': registeredAtUtc.toIso8601String(),
      };

  factory DeveloperIdentity.fromMap(Map<String, dynamic> map) => DeveloperIdentity(
        developerId: (map['developerId'] ?? '').toString(),
        firebaseUid: (map['firebaseUid'] ?? '').toString(),
        organizationId: (map['organizationId'] ?? '').toString(),
        ownerUserId: (map['ownerUserId'] ?? '').toString(),
        companyName: (map['companyName'] ?? '').toString(),
        email: (map['email'] ?? '').toString(),
        emailVerified: map['emailVerified'] == true,
        mfaEnabled: map['mfaEnabled'] == true,
        suspended: map['suspended'] == true,
        status: (map['status'] ?? 'APPROVED').toString(),
        registeredAtUtc: DateTime.tryParse((map['registeredAtUtc'] ?? '').toString()) ??
            DateTime.now().toUtc(),
      );
}

enum DeveloperOrgRole { owner, admin, engineer, finance, support, auditor }

class DeveloperMember {
  final String memberId;
  final String organizationId;
  final String firebaseUid;
  final String email;
  final DeveloperOrgRole role;
  final bool active;

  const DeveloperMember({
    required this.memberId,
    required this.organizationId,
    required this.firebaseUid,
    required this.email,
    required this.role,
    this.active = true,
  });
}

class DeveloperOrganization {
  final String organizationId;
  final String ownerUserId;
  final String legalName;
  final String countryCode;
  final String taxId;
  final List<DeveloperMember> members;

  const DeveloperOrganization({
    required this.organizationId,
    required this.ownerUserId,
    required this.legalName,
    required this.countryCode,
    required this.taxId,
    this.members = const [],
  });
}