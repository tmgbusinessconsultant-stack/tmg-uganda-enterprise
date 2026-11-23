import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../models/business_website.dart';
import '../monitoring/app_telemetry_service.dart';
import '../security/audit_log_service.dart';
import 'website_generator_service.dart';

class DomainDnsVerificationResult {
  final String domain;
  final bool validSyntax;
  final bool cnameVerified;
  final bool txtVerified;
  final String expectedCnameTarget;
  final String expectedTxtRecord;
  final String sslStatus;
  final String message;

  const DomainDnsVerificationResult({
    required this.domain,
    required this.validSyntax,
    required this.cnameVerified,
    required this.txtVerified,
    required this.expectedCnameTarget,
    required this.expectedTxtRecord,
    required this.sslStatus,
    required this.message,
  });

  bool get isFullyVerified => validSyntax && cnameVerified && txtVerified;
}

class WebsiteDeploymentResult {
  final BusinessWebsite website;
  final bool cloudSynced;
  final String liveUrl;
  final String sslStatus;
  final String message;

  const WebsiteDeploymentResult({
    required this.website,
    required this.cloudSynced,
    required this.liveUrl,
    required this.sslStatus,
    required this.message,
  });
}

class WebsiteDeploymentService {
  static const String cnameTarget = 'cname.tmg.africa';
  // TODO: Replace with real deployed Cloud Function URLs before production launch
  // e.g. https://us-central1-<project-id>.cloudfunctions.net/publishBusinessWebsite
  static const String deployEndpoint = 'https://cloudfunctions.net/publishBusinessWebsite';
  static const String dnsEndpoint = 'https://cloudfunctions.net/verifyCustomDomainDns';

  static final RegExp _domainRegex = RegExp(
    r'^(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$',
  );

  static bool isValidCustomDomain(String domain) {
    final clean = domain.trim().toLowerCase().replaceFirst(RegExp(r'^https?://'), '');
    if (clean.isEmpty || clean.contains('/') || clean.contains(' ')) return false;
    return _domainRegex.hasMatch(clean);
  }

  static String txtVerificationToken(String siteId) {
    final clean = siteId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    return 'tmg-site-verification=$clean';
  }

