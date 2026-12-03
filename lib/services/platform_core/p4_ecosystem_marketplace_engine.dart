import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../integrations/enterprise_api_integration_hub.dart';
import '../security/audit_log_service.dart';

enum DeveloperVerificationStatus {
  pending,
  verified,
  suspended,
}

enum AppCertificationStatus {
  draft,
  inReview,
  rejected,
  certified,
  published,
  suspended,
}

class DeveloperPartnerProfile {
  final String developerId;
  final String organizationName;
  final String contactEmail;
  final String websiteUrl;
  DeveloperVerificationStatus status;
  final DateTime registeredAtUtc;

  DeveloperPartnerProfile({
    required this.developerId,
    required this.organizationName,
    required this.contactEmail,
    required this.websiteUrl,
    this.status = DeveloperVerificationStatus.pending,
    required this.registeredAtUtc,
  });
}

/// Architecture Section 11 P4 Gate:
/// Provider connectors and marketplace apps launch only after end-to-end integration,
/// security, reconciliation, and operational evidence are verified.
class ConnectorReadinessEvidence {
  final bool e2eIntegrationVerified;
  final bool securityAuditPassed;
  final bool reconciliationVerified;
  final bool operationalRunbookVerified;
  final String evidenceReferenceId;

  const ConnectorReadinessEvidence({
    this.e2eIntegrationVerified = false,
    this.securityAuditPassed = false,
    this.reconciliationVerified = false,
    this.operationalRunbookVerified = false,
    this.evidenceReferenceId = '',
  });

  bool get isComplete =>
      e2eIntegrationVerified &&
      securityAuditPassed &&
      reconciliationVerified &&
      operationalRunbookVerified &&
      evidenceReferenceId.trim().isNotEmpty;
}

class MarketplaceAppSubmission {
  final String appId;
  final String developerId;
  final String name;
  final String category; // PAYMENT_CONNECTOR | ACCOUNTING_SYNC | TAX_ENGINE | LOGISTICS | BI
  final String version;
  final double monthlyPriceUsd;
  final Set<ApiScope> requestedScopes;
  final Set<String> webhookEvents;
  final String webhookCallbackUrl;
  ConnectorReadinessEvidence evidence;
  AppCertificationStatus status;
  String? reviewNote;
  final DateTime submittedAtUtc;
  DateTime? certifiedAtUtc;

  MarketplaceAppSubmission({
    required this.appId,
    required this.developerId,
    required this.name,
    required this.category,
    required this.version,
    this.monthlyPriceUsd = 0.0,
    required this.requestedScopes,
    this.webhookEvents = const <String>{},
    this.webhookCallbackUrl = '',
    this.evidence = const ConnectorReadinessEvidence(),
    this.status = AppCertificationStatus.inReview,
    this.reviewNote,
    required this.submittedAtUtc,
    this.certifiedAtUtc,
  });
}

class TenantInstalledApp {
  final String installationId;
  final String businessId;
  final String appId;
  final String appName;
  final String developerId;
  final String issuedApiKeyId;
  final String issuedApiKeyPlaintextPreview;
  final Set<ApiScope> grantedScopes;
  final String? webhookId;
  final DateTime installedAtUtc;
  bool active;

  TenantInstalledApp({
    required this.installationId,
    required this.businessId,
    required this.appId,
    required this.appName,
    required this.developerId,
    required this.issuedApiKeyId,
    required this.issuedApiKeyPlaintextPreview,
    required this.grantedScopes,
    this.webhookId,
    required this.installedAtUtc,
    this.active = true,
  });
}

class PartnerSupportTicket {
  final String ticketId;
  final String developerId;
  final String businessId;
  final String subject;
  final String severity; // P1_CRITICAL | P2_HIGH | P3_NORMAL
  String status; // OPEN | IN_PROGRESS | RESOLVED
  String? resolutionNote;
  final DateTime createdAtUtc;
  DateTime? resolvedAtUtc;

  PartnerSupportTicket({
    required this.ticketId,
    required this.developerId,
    required this.businessId,
    required this.subject,
    this.severity = 'P3_NORMAL',
    this.status = 'OPEN',
    this.resolutionNote,
    required this.createdAtUtc,
    this.resolvedAtUtc,
  });
}

