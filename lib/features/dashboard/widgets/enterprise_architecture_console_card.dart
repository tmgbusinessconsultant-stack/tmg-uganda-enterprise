import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../services/platform_core/enterprise_architecture_core.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseArchitectureConsoleCard extends StatefulWidget {
  final String businessId;
  final String businessName;
  final String bossName;
  final String currencyCode;
  final String languageCode;

  const EnterpriseArchitectureConsoleCard({
    super.key,
    required this.businessId,
    required this.businessName,
    required this.bossName,
    this.currencyCode = 'QAR',
    this.languageCode = 'en',
  });

  @override
  State<EnterpriseArchitectureConsoleCard> createState() =>
      _EnterpriseArchitectureConsoleCardState();
}

class _EnterpriseArchitectureConsoleCardState
    extends State<EnterpriseArchitectureConsoleCard> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  List<EnterpriseSearchHit> _hits = const <EnterpriseSearchHit>[];
  String? _statusMsg;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _runSearch(String query) {
    setState(() {
      _hits = EnterpriseGlobalSearchEngine.search(
        businessId: widget.businessId,
        query: query,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = CentralOrganizationSettingsStore.getForBusiness(
      widget.businessId,
      fallbackName: widget.businessName,
      fallbackCurrency: widget.currencyCode,
      fallbackLanguage: widget.languageCode,
    );
    final telemetry = EnterpriseObservabilityEngine.inspect(widget.businessId);
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
          _searchFocus.requestFocus();
        },
      },
      child: Container(
        key: const Key('enterprise_architecture_console_card'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: TmgColors.onBrand,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF0F294A).withValues(alpha: 0.18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.architecture_outlined,
                  size: 20,
                  color: Color(0xFF0F294A),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Enterprise Global Search (Ctrl+K) & Organization Settings',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F294A),
                    ),
                  ),
                ),
                Text(
                  telemetry.overallSystemStatus,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF16A34A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('enterprise_global_search_input'),
              controller: _searchCtrl,
              focusNode: _searchFocus,
              onChanged: _runSearch,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 20),
                hintText: 'Ctrl+K Global Search across Documents, Tasks, CRM, Assets, HR & Portals...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            if (_hits.isNotEmpty) ...[
              const SizedBox(height: 6),
              ..._hits.take(5).map((h) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '• [${h.moduleLabel}] ${h.title} — ${h.subtitle}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F294A),
                    ),
                  ),
                );
              }),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _pill('Org', settings.displayName, const Color(0xFF0F294A)),
                _pill(
                  'Currency/TZ',
                  '${settings.primaryCurrency} • ${settings.timezone}',
                  TmgColors.info,
                ),
                _pill(
                  'Capabilities',
                  '${telemetry.registeredCapabilitiesCount} Domains (1:1 Owner)',
                  TmgColors.positive,
                ),
                _pill(
                  'Event Bus',
                  '${telemetry.eventBusPublishedCount} Events (${telemetry.eventBusErrorCount} Err)',
                  const Color(0xFF16A34A),
                ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('sync_central_org_settings_btn'),
              onPressed: () async {
                final updated = await CentralOrganizationSettingsStore.save(
                  profile: settings.copyWith(
                    timezone: 'Asia/Qatar',
                    enforceExecutiveMfa: true,
                  ),
                  updatedBy: widget.bossName,
                );
                if (!mounted) return;
                setState(() {
                  _statusMsg =
                      'Central Org Settings synced for "${updated.displayName}" (${updated.primaryCurrency} / ${updated.timezone}).';
                });
              },
              icon: const Icon(Icons.tune_outlined, size: 16),
              label: const Text(
                'Sync Central Organization Settings',
                style: TextStyle(fontSize: 12),
              ),
            ),
            if (_statusMsg != null) ...[
              const SizedBox(height: 6),
              Container(
                key: const Key('v4_architecture_status_banner'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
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
      ),
    );
  }

  Widget _pill(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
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
