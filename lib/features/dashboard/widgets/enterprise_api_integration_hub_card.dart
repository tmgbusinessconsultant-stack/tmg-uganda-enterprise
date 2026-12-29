import 'package:flutter/material.dart';

import '../../../services/integrations/enterprise_api_integration_hub.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseApiIntegrationHubCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const EnterpriseApiIntegrationHubCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<EnterpriseApiIntegrationHubCard> createState() =>
      _EnterpriseApiIntegrationHubCardState();
}

class _EnterpriseApiIntegrationHubCardState
    extends State<EnterpriseApiIntegrationHubCard> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final keys = EnterpriseApiIntegrationHub.keysForBusiness(widget.businessId);
    final webhooks = EnterpriseApiIntegrationHub.webhooksForBusiness(
      widget.businessId,
    );
    final deliveries = EnterpriseApiIntegrationHub.deliveriesForBusiness(
      widget.businessId,
    );
    return Container(
      key: const Key('enterprise_api_integration_hub_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0F294A).withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.hub_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'REST API Gateway, HMAC Webhooks & Object Registry',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '${keys.length} Keys • ${webhooks.length} Webhooks',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: TmgColors.warningSurface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: TmgColors.warning),
            ),
            child: const Text(
              'DEMO / NOT CONNECTED: API keys and webhook events are local records; no external API or endpoint requests are made.',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _chip(
                'API Keys',
                keys.where((k) => !k.revoked).length.toString(),
                const Color(0xFF0F294A),
              ),
              _chip('Webhooks', webhooks.length.toString(), TmgColors.info),
              _chip(
                'Simulated Events',
                deliveries.length.toString(),
                const Color(0xFF16A34A),
              ),
              _chip(
                'Schemas',
                EnterpriseApiIntegrationHub.objectRegistry.length.toString(),
                TmgColors.positive,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('issue_erp_api_key_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () async {
                  final res = await EnterpriseApiIntegrationHub.issueApiKey(
                    businessId: widget.businessId,
                    label: 'External ERP / Bank Connector #${keys.length + 1}',
                    scopes: const {
                      ApiScope.readPos,
                      ApiScope.readAccounting,
                      ApiScope.readInventory,
                    },
                    issuedBy: widget.bossName,
                  );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'Issued API Key ${res.$1.keyId} (${res.$1.keyPrefix}...) • Rate limit 120 req/min.';
                  });
                },
                icon: const Icon(Icons.vpn_key_outlined, size: 16),
                label: const Text(
                  'Issue Scoped API Key',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('register_and_test_webhook_btn'),
                onPressed: () async {
                  final wh = await EnterpriseApiIntegrationHub.registerWebhook(
                    businessId: widget.businessId,
                    targetName: 'SAP / PowerBI Warehouse Hook',
                    endpointUrl: 'example.com',
                    subscribedEvents: const {
                      'gl.journal_posted',
                      'sale.completed',
                    },
                    registeredBy: widget.bossName,
                  );
                  final sent = await EnterpriseApiIntegrationHub.dispatchEvent(
                    businessId: widget.businessId,
                    eventType: 'gl.journal_posted',
                    payload: const {'reference': 'GL-TEST-01', 'amount': 1500},
                  );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'DEMO ONLY: Registered local record ${wh.webhookId}; logged ${sent.length} simulated HMAC-SHA256 event(s). No request was sent.';
                  });
                },
                icon: const Icon(Icons.webhook_outlined, size: 16),
                label: const Text(
                  'Register & Test HMAC Webhook',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('api_integration_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.executiveGold.withValues(alpha: 0.16),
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
