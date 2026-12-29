// F4 family: docs/families/F4.md
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/currency_service.dart';
import '../services/enterprise/enterprise_p2_engine.dart';
import '../services/offline/tmg_store.dart';

import 'tmg_messenger.dart';

class EnterprisePhase6Sheet extends StatefulWidget {
  final TmgStore store;
  final String businessId;
  final String businessName;
  final String reportingCurrency;
  const EnterprisePhase6Sheet({
    super.key,
    required this.store,
    required this.businessId,
    required this.businessName,
    required this.reportingCurrency,
  });
  @override
  State<EnterprisePhase6Sheet> createState() => _EnterprisePhase6SheetState();
}

class _EnterprisePhase6SheetState extends State<EnterprisePhase6Sheet> {
  int _tabIndex = 0;
  final _searchCtrl = TextEditingController();
  final _amountCtrl = TextEditingController(text: '15000');
  String _selectedChannel = 'WhatsApp';
  String _selectedWebhookEvent = 'invoice.created';
  WorkflowRoutingDecision? _lastRouting;
  List<EnterpriseSearchHit> _searchHits = [];
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    setState(() => _searching = true);
    final matching = widget.store.businesses
        .where((b) => b.id == widget.businessId)
        .toList();
    final biz = matching.isNotEmpty
        ? matching.first
        : widget.store.activeBusiness;
    final results = await EnterpriseP2Engine.searchEnterpriseIndex(
      business: biz,
      allRecords: widget.store.allRecords,
      query: query,
    );
    if (!mounted) return;
    setState(() {
      _searchHits = results;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final matching = widget.store.businesses
        .where((b) => b.id == widget.businessId)
        .toList();
    final biz = matching.isNotEmpty
        ? matching.first
        : widget.store.activeBusiness;
    final warehouse = EnterpriseP2Engine.buildMultiYearWarehouse(
      business: biz,
      allRecords: widget.store.allRecords,
      reportingCurrency: widget.reportingCurrency,
    );
    final notifications = EnterpriseP2Engine.notificationsForBusiness(
      widget.businessId,
    );
    final apiKeys = EnterpriseP2Engine.apiKeysForBusiness(widget.businessId);
    final webhooks = EnterpriseP2Engine.webhooksForBusiness(widget.businessId);
    final connectors = EnterpriseP2Engine.connectorsForBusiness(
      widget.businessId,
    );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.hub, color: TmgColors.primaryNavy),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'AUTOMATION, SEARCH, WAREHOUSE & INTEGRATIONS (${widget.businessName})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Global Search'),
                    selected: _tabIndex == 0,
                    onSelected: (_) => setState(() => _tabIndex = 0),
                  ),
                  ChoiceChip(
                    label: const Text('Workflow Rules'),
                    selected: _tabIndex == 1,
                    onSelected: (_) => setState(() => _tabIndex = 1),
                  ),
                  ChoiceChip(
                    label: const Text('Notifications'),
                    selected: _tabIndex == 2,
                    onSelected: (_) => setState(() => _tabIndex = 2),
                  ),
                  ChoiceChip(
                    label: const Text('Data Warehouse'),
                    selected: _tabIndex == 3,
                    onSelected: (_) => setState(() => _tabIndex = 3),
                  ),
                  ChoiceChip(
                    label: const Text('Integrations & API'),
                    selected: _tabIndex == 4,
                    onSelected: (_) => setState(() => _tabIndex = 4),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_tabIndex == 0) ...[
                TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Search documents, approvals, POs, sales, staff & audit logs...',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: _runSearch,
                ),
                const SizedBox(height: 8),
                if (_searching)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else
                  ..._searchHits
                      .take(15)
                      .map(
                        (hit) => Card(
                          child: ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              radius: 14,
                              backgroundColor: TmgColors.primaryNavy,
                              child: Text(
                                hit.type.substring(0, 1),
                                style: const TextStyle(
                                  color: TmgColors.onBrand,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            title: Text(
                              '${hit.type}: ${hit.title}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            subtitle: Text(
                              hit.subtitle,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ),
              ] else if (_tabIndex == 1) ...[
                const Text(
                  'CONDITIONAL APPROVAL ROUTING (Under 1k Auto, 1k-10k Finance, 10k-50k CFO, Over 50k CEO)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText:
                              'Test Amount (${widget.reportingCurrency})',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                      ),
                      onPressed: () {
                        final amt =
                            double.tryParse(_amountCtrl.text.trim()) ?? 0;
                        setState(() {
                          _lastRouting =
                              EnterpriseP2Engine.evaluateApprovalRule(
                                businessId: widget.businessId,
                                amount: amt,
                                currencyCode: widget.reportingCurrency,
                                itemLabel: 'Executive Approval Simulation',
                                actorName: widget.businessName,
                              );
                        });
                      },
                      icon: const Icon(Icons.rule, size: 16),
                      label: const Text('Evaluate Rule'),
                    ),
                  ],
                ),
                if (_lastRouting != null) ...[
                  const SizedBox(height: 10),
                  Card(
                    color: _lastRouting!.autoApproved
                        ? TmgColors.activeSurface
                        : TmgColors.infoSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rule: ${_lastRouting!.ruleName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            'Routed To: ${_lastRouting!.assignedApprover}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            _lastRouting!.rationale,
                            style: const TextStyle(
                              fontSize: 11,
                              color: TmgColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ] else if (_tabIndex == 2) ...[
                const Text(
                  'MULTI-CHANNEL DISPATCH (WHATSAPP, EMAIL, IN-APP & PUSH)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedChannel,
                        decoration: const InputDecoration(
                          labelText: 'Channel',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: EnterpriseP2Engine.notificationChannels
                            .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedChannel = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.statusGreen,
                      ),
                      onPressed: () {
                        setState(() {
                          EnterpriseP2Engine.dispatchNotification(
                            businessId: widget.businessId,
                            channel: _selectedChannel,
                            eventType: 'Approval Escalation Alert',
                            recipient: widget.businessName,
                            message: 'Executive review reminder dispatched for pending documents.',
                          );
                        });
                      },
                      icon: const Icon(Icons.send, size: 16),
                      label: const Text('Dispatch Alert'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...notifications
                    .take(10)
                    .map(
                      (n) => Card(
                        child: ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.notifications_active,
                            color: TmgColors.primaryNavy,
                            size: 20,
                          ),
                          title: Text(
                            '[${n.channel}] ${n.eventType}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          subtitle: Text(
                            n.message,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    ),
              ] else if (_tabIndex == 3) ...[
                Text(
                  'MULTI-YEAR DATA WAREHOUSE (${warehouse.first.year}-${warehouse.last.year} LEDGER & PROJECTION)',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                if (warehouse
                    .where((w) => !w.isProjection)
                    .every((w) => w.revenue == 0))
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'No yearly history yet. Complete POS checkouts to build warehouse.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: TmgColors.textPrimary,
                        ),
                      ),
                    ),
                  )
                else
                  ...warehouse.map((w) {
                    final isEarliest =
                        w.year == warehouse.first.year && !w.isProjection;
                    final yoyLabel = isEarliest
                        ? 'No prior year'
                        : 'YoY ${w.yoyGrowthPercent >= 0 ? "+" : ""}${w.yoyGrowthPercent.toStringAsFixed(1)}%';
                    final benchmarkLabel = w.sectorBenchmarkMarginPercent > 0
                        ? '${w.sectorBenchmarkMarginPercent.toStringAsFixed(1)}%'
                        : 'Not Available';
                    final confidenceLabel = w.forecastAccuracyPercent > 0
                        ? '${w.forecastAccuracyPercent.toStringAsFixed(1)}%'
                        : 'Not Available';
                    return Card(
                      child: ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: w.isProjection
                              ? TmgColors.info
                              : TmgColors.primaryNavy,
                          child: Text(
                            '${w.year}'.substring(2),
                            style: const TextStyle(
                              color: TmgColors.onBrand,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          'FY ${w.year}${w.isProjection ? ' (Projection)' : ''} • $yoyLabel',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        subtitle: Text(
                          'Rev: ${CurrencyService.format(w.revenue, widget.reportingCurrency)} | Profit: ${CurrencyService.format(w.profit, widget.reportingCurrency)}\nSector Benchmark: $benchmarkLabel • Data Confidence: $confidenceLabel',
                          style: const TextStyle(fontSize: 11),
                        ),
                        isThreeLine: true,
                      ),
                    );
                  }),
              ] else ...[
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'SCOPED API KEYS & SIGNED WEBHOOKS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 30),
                      ),
                      onPressed: () {
                        setState(() {
                          EnterpriseP2Engine.issueApiKey(
                            businessId: widget.businessId,
                            label:
                                'Automated ERP Sync Key #${apiKeys.length + 1}',
                            actorName: widget.businessName,
                          );
                        });
                      },
                      icon: const Icon(Icons.vpn_key, size: 14),
                      label: const Text(
                        'Generate API Key',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ...apiKeys
                    .take(3)
                    .map(
                      (k) => Card(
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.key,
                            color: k.active
                                ? TmgColors.statusGreen
                                : TmgColors.textMuted,
                            size: 20,
                          ),
                          title: Text(
                            k.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          subtitle: Text(
                            '${k.maskedKey} • Scopes: ${k.scopes.join(', ')}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: k.active
                              ? IconButton(
                                  icon: const Icon(Icons.copy, size: 16),
                                  tooltip: 'Copy Key Reference',
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: k.maskedKey),
                                    );
                                    TmgMessenger.info(
                                      context,
                                      'API key reference copied!',
                                    );
                                  },
                                )
                              : const Text(
                                  'Revoked',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: TmgColors.statusRed,
                                  ),
                                ),
                        ),
                      ),
                    ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedWebhookEvent,
                        decoration: const InputDecoration(
                          labelText: 'Webhook Event',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: EnterpriseP2Engine.webhookEventCatalog
                            .map(
                              (e) => DropdownMenuItem(
                                value: e,
                                child: Text(
                                  e,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _selectedWebhookEvent = v);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          EnterpriseP2Engine.dispatchWebhookEvent(
                            businessId: widget.businessId,
                            eventName: _selectedWebhookEvent,
                            payloadSummary:
                                'Triggered from Executive Integration Console',
                          );
                        });
                      },
                      icon: const Icon(Icons.bolt, size: 16),
                      label: const Text('Test Webhook'),
                    ),
                  ],
                ),
                if (webhooks.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: Text(
                      'Active Endpoint: ${webhooks.first.targetUrl} (${webhooks.first.deliveriesCount} events delivered)',
                      style: const TextStyle(
                        fontSize: 11,
                        color: TmgColors.textSecondary,
                      ),
                    ),
                  ),
                const Text(
                  'ERP, ACCOUNTING & CRM CONNECTORS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                ...connectors.map(
                  (c) => Card(
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        c.connected ? Icons.cloud_done : Icons.cloud_off,
                        color: c.connected
                            ? TmgColors.statusGreen
                            : TmgColors.textMuted,
                        size: 20,
                      ),
                      title: Text(
                        '${c.providerName} (${c.category})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        c.connected
                            ? 'Connected • ${c.syncedRecordsCount} records synced'
                            : 'Disconnected • Ready for OAuth / API key link',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: TextButton(
                        onPressed: () {
                          setState(() {
                            EnterpriseP2Engine.toggleAndSyncConnector(
                              connectorId: c.connectorId,
                              actorName: widget.businessName,
                            );
                          });
                        },
                        child: Text(
                          c.connected ? 'Disconnect' : 'Connect & Sync',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