class MarketplaceBillingEntry {
  final String invoiceId;
  final String businessId;
  final String appId;
  final String developerId;
  final double grossAmountUsd;
  final double platformFeeUsd;
  final double partnerNetPayoutUsd;
  final DateTime billedAtUtc;

  const MarketplaceBillingEntry({
    required this.invoiceId,
    required this.businessId,
    required this.appId,
    required this.developerId,
    required this.grossAmountUsd,
    required this.platformFeeUsd,
    required this.partnerNetPayoutUsd,
    required this.billedAtUtc,
  });
}

class P4EcosystemMarketplaceEngine {
  static final Map<String, DeveloperPartnerProfile> _developers = <String, DeveloperPartnerProfile>{};
  static final Map<String, MarketplaceAppSubmission> _apps = <String, MarketplaceAppSubmission>{};
  static final List<TenantInstalledApp> _installations = <TenantInstalledApp>[];
  static final List<PartnerSupportTicket> _tickets = <PartnerSupportTicket>[];
  static final List<MarketplaceBillingEntry> _billingLedger = <MarketplaceBillingEntry>[];
  static int _seq = 0;

  static void clearForTest() {
    _developers.clear();
    _apps.clear();
    _installations.clear();
    _tickets.clear();
    _billingLedger.clear();
    _seq = 0;
  }

  static List<MarketplaceAppSubmission> publishedCatalog() => _apps.values
      .where((a) => a.status == AppCertificationStatus.published)
      .toList();

  static List<TenantInstalledApp> installationsForBusiness(String businessId) =>
      _installations.where((i) => i.businessId == businessId.trim() && i.active).toList();

  static List<MarketplaceBillingEntry> billingForDeveloper(String developerId) =>
      _billingLedger.where((b) => b.developerId == developerId.trim()).toList();

  static Future<DeveloperPartnerProfile> registerDeveloper({
    required String organizationName,
    required String contactEmail,
    required String websiteUrl,
  }) async {
    _seq++;
    final devId = 'dev_${DateTime.now().microsecondsSinceEpoch}_$_seq';
    final profile = DeveloperPartnerProfile(
      developerId: devId,
      organizationName: organizationName.trim(),
      contactEmail: contactEmail.trim(),
      websiteUrl: websiteUrl.trim(),
      status: DeveloperVerificationStatus.pending,
      registeredAtUtc: DateTime.now().toUtc(),
    );
    _developers[devId] = profile;
    await AuditLogService.record(
      actorRole: 'PARTNER_DEVELOPER',
      actorName: profile.organizationName,
      businessId: 'ECOSYSTEM_GLOBAL',
      action: 'PARTNER_DEVELOPER_REGISTERED',
      details: 'Developer $devId (${profile.organizationName}) registered.',
    );
    return profile;
  }

  static Future<String?> verifyDeveloper({
    required String developerId,
    required bool approved,
    required String reviewerName,
  }) async {
    final dev = _developers[developerId.trim()];
    if (dev == null) return 'Developer profile not found.';
    dev.status = approved
        ? DeveloperVerificationStatus.verified
        : DeveloperVerificationStatus.suspended;
    await AuditLogService.record(
      actorRole: 'PLATFORM_ADMIN',
      actorName: reviewerName,
      businessId: 'ECOSYSTEM_GLOBAL',
      action: approved ? 'PARTNER_DEVELOPER_VERIFIED' : 'PARTNER_DEVELOPER_SUSPENDED',
      details: 'Developer ${dev.developerId} status set to ${dev.status.name}.',
    );
    return null;
  }

