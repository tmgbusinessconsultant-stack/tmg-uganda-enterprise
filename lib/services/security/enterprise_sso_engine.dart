import '../../core/utils/id_generator.dart';
import '../offline/tmg_store.dart';
import 'audit_log_service.dart';

enum SsoIdentityProvider {
  microsoftEntraId(
    'Microsoft Entra ID (Azure AD)',
    'OIDC / SAML 2.0 Tenant Federation',
  ),
  googleWorkspace('Google Workspace', 'OAuth 2.0 / OIDC Cloud Identity'),
  corporateOidc('Corporate Okta / OIDC', 'Enterprise Custom Identity Provider');

  final String label;
  final String protocol;
  const SsoIdentityProvider(this.label, this.protocol);
}

class CorporateDomainPolicy {
  final String id;
  final String businessId;
  final String domain;
  final SsoIdentityProvider provider;
  final String tenantId;
  final String defaultRole;
  bool enforceStrictDomain;
  bool requireMfa;
  bool isActive;

  CorporateDomainPolicy({
    required this.id,
    required this.businessId,
    required this.domain,
    required this.provider,
    required this.tenantId,
    this.defaultRole = 'WORKER',
    this.enforceStrictDomain = true,
    this.requireMfa = true,
    this.isActive = true,
  });
}

class SsoProvisionedSession {
  final bool allowed;
  final String email;
  final String? matchedDomain;
  final SsoIdentityProvider? provider;
  final String provisionedRole;
  final bool mfaVerified;
  final String message;

  const SsoProvisionedSession({
    required this.allowed,
    required this.email,
    this.matchedDomain,
    this.provider,
    required this.provisionedRole,
    required this.mfaVerified,
    required this.message,
  });
}

class EnterpriseSsoEngine {
  static final List<CorporateDomainPolicy> _policies = [];
  static final List<SsoProvisionedSession> _recentSessions = [];

  static List<CorporateDomainPolicy> policiesForBusiness(String businessId) =>
      _policies.where((p) => p.businessId == businessId).toList();

  static List<SsoProvisionedSession> get recentSessions =>
      List.unmodifiable(_recentSessions);

  static void clearForTest() {
    _policies.clear();
    _recentSessions.clear();
  }

  static Future<CorporateDomainPolicy> registerDomainPolicy({
    required TmgStore store,
    required String domain,
    required SsoIdentityProvider provider,
    required String tenantId,
    String defaultRole = 'WORKER',
    bool enforceStrictDomain = true,
    bool requireMfa = true,
  }) async {
    final biz = store.activeBusiness;
    final cleanDomain = domain.trim().toLowerCase().replaceAll('@', '');
    final policy = CorporateDomainPolicy(
      id: IdGenerator.next('SSO'),
      businessId: biz.id,
      domain: cleanDomain,
      provider: provider,
      tenantId: tenantId.trim(),
      defaultRole: defaultRole.toUpperCase(),
      enforceStrictDomain: enforceStrictDomain,
      requireMfa: requireMfa,
    );
    _policies.removeWhere(
      (p) => p.businessId == biz.id && p.domain == cleanDomain,
    );
    _policies.insert(0, policy);

    await AuditLogService.record(
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isNotEmpty
          ? store.loggedInUserName
          : 'Identity Admin',
      businessId: biz.id,
      action: 'SSO_DOMAIN_CONFIGURED: @$cleanDomain',
      details:
          'Provider: ${provider.label} • Tenant: ${policy.tenantId} • Default Role: ${policy.defaultRole}',
    );
    return policy;
  }

  static String _resolveProvisionedRole(String localPart, String fallbackRole) {
    final lower = localPart.toLowerCase();
    if (lower.startsWith('ceo') ||
        lower.startsWith('founder') ||
        lower.startsWith('admin') ||
        lower.startsWith('director')) {
      return 'BOSS';
    }
    if (lower.startsWith('mgr') ||
        lower.startsWith('manager') ||
        lower.startsWith('sup') ||
        lower.startsWith('lead')) {
      return 'SUPERVISOR';
    }
    return fallbackRole;
  }

  static Future<SsoProvisionedSession> authenticateCorporateEmail({
    required TmgStore store,
    required String corporateEmail,
    bool mfaPassed = true,
  }) async {
    final biz = store.activeBusiness;
    final normalized = corporateEmail.trim().toLowerCase();
    final parts = normalized.split('@');

    if (parts.length != 2 || parts.first.isEmpty || parts.last.isEmpty) {
      return SsoProvisionedSession(
        allowed: false,
        email: normalized,
        provisionedRole: 'NONE',
        mfaVerified: false,
        message: 'Invalid corporate email format.',
      );
    }

    final localPart = parts.first;
    final emailDomain = parts.last;
    final bizPolicies = _policies
        .where((p) => p.businessId == biz.id && p.isActive)
        .toList();

    final matched = bizPolicies
        .where((p) => p.domain == emailDomain)
        .firstOrNull;

    if (matched == null) {
      final strictActive = bizPolicies.any((p) => p.enforceStrictDomain);
      final outcome = SsoProvisionedSession(
        allowed: false,
        email: normalized,
        provisionedRole: 'NONE',
        mfaVerified: false,
        message: strictActive
            ? 'Access denied: @$emailDomain is not an authorized corporate SSO domain.'
            : 'No active SSO domain policy registered for @$emailDomain.',
      );
      _recentSessions.insert(0, outcome);
      await AuditLogService.record(
        actorRole: 'SSO_GATEWAY',
        actorName: normalized,
        businessId: biz.id,
        action: 'SSO_LOGIN_BLOCKED',
        details: outcome.message,
      );
      return outcome;
    }

    if (matched.requireMfa && !mfaPassed) {
      final outcome = SsoProvisionedSession(
        allowed: false,
        email: normalized,
        matchedDomain: matched.domain,
        provider: matched.provider,
        provisionedRole: 'NONE',
        mfaVerified: false,
        message:
            'MFA verification required by ${matched.provider.label} policy for @${matched.domain}.',
      );
      _recentSessions.insert(0, outcome);
      return outcome;
    }

    final provisionedRole = _resolveProvisionedRole(
      localPart,
      matched.defaultRole,
    );
    final outcome = SsoProvisionedSession(
      allowed: true,
      email: normalized,
      matchedDomain: matched.domain,
      provider: matched.provider,
      provisionedRole: provisionedRole,
      mfaVerified: mfaPassed,
      message:
          'Authenticated via ${matched.provider.label} (@${matched.domain}) • Auto-provisioned role: $provisionedRole.',
    );
    _recentSessions.insert(0, outcome);

    await AuditLogService.record(
      actorRole: provisionedRole,
      actorName: normalized,
      businessId: biz.id,
      action: 'SSO_LOGIN_PROVISIONED (${matched.provider.name})',
      details: outcome.message,
    );
    return outcome;
  }
}
