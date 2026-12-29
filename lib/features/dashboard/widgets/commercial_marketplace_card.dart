import 'package:flutter/material.dart';

import '../../../services/platform_core/commercial_marketplace_engine.dart';
import '../../../services/platform_core/customer_success_adoption_engine.dart';
import '../../../services/platform_core/enterprise_blueprint_and_editions.dart';

import '../../../core/theme/app_theme.dart';

class CommercialMarketplaceCard extends StatefulWidget {
  final String businessId;
  final String businessName;
  final String bossName;

  const CommercialMarketplaceCard({
    super.key,
    required this.businessId,
    required this.businessName,
    required this.bossName,
  });

  @override
  State<CommercialMarketplaceCard> createState() =>
      _CommercialMarketplaceCardState();
}

class _CommercialMarketplaceCardState extends State<CommercialMarketplaceCard> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final activeConnectors =
        CommercialMarketplaceEngine.activeConnectorsForBusiness(
          widget.businessId,
        );
    final activeIds = activeConnectors.map((c) => c.connectorId).toSet();
    final saasRev = CommercialMarketplaceEngine.summarizeSaasRevenue();
    final validation = CustomerSuccessAdoptionEngine.generateValidationReport(
      businessId: widget.businessId,
      businessName: widget.businessName,
      industryCode: 'RETAIL_HYPERMARKET',
    );
    return Container(
      key: const Key('commercial_marketplace_card'),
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
                Icons.storefront_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Payment Gateways, Accounting & WhatsApp Integrations',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                validation.validationBasis.code,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color:
                      validation.validationBasis ==
                          ValidationEvidenceBasis.productionProven
                      ? const Color(0xFF16A34A)
                      : TmgColors.info,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _chip(
                'Active Connectors',
                '${activeConnectors.length}/6',
                const Color(0xFF0F294A),
              ),
              _chip(
                'SaaS MRR',
                '\$${saasRev.mrrUsd.toStringAsFixed(0)}',
                TmgColors.positive,
              ),
              _chip(
                'SaaS ARR',
                '\$${saasRev.arrUsd.toStringAsFixed(0)}',
                const Color(0xFF16A34A),
              ),
              _chip(
                '30D Renewals',
                saasRev.renewalsDueIn30Days.toString(),
                TmgColors.info,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (activeConnectors.length / 6.0).clamp(0.05, 1.0),
              minHeight: 5,
              backgroundColor: TmgColors.border,
              color: const Color(0xFF16A34A),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: CommercialMarketplaceEngine.catalog.map((conn) {
              final connected = activeIds.contains(conn.connectorId);
              return ActionChip(
                key: ValueKey('connector_chip_${conn.connectorId}'),
                avatar: Icon(
                  connected ? Icons.check_circle : Icons.add_link,
                  size: 16,
                  color: connected
                      ? const Color(0xFF16A34A)
                      : const Color(0xFF0F294A),
                ),
                label: Text(
                  connected
                      ? '${conn.name.split(" ").first} (Connected)'
                      : conn.name.split(' ').first,
                  style: const TextStyle(fontSize: 11),
                ),
                onPressed: connected
                    ? null
                    : () async {
                        CommercialMarketplaceEngine.registerTenantSubscription(
                          businessId: widget.businessId,
                          businessName: widget.businessName,
                          edition: EnterpriseEditionCatalog.editionForBusiness(
                            widget.businessId,
                          ),
                        );
                        final inst =
                            await CommercialMarketplaceEngine.activateConnector(
                              businessId: widget.businessId,
                              connectorId: conn.connectorId,
                              activatedBy: widget.bossName,
                            );
                        if (!mounted || inst == null) return;
                        setState(() {
                          _statusMsg =
                              'Activated ${inst.connectorName} (Key ${inst.apiKeyId} • Hook ${inst.webhookId}).';
                        });
                      },
              );
            }).toList(),
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('v5_marketplace_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.positive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusMsg!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F294A),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $val',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