  static Future<MarketplaceAppSubmission> submitAppForReview({
    required String developerId,
    required String name,
    required String category,
    required String version,
    double monthlyPriceUsd = 0.0,
    required Set<ApiScope> requestedScopes,
    Set<String> webhookEvents = const <String>{},
    String webhookCallbackUrl = '',
    ConnectorReadinessEvidence evidence = const ConnectorReadinessEvidence(),
  }) async {
    final dev = _developers[developerId.trim()];
    if (dev == null) {
      throw StateError('Unknown developerId: $developerId');
    }
    _seq++;
    final appId = 'app_${DateTime.now().microsecondsSinceEpoch}_$_seq';
    final submission = MarketplaceAppSubmission(
      appId: appId,
      developerId: dev.developerId,
      name: name.trim(),
      category: category.trim().toUpperCase(),
      version: version.trim(),
      monthlyPriceUsd: monthlyPriceUsd,
      requestedScopes: Set<ApiScope>.from(requestedScopes),
      webhookEvents: Set<String>.from(webhookEvents),
      webhookCallbackUrl: webhookCallbackUrl.trim(),
      evidence: evidence,
      status: AppCertificationStatus.inReview,
      submittedAtUtc: DateTime.now().toUtc(),
    );
    _apps[appId] = submission;
    await AuditLogService.record(
      actorRole: 'PARTNER_DEVELOPER',
      actorName: dev.organizationName,
      businessId: 'ECOSYSTEM_GLOBAL',
      action: 'MARKETPLACE_APP_SUBMITTED',
      details: 'App $appId (${submission.name} v${submission.version}) submitted for certification.',
    );
    return submission;
  }

  /// Enforces Architecture Section 11 P4 readiness evidence before certification/publishing.
  static Future<String?> reviewAndCertifyApp({
    required String appId,
    required bool approveAndPublish,
    required String reviewerName,
    String note = '',
  }) async {
    final app = _apps[appId.trim()];
    if (app == null) return 'Marketplace app submission not found.';
    final dev = _developers[app.developerId];
    if (dev == null || dev.status != DeveloperVerificationStatus.verified) {
      return 'Developer must be verified before app certification.';
    }

    if (!approveAndPublish) {
      app.status = AppCertificationStatus.rejected;
      app.reviewNote = note.trim();
      await AuditLogService.record(
        actorRole: 'PLATFORM_ADMIN',
        actorName: reviewerName,
        businessId: 'ECOSYSTEM_GLOBAL',
        action: 'MARKETPLACE_APP_REJECTED',
        details: 'App ${app.appId} rejected: ${app.reviewNote}',
      );
      return null;
    }
    if (!app.evidence.isComplete) {
      return 'Certification blocked: incomplete E2E integration, security, reconciliation, or operational evidence.';
    }
    app.status = AppCertificationStatus.published;
    app.reviewNote = note.trim();
    app.certifiedAtUtc = DateTime.now().toUtc();
    await AuditLogService.record(
      actorRole: 'PLATFORM_ADMIN',
      actorName: reviewerName,
      businessId: 'ECOSYSTEM_GLOBAL',
      action: 'MARKETPLACE_APP_CERTIFIED_PUBLISHED',
      details: 'App ${app.appId} (${app.name}) certified with evidence ${app.evidence.evidenceReferenceId}.',
    );
    return null;
  }