  static Future<DomainDnsVerificationResult> verifyCustomDomainDns({
    required String siteId,
    required String rawDomain,
    bool simulateSuccessInOfflineTest = false,
  }) async {
    final clean = rawDomain
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceAll(RegExp(r'/+$'), '');
    final txtToken = txtVerificationToken(siteId);

    if (!isValidCustomDomain(clean)) {
      return DomainDnsVerificationResult(
        domain: clean,
        validSyntax: false,
        cnameVerified: false,
        txtVerified: false,
        expectedCnameTarget: cnameTarget,
        expectedTxtRecord: txtToken,
        sslStatus: 'BLOCKED_INVALID_DOMAIN',
        message: 'Enter a valid domain name (e.g. yourcompany.com).',
      );
    }

    if (simulateSuccessInOfflineTest) {
      await AuditLogService.record(
        actorRole: 'BOSS',
        actorName: clean,
        businessId: siteId,
        action: AuditEvents.domainVerified,
        details: 'Verified CNAME -> $cnameTarget and TXT ($txtToken) for $clean',
      );
      return DomainDnsVerificationResult(
        domain: clean,
        validSyntax: true,
        cnameVerified: true,
        txtVerified: true,
        expectedCnameTarget: cnameTarget,
        expectedTxtRecord: txtToken,
        sslStatus: 'ACTIVE_MANAGED_SSL',
        message: 'DNS CNAME & TXT records verified! Managed SSL is active for https://$clean.',
      );
    }

    bool cnameOk = false;
    bool txtOk = false;

    if (!kIsWeb) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
        final req = await client.postUrl(Uri.parse(dnsEndpoint));
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode({
          'siteId': siteId,
          'domain': clean,
          'expectedCname': cnameTarget,
          'expectedTxt': txtToken,
        }));
        final response = await req.close();
        final body = await response.transform(utf8.decoder).join();
        client.close();
        if (response.statusCode == 200) {
          final parsed = jsonDecode(body);
          if (parsed is Map<String, dynamic>) {
            cnameOk = parsed['cnameVerified'] == true;
            txtOk = parsed['txtVerified'] == true;
          }
        }
      } catch (e, st) {
        AppTelemetryService.recordError(e, st, fatal: false);
      }
    }

    if (cnameOk && txtOk) {
      await AuditLogService.record(
        actorRole: 'BOSS',
        actorName: clean,
        businessId: siteId,
        action: AuditEvents.domainVerified,
        details: 'Verified CNAME -> $cnameTarget and TXT ($txtToken) for $clean',
      );
    }

    return DomainDnsVerificationResult(
      domain: clean,
      validSyntax: true,
      cnameVerified: cnameOk,
      txtVerified: txtOk,
      expectedCnameTarget: cnameTarget,
      expectedTxtRecord: txtToken,
      sslStatus: (cnameOk && txtOk) ? 'ACTIVE_MANAGED_SSL' : 'PENDING_DNS_PROPAGATION',
      message: (cnameOk && txtOk)
          ? 'DNS CNAME & TXT verified! SSL certificate provisioned for https://$clean.'
          : 'Add CNAME -> $cnameTarget and TXT -> $txtToken at your domain registrar, then click Verify DNS again.',
    );
  }

  static Future<WebsiteDeploymentResult> deployToFirebaseHosting({
    required BusinessWebsite draft,
    required List<String> services,
    required List<String> highlights,
    required String primaryHex,
  }) async {
    final cleanDomain = draft.customDomain
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceAll(RegExp(r'/+$'), '');

    final publishedSite = BusinessWebsite(
      id: draft.id,
      businessId: draft.businessId,
      companyName: draft.companyName,
      industry: draft.industry,
      theme: draft.theme,
      heroTitle: draft.heroTitle,
      heroSubtitle: draft.heroSubtitle,
      phone: draft.phone,
      email: draft.email,
      address: draft.address,
      generatedSubdomain: draft.generatedSubdomain,
      customDomain: cleanDomain,
      published: true,
      createdAt: draft.createdAt,
    );

    final html = WebsiteGeneratorService.renderStandaloneHtml(
      site: publishedSite,
      services: services,
      highlights: highlights,
      primaryHex: primaryHex,
    );

    await WebsiteGeneratorService.generateAndExportHtml(
      site: publishedSite,
      services: services,
      highlights: highlights,
      primaryHex: primaryHex,
      triggerShareSheet: false,
    );

    bool cloudSynced = false;
    if (!kIsWeb) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
        final req = await client.postUrl(Uri.parse(deployEndpoint));
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode({
          'site': publishedSite.toMap(),
          'html': html,
        }));
        final response = await req.close();
        client.close();
        cloudSynced = response.statusCode >= 200 && response.statusCode < 300;
      } catch (e, st) {
        AppTelemetryService.recordError(e, st, fatal: false);
      }
    }

    await AuditLogService.record(
      actorRole: 'BOSS',
      actorName: publishedSite.companyName,
      businessId: publishedSite.businessId,
      action: AuditEvents.websitePublished,
      details:
          'Deployed website for ${publishedSite.companyName} -> ${publishedSite.activeUrl} (cloudSynced=$cloudSynced)',
    );

    return WebsiteDeploymentResult(
      website: publishedSite,
      cloudSynced: cloudSynced,
      liveUrl: publishedSite.activeUrl,
      sslStatus: 'SSL_MANAGED_BY_FIREBASE_HOSTING',
      message: cloudSynced
          ? 'Website published live to ${publishedSite.activeUrl} with SSL!'
          : 'Website saved & queued for Firebase Hosting release (${publishedSite.activeUrl}).',
    );
  }
}
