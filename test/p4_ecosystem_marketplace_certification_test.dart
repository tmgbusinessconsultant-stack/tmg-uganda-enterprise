import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/services/integrations/enterprise_api_integration_hub.dart';
import 'package:tmg_app/services/platform_core/p4_ecosystem_marketplace_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p4_hive_');
    Hive.init(dir.path);
  });
  setUp(() {
    P4EcosystemMarketplaceEngine.clearForTest();
  });
  test('P4: Blocks app certification without verified developer and complete readiness evidence', () async {
    final dev = await P4EcosystemMarketplaceEngine.registerDeveloper(
      organizationName: 'NilePay FinTech Ltd',
      contactEmail: 'dev@nilepay.example',
      websiteUrl: 'https://nilepay.example',
    );
    final submission = await P4EcosystemMarketplaceEngine.submitAppForReview(
      developerId: dev.developerId,
      name: 'NilePay Instant Checkout',
      category: 'PAYMENT_CONNECTOR',
      version: '1.0.0',
      monthlyPriceUsd: 20.0,
      requestedScopes: {ApiScope.readPos, ApiScope.writePos},
      webhookEvents: {'sale.completed'},
      webhookCallbackUrl: 'https://nilepay.example',
      evidence: const ConnectorReadinessEvidence(
        e2eIntegrationVerified: true,
        securityAuditPassed: false,
        reconciliationVerified: true,
        operationalRunbookVerified: true,
        evidenceReferenceId: 'EV-001',
      ),
    );
    // 1. Fails while developer is unverified
    final errUnverified =
        await P4EcosystemMarketplaceEngine.reviewAndCertifyApp(
          appId: submission.appId,
          approveAndPublish: true,
          reviewerName: 'Admin',
        );
    expect(errUnverified, isNotNull);
    // 2. Verify developer, still fails because securityAuditPassed is false
    await P4EcosystemMarketplaceEngine.verifyDeveloper(
      developerId: dev.developerId,
      approved: true,
      reviewerName: 'Admin',
    );
    final errEvidence = await P4EcosystemMarketplaceEngine.reviewAndCertifyApp(
      appId: submission.appId,
      approveAndPublish: true,
      reviewerName: 'Admin',
    );
    expect(errEvidence, contains('incomplete'));
    // 3. Complete readiness evidence -> certifies and publishes
    submission.evidence = const ConnectorReadinessEvidence(
      e2eIntegrationVerified: true,
      securityAuditPassed: true,
      reconciliationVerified: true,
      operationalRunbookVerified: true,
      evidenceReferenceId: 'EV-001-SIGNED',
    );
    final ok = await P4EcosystemMarketplaceEngine.reviewAndCertifyApp(
      appId: submission.appId,
      approveAndPublish: true,
      reviewerName: 'Admin',
      note: 'Passed all P4 security and reconciliation gates.',
    );
    expect(ok, isNull);
    expect(P4EcosystemMarketplaceEngine.publishedCatalog().length, 1);
    // 4. Tenant installs certified app -> scoped API key + signed webhook + billing ledger
    final install = await P4EcosystemMarketplaceEngine.installCertifiedApp(
      businessId: 'biz_p4_tenant',
      appId: submission.appId,
      actorRole: 'BOSS',
      actorName: 'Tenant Owner',
    );
    expect(install.grantedScopes, {ApiScope.readPos, ApiScope.writePos});
    expect(install.webhookId, isNotNull);
    final ledger = P4EcosystemMarketplaceEngine.billingForDeveloper(
      dev.developerId,
    );
    expect(ledger.length, 1);
    expect(ledger.first.grossAmountUsd, 20.0);
    expect(ledger.first.platformFeeUsd, 3.0);
    expect(ledger.first.partnerNetPayoutUsd, 17.0);
    // 5. Partner support SLA ticket lifecycle
    final ticket = await P4EcosystemMarketplaceEngine.openSupportTicket(
      developerId: dev.developerId,
      businessId: 'biz_p4_tenant',
      subject: 'Webhook retry timeout tuning',
      severity: 'P2_HIGH',
    );
    final resErr = await P4EcosystemMarketplaceEngine.resolveSupportTicket(
      ticketId: ticket.ticketId,
      resolverName: 'Partner Eng',
      resolutionNote: 'Adjusted exponential backoff window.',
    );
    expect(resErr, isNull);
    expect(ticket.status, 'RESOLVED');
  });
}