  /// Installs a certified/published app for a tenant, issuing scoped API credentials,
  /// registering signed webhooks, and recording initial marketplace billing when paid.
  static Future<TenantInstalledApp> installCertifiedApp({
    required String businessId,
    required String appId,
    required String actorRole,
    required String actorName,
    double platformShareRate = 0.15,
  }) async {
    final cleanBiz = businessId.trim();
    final app = _apps[appId.trim()];
    if (app == null || app.status != AppCertificationStatus.published) {
      throw StateError('Only certified and published apps can be installed.');
    }
    _seq++;
    final rawSecret = 'tmg_live${app.appId}$_seq';
    final keyHash = sha256.convert(utf8.encode(rawSecret)).toString();
    final keyId = 'key${DateTime.now().microsecondsSinceEpoch}$_seq';
    final apiKey = EnterpriseApiKey(
      keyId: keyId,
      businessId: cleanBiz,
      label: 'Marketplace: ${app.name}',
      keyPrefix: rawSecret.substring(0, 12),
      keyHash: keyHash,
      scopes: Set<ApiScope>.from(app.requestedScopes),
      createdAtUtc: DateTime.now().toUtc(),
    );
    EnterpriseApiIntegrationHub.registerApiKey(apiKey);
    String? webhookId;
    if (app.webhookCallbackUrl.isNotEmpty && app.webhookEvents.isNotEmpty) {
      webhookId = 'wh_${DateTime.now().microsecondsSinceEpoch}_$_seq';
      final signingSecret = sha256.convert(utf8.encode('whsec$rawSecret')).toString();
      EnterpriseApiIntegrationHub.registerWebhook(
        OutboundWebhookEndpoint(
          webhookId: webhookId,
          businessId: cleanBiz,
          targetName: app.name,
          endpointUrl: app.webhookCallbackUrl,
          signingSecret: signingSecret,
          subscribedEvents: Set<String>.from(app.webhookEvents),
        ),
      );
    }
    final install = TenantInstalledApp(
      installationId: 'inst_${DateTime.now().microsecondsSinceEpoch}_$_seq',
      businessId: cleanBiz,
      appId: app.appId,
      appName: app.name,
      developerId: app.developerId,
      issuedApiKeyId: keyId,
      issuedApiKeyPlaintextPreview: '${rawSecret.substring(0, 12)}...',
      grantedScopes: Set<ApiScope>.from(app.requestedScopes),
      webhookId: webhookId,
      installedAtUtc: DateTime.now().toUtc(),
    );
    _installations.add(install);
    if (app.monthlyPriceUsd > 0) {
      final fee = double.parse((app.monthlyPriceUsd * platformShareRate).toStringAsFixed(2));
      final net = double.parse((app.monthlyPriceUsd - fee).toStringAsFixed(2));
      _billingLedger.add(
        MarketplaceBillingEntry(
          invoiceId: 'mpinv${DateTime.now().microsecondsSinceEpoch}_$_seq',
          businessId: cleanBiz,
          appId: app.appId,
          developerId: app.developerId,
          grossAmountUsd: app.monthlyPriceUsd,
          platformFeeUsd: fee,
          partnerNetPayoutUsd: net,
          billedAtUtc: DateTime.now().toUtc(),
        ),
      );
    }
    await AuditLogService.record(
      actorRole: actorRole,
      actorName: actorName,
      businessId: cleanBiz,
      action: 'MARKETPLACE_APP_INSTALLED',
      details:
          'Installed ${app.name} (${app.appId}) with key $keyId and scopes ${app.requestedScopes.map((s) => s.code).join(",")}.',
    );
    return install;
  }

  static Future<PartnerSupportTicket> openSupportTicket({
    required String developerId,
    required String businessId,
    required String subject,
    String severity = 'P3_NORMAL',
  }) async {
    _seq++;
    final ticket = PartnerSupportTicket(
      ticketId: 'sup${DateTime.now().microsecondsSinceEpoch}_$_seq',
      developerId: developerId.trim(),
      businessId: businessId.trim(),
      subject: subject.trim(),
      severity: severity.trim().toUpperCase(),
      createdAtUtc: DateTime.now().toUtc(),
    );
    _tickets.insert(0, ticket);
    await AuditLogService.record(
      actorRole: 'PARTNER_SUPPORT',
      actorName: developerId,
      businessId: businessId.trim(),
      action: 'PARTNER_SUPPORT_TICKET_OPENED',
      details: 'Ticket ${ticket.ticketId} (${ticket.severity}): ${ticket.subject}',
    );
    return ticket;
  }

  static Future<String?> resolveSupportTicket({
    required String ticketId,
    required String resolverName,
    required String resolutionNote,
  }) async {
    final idx = _tickets.indexWhere((t) => t.ticketId == ticketId.trim());
    if (idx == -1) return 'Support ticket not found.';
    final ticket = _tickets[idx];
    ticket.status = 'RESOLVED';
    ticket.resolutionNote = resolutionNote.trim();
    ticket.resolvedAtUtc = DateTime.now().toUtc();
    await AuditLogService.record(
      actorRole: 'PLATFORM_SUPPORT',
      actorName: resolverName,
      businessId: ticket.businessId,
      action: 'PARTNER_SUPPORT_TICKET_RESOLVED',
      details: 'Ticket ${ticket.ticketId} resolved: ${ticket.resolutionNote}',
    );
    return null;
  }
}
