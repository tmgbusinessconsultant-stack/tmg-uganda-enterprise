// F2 family: docs/families/F2.md
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/integrations/external_api_webhook_engine.dart';
import '../../services/offline/tmg_store.dart';

class ExternalApiWebhooksScreen extends StatefulWidget {
  final TmgStore store;

  const ExternalApiWebhooksScreen({super.key, required this.store});

  @override
  State<ExternalApiWebhooksScreen> createState() =>
      _ExternalApiWebhooksScreenState();
}

class _ExternalApiWebhooksScreenState extends State<ExternalApiWebhooksScreen> {
  final _keyLabelCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  String? _banner;

  @override
  void dispose() {
    _keyLabelCtrl.dispose();
    _targetCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _createKey() async {
    final label = _keyLabelCtrl.text.trim().isEmpty
        ? 'ERP / Accounting Connector'
        : _keyLabelCtrl.text.trim();
    final key = await ExternalApiWebhookEngine.issueApiKey(
      store: widget.store,
      label: label,
    );
    _keyLabelCtrl.clear();
    if (!mounted) return;
    setState(() {
      _banner = 'Issued API Key ${key.maskedKey} (${key.scope}).';
    });
  }

  Future<void> _addWebhook() async {
    final target = _targetCtrl.text.trim().isEmpty
        ? 'QuickBooks / SAP ERP Sink'
        : _targetCtrl.text.trim();
    final url = _urlCtrl.text.trim().isEmpty
        ? 'https://partner.example'
        : _urlCtrl.text.trim();
    final ep = await ExternalApiWebhookEngine.registerWebhook(
      store: widget.store,
      targetName: target,
      endpointUrl: url,
    );
    _targetCtrl.clear();
    _urlCtrl.clear();
    if (!mounted) return;
    setState(() {
      _banner = 'Registered Webhook ${ep.targetName} (${ep.id}).';
    });
  }

  Future<void> _emitTestEvent() async {
    final sent = await ExternalApiWebhookEngine.emitEvent(
      store: widget.store,
      topic: WebhookEventTopic.saleCompleted,
      data: {
        'amount': 1250000,
        'currency': widget.store.activeBusiness.currencyCode,
        'source': 'API_GATEWAY_PROBE',
      },
    );
    if (!mounted) return;
    setState(() {
      _banner = sent.isNotEmpty
          ? 'DEMO ONLY: Generated ${sent.length} local signed sale.completed event record(s); no HTTP request was sent.'
          : 'No local event record created. Register an active webhook entry first.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final bizId = widget.store.activeBusiness.id;
    final keys = ExternalApiWebhookEngine.keysForBusiness(bizId);
    final endpoints = ExternalApiWebhookEngine.endpointsForBusiness(bizId);
    final logs = ExternalApiWebhookEngine.deliveriesForBusiness(bizId);
    final fmt = DateFormat('dd MMM HH:mm:ss');

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'External API & Webhooks',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (_banner != null) ...[
            Card(
              color: TmgColors.warningSurface,
              child: ListTile(
                dense: true,
                leading: const Icon(
                  Icons.info_outline,
                  color: TmgColors.warning,
                ),
                title: Text(
                  _banner!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Card(
            color: TmgColors.warningSurface,
            child: const ListTile(
              dense: true,
              leading: Icon(Icons.info_outline, color: TmgColors.warning),
              title: Text(
                'DEMO / NOT CONNECTED',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'This screen creates local API/webhook records only. Test events are not sent to the configured URL.',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'REST API GATEWAY KEYS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _keyLabelCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Integration Label (e.g. SAP / QuickBooks / Power BI)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: TmgColors.onBrand,
                    ),
                    onPressed: _createKey,
                    icon: const Icon(Icons.vpn_key, size: 16),
                    label: const Text(
                      'Generate Scoped API Key',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  if (keys.isNotEmpty) ...[
                    const Divider(height: 16),
                    ...keys.map(
                      (k) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${k.label} • ${k.maskedKey}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        subtitle: Text(
                          'Scope: ${k.scope}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: k.isActive
                            ? TextButton(
                                onPressed: () => setState(
                                  () => ExternalApiWebhookEngine.revokeApiKey(
                                    k.id,
                                  ),
                                ),
                                child: const Text(
                                  'Revoke',
                                  style: TextStyle(
                                    color: TmgColors.negative,
                                    fontSize: 11,
                                  ),
                                ),
                              )
                            : const Text(
                                'REVOKED',
                                style: TextStyle(
                                  color: TmgColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'OUTBOUND WEBHOOK SUBSCRIPTIONS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _targetCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Destination System Name',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'HTTPS Webhook Callback URL',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.statusGreen,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: _addWebhook,
                        icon: const Icon(Icons.webhook, size: 16),
                        label: const Text(
                          'Register Webhook',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _emitTestEvent,
                        icon: const Icon(Icons.bolt, size: 16),
                        label: const Text(
                          'Simulate Signed Test Event',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'LOCAL ENDPOINT RECORDS (${endpoints.length}) & SIMULATED EVENTS (${logs.length})',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ...endpoints.map(
            (e) => Card(
              child: ListTile(
                dense: true,
                title: Text(
                  e.targetName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(
                  '${e.endpointUrl}\nTopics: ${e.subscribedTopics.length}',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: const Chip(
                  label: Text('HMAC-SHA256', style: TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
          ...logs.map(
            (d) => Card(
              child: ListTile(
                dense: true,
                title: Text(
                  'SIMULATED • ${d.topicKey}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(
                  'Local record ${fmt.format(d.deliveredAt)} • No HTTP request sent • Sig: ${d.signatureHex.substring(0, 14)}...',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
