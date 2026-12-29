// F2 family: docs/families/F2.md
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/country_dial_service.dart';
import '../../services/analytics/scheduled_digest_engine.dart';
import '../../services/offline/tmg_store.dart';

class ScheduledExecutiveDigestsScreen extends StatefulWidget {
  final TmgStore store;

  const ScheduledExecutiveDigestsScreen({super.key, required this.store});

  @override
  State<ScheduledExecutiveDigestsScreen> createState() =>
      _ScheduledExecutiveDigestsScreenState();
}

class _ScheduledExecutiveDigestsScreenState
    extends State<ScheduledExecutiveDigestsScreen> {
  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  String _channel = 'WHATSAPP';
  DigestCadence _cadence = DigestCadence.dailySummary;
  String? _statusBanner;
  String? _nameError;
  String? _contactError;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    super.dispose();
  }

  void _addSubscription() {
    final name = _nameCtrl.text.trim();
    final contact = _contactCtrl.text.trim();
    String? contactError;
    if (contact.isEmpty) {
      contactError = 'WhatsApp Number or Email Address is required.';
    } else if (_channel == 'WHATSAPP') {
      contactError = CountryDialService.validatePhone(
        contact,
        dialCodeHint: widget.store.activeBusiness.dialCode,
      );
    } else if (_channel == 'EMAIL' &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(contact)) {
      contactError = 'Enter a valid email address.';
    }
    setState(() {
      _nameError = name.isEmpty
          ? 'Executive / Board Recipient Name is required.'
          : null;
      _contactError = contactError;
    });
    if (_nameError != null || _contactError != null) return;
    ScheduledDigestEngine.createSubscription(
      store: widget.store,
      recipientName: name,
      recipientContact: contact,
      channel: _channel,
      cadence: _cadence,
    );
    _nameCtrl.clear();
    _contactCtrl.clear();
    setState(() {
      _statusBanner = 'Added ${_cadence.title} subscription via $_channel.';
    });
  }

  Future _runDueNow() async {
    final sent = await ScheduledDigestEngine.runDueDigests(store: widget.store);
    if (!mounted) return;
    setState(() {
      _statusBanner = sent.isNotEmpty
          ? 'Queued ${sent.length} due executive digest(s) locally; no external message was sent.'
          : 'All active subscriptions are already up to date.';
    });
  }

  Future _retryFailed() async {
    final count = await ScheduledDigestEngine.retryFailedDeliveries(
      store: widget.store,
    );
    if (!mounted) return;
    setState(() {
      _statusBanner = count > 0
          ? 'Re-queued $count failed digest(s) locally; external delivery is not connected.'
          : 'No failed queue items to retry.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final bizId = widget.store.activeBusiness.id;
    final subs = ScheduledDigestEngine.subscriptionsForBusiness(bizId);
    final logs = ScheduledDigestEngine.logsForBusiness(bizId);
    final fmt = DateFormat('dd MMM HH:mm');
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Scheduled Executive Digests',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: TmgColors.warningSurface,
            child: const ListTile(
              dense: true,
              leading: Icon(Icons.info_outline, color: TmgColors.warning),
              title: Text(
                'DEMO / NOT CONNECTED TO WHATSAPP OR EMAIL',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Run actions only add records to the local notification outbox. External delivery is not performed or confirmed.',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_statusBanner != null) ...[
            Card(
              color: TmgColors.warningSurface,
              child: ListTile(
                dense: true,
                leading: const Icon(
                  Icons.info_outline,
                  color: TmgColors.warning,
                ),
                title: Text(
                  _statusBanner!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          // Quick Scheduler Controls
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.statusGreen,
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: _runDueNow,
                icon: const Icon(Icons.send, size: 16),
                label: const Text(
                  'Run Due Digests Now',
                  style: TextStyle(fontSize: 11),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _retryFailed,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text(
                  'Retry Failed Queue Items',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Add Executive Subscription Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ADD EXECUTIVE DIGEST SUBSCRIPTION',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameCtrl,
                    onChanged: (_) {
                      if (_nameError != null) setState(() => _nameError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Executive / Board Recipient Name',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ).copyWith(errorText: _nameError),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _contactCtrl,
                    onChanged: (_) {
                      if (_contactError != null) {
                        setState(() => _contactError = null);
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'WhatsApp Number or Email Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ).copyWith(errorText: _contactError),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField(
                          initialValue: _cadence,
                          decoration: const InputDecoration(
                            labelText: 'Schedule Cadence',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: DigestCadence.values
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(
                                    c.title,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _cadence = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField(
                          initialValue: _channel,
                          decoration: const InputDecoration(
                            labelText: 'Requested Channel (not connected)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'WHATSAPP',
                              child: Text(
                                'WhatsApp',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'EMAIL',
                              child: Text(
                                'Email',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'IN_APP',
                              child: Text(
                                'In-App Alert',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _channel = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: TmgColors.onBrand,
                    ),
                    onPressed: _addSubscription,
                    icon: const Icon(Icons.add_alert, size: 16),
                    label: const Text(
                      'Save Digest Schedule',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Active Subscriptions
          Text(
            'ACTIVE EXECUTIVE SUBSCRIPTIONS (${subs.length})',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          if (subs.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'No digest schedules configured yet. Add a Daily or Weekly executive digest above.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            )
          else
            ...subs.map(
              (s) => Card(
                child: ListTile(
                  dense: true,
                  title: Text(
                    '${s.cadence.title} • ${s.recipientName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  subtitle: Text(
                    '${s.channel}: ${s.recipientContact} • ${s.timezoneLabel}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Queue Instant Digest Locally',
                        icon: const Icon(Icons.bolt, size: 20),
                        onPressed: () async {
                          await ScheduledDigestEngine.dispatchSubscription(
                            store: widget.store,
                            sub: s,
                          );
                          if (!mounted) return;
                          setState(() {
                            _statusBanner =
                                'Queued instant ${s.cadence.title} locally for ${s.recipientContact}; not sent externally.';
                          });
                        },
                      ),
                      Switch(
                        value: s.isActive,
                        onChanged: (val) {
                          setState(() {
                            ScheduledDigestEngine.toggleSubscription(s.id, val);
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          // Delivery Audit Logs
          Text(
            'LOCAL QUEUE LOGS (${logs.length}) • EXTERNAL DELIVERY NOT CONFIRMED',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ...logs.map(
            (l) => Card(
              child: ListTile(
                dense: true,
                title: Text(
                  '${l.cadence.title} (${l.channel})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(
                  'To: ${l.recipientContact} • ${fmt.format(l.attemptedAt)} • Retries: ${l.retryCount}',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: Chip(
                  label: Text(
                    l.status == DigestDeliveryStatus.delivered
                        ? 'QUEUED - NOT CONFIRMED'
                        : l.status == DigestDeliveryStatus.failed
                        ? 'SIMULATED FAILURE'
                        : 'QUEUED OFFLINE',
                    style: const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
