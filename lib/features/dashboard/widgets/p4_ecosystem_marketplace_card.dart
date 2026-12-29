import 'package:flutter/material.dart';

import '../../../services/integrations/enterprise_api_integration_hub.dart';
import '../../../services/platform_core/p4_ecosystem_marketplace_engine.dart';

import '../../../core/theme/app_theme.dart';

class P4EcosystemMarketplaceCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const P4EcosystemMarketplaceCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<P4EcosystemMarketplaceCard> createState() =>
      _P4EcosystemMarketplaceCardState();
}

class _P4EcosystemMarketplaceCardState
    extends State<P4EcosystemMarketplaceCard> {
  String? _statusMessage;
  bool _busy = false;

  Future<void> _certifySampleConnector() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final dev = await P4EcosystemMarketplaceEngine.registerDeveloper(
        organizationName: 'East Africa FinTech Connectors',
        contactEmail: 'partners@eafintech.example',
        websiteUrl: 'https://eafintech.example',
      );
      await P4EcosystemMarketplaceEngine.verifyDeveloper(
        developerId: dev.developerId,
        approved: true,
        reviewerName: widget.bossName,
      );
      final app = await P4EcosystemMarketplaceEngine.submitAppForReview(
        developerId: dev.developerId,
        name: 'Mobile Money & Bank Reconciliation Sync',
        category: 'PAYMENT_CONNECTOR',
        version: '1.0.0',
        monthlyPriceUsd: 15.0,
        requestedScopes: {ApiScope.readPos, ApiScope.readAccounting},
        webhookEvents: {'sale.completed'},
        webhookCallbackUrl: 'https://eafintech.example',
        evidence: const ConnectorReadinessEvidence(
          e2eIntegrationVerified: true,
          securityAuditPassed: true,
          reconciliationVerified: true,
          operationalRunbookVerified: true,
          evidenceReferenceId: 'P4-CERT-2026-01',
        ),
      );
      await P4EcosystemMarketplaceEngine.reviewAndCertifyApp(
        appId: app.appId,
        approveAndPublish: true,
        reviewerName: widget.bossName,
        note: 'Verified E2E integration, security, reconciliation, and operational runbook.',
      );
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Certified & published "${app.name}" after 4-pillar evidence verification.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _installApp(MarketplaceAppSubmission app) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final install = await P4EcosystemMarketplaceEngine.installCertifiedApp(
        businessId: widget.businessId,
        appId: app.appId,
        actorRole: 'BOSS',
        actorName: widget.bossName,
      );
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Installed ${install.appName} (Key: ${install.issuedApiKeyId}, Scopes: ${install.grantedScopes.map((s) => s.code).join(", ")})';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = P4EcosystemMarketplaceEngine.publishedCatalog();
    final installed = P4EcosystemMarketplaceEngine.installationsForBusiness(
      widget.businessId,
    );
    final installedIds = installed.map((i) => i.appId).toSet();
    return Container(
      key: const Key('p4_ecosystem_marketplace_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0F294A).withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.extension_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'P4 Partner Ecosystem Marketplace & Connector Certification',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '${installed.length} Active',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF16A34A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Connectors publish only after E2E integration, security, reconciliation, and operational evidence verification. Installing provisions scoped API keys and signed webhooks.',
            style: TextStyle(fontSize: 12, color: TmgColors.textPrimary),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                key: const Key('p4_certify_connector_btn'),
                onPressed: _busy ? null : _certifySampleConnector,
                icon: const Icon(Icons.verified_outlined, size: 16),
                label: const Text(
                  'Certify & Publish Verified Connector',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (catalog.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final app in catalog)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: TmgColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${app.name} (v${app.version})',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Category: ${app.category} \u2022 \$${app.monthlyPriceUsd.toStringAsFixed(0)}/mo \u2022 Evidence: ${app.evidence.evidenceReferenceId}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: TmgColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (installedIds.contains(app.appId))
                      const Chip(
                        label: Text(
                          'INSTALLED',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else
                      OutlinedButton(
                        key: Key('p4_install${app.appId}'),
                        onPressed: _busy ? null : () => _installApp(app),
                        child: const Text(
                          'Install App',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              _statusMessage!,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF16A34A),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
