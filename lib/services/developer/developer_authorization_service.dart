import '../../models/developer/developer_identity_model.dart';
import '../enterprise/enterprise_p2_engine.dart';

class DeveloperAuthorizationService {
  static void validateDeveloperOwnership({
    required DeveloperIdentity session,
    required String targetDeveloperId,
  }) {
    if (!session.isActiveSession) {
      throw StateError('Developer session is suspended or inactive.');
    }
    if (session.developerId != targetDeveloperId) {
      throw StateError(
        'Ownership violation: developer ${session.developerId} cannot act on $targetDeveloperId.',
      );
    }
  }

  static void validateAppOwnership({
    required String actorDeveloperId,
    required MarketplaceAppListing app,
  }) {
    if (actorDeveloperId.trim().isEmpty ||
        app.developerId != actorDeveloperId) {
      throw StateError(
        'App ownership violation: $actorDeveloperId does not own ${app.appId} (${app.developerId}).',
      );
    }
  }

  static void validateOrganizationMembership({
    required DeveloperOrganization org,
    required String firebaseUid,
    Set<DeveloperOrgRole> allowedRoles = const {
      DeveloperOrgRole.owner,
      DeveloperOrgRole.admin,
      DeveloperOrgRole.engineer,
    },
  }) {
    final match = org.members.where(
      (m) => m.firebaseUid == firebaseUid && m.active,
    );
    if (match.isEmpty || !allowedRoles.contains(match.first.role)) {
      throw StateError(
        'Insufficient organization role for ${org.organizationId}.',
      );
    }
  }

  static AppCertificationTier minimumRequiredTierForScopes(
    List<String> permissions,
  ) {
    final normalized = permissions.map((p) => p.trim().toLowerCase()).toList();
    final requiresCertifiedSecure = normalized.any(
      (p) =>
          p.startsWith('payments:') ||
          p.startsWith('payroll:') ||
          p.startsWith('banking:') ||
          p.startsWith('admin:'),
    );
    if (requiresCertifiedSecure) {
      return AppCertificationTier.certifiedSecure;
    }

    final risk = EnterpriseP2Engine.evaluatePermissionRisk(permissions);
    switch (risk.level) {
      case PermissionRiskLevel.high:
        return AppCertificationTier.gold;
      case PermissionRiskLevel.medium:
        return AppCertificationTier.silver;
      case PermissionRiskLevel.low:
        return AppCertificationTier.bronze;
    }
  }

  static int _tierRank(AppCertificationTier tier) {
    switch (tier) {
      case AppCertificationTier.uncertified:
        return 0;
      case AppCertificationTier.bronze:
        return 1;
      case AppCertificationTier.silver:
        return 2;
      case AppCertificationTier.gold:
        return 3;
      case AppCertificationTier.certifiedSecure:
        return 4;
    }
  }

  static void enforceCertificationTierForInstall(MarketplaceAppListing app) {
    final requiredTier = minimumRequiredTierForScopes(app.requestedPermissions);
    if (_tierRank(app.certificationTier) < _tierRank(requiredTier)) {
      throw StateError(
        'App ${app.name} requires ${requiredTier.name} certification for install, but has ${app.certificationTier.name}.',
      );
    }
  }
}
