import 'package:flutter/material.dart';

import '../../../services/analytics/p3_ai_governance_rag_engine.dart';
import '../../../services/offline/tmg_store.dart';

import '../../../core/theme/app_theme.dart';

class P3AiGovernanceCard extends StatefulWidget {
  final TmgStore store;

  const P3AiGovernanceCard({super.key, required this.store});

  @override
  State<P3AiGovernanceCard> createState() => _P3AiGovernanceCardState();
}

class _P3AiGovernanceCardState extends State<P3AiGovernanceCard> {
  late TenantAiGovernancePolicy _policy = TenantAiGovernancePolicy(
    businessId: widget.store.activeBusiness.id,
    updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
  );
  bool _loading = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _loadPolicy();
  }

  Future<void> _loadPolicy() async {
    final p = await AiGovernancePolicyService.getPolicy(
      widget.store.activeBusiness.id,
    );
    if (!mounted) return;
    setState(() {
      _policy = p;
      _loading = false;
    });
  }

  Future<void> _updatePolicy(
    TenantAiGovernancePolicy updated,
    String msg,
  ) async {
    final currentRole = (widget.store.currentUserRole ?? '')
        .trim()
        .toUpperCase();
    if (!const {'ADMIN', 'BOSS', 'OWNER', 'MANAGER'}.contains(currentRole)) {
      if (mounted) {
        setState(
          () => _statusMessage = 'Access denied: Owner or Manager authorization required to update AI policy.',
        );
      }
      return;
    }
    final saved = await AiGovernancePolicyService.savePolicy(
      policy: updated,
      actorRole: currentRole,
      actorName: widget.store.loggedInUserName.isNotEmpty
          ? widget.store.loggedInUserName
          : widget.store.activeBusiness.bossName,
    );
    if (!mounted) return;
    setState(() {
      _policy = saved;
      _statusMessage = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final forecast = AiForecastingAndAutomationEngine.forecastFinancials(
      store: widget.store,
      horizonDays: 30,
    );
    final policy = _policy;

    return Container(
      key: const Key('p3_ai_governance_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0F294A).withValues(alpha: 0.16),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.psychology_alt_outlined,
                  size: 20,
                  color: Color(0xFF0F294A),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'P3 AI Governance, Tenant RAG & Risk Forecasting',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F294A),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: policy.consentGranted
                        ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                        : TmgColors.executiveGold.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    policy.consentGranted
                        ? 'CONSENT ACTIVE'
                        : 'CONSENT REQUIRED',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: policy.consentGranted
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFB45309),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(minHeight: 2),
              )
            else ...[
              SwitchListTile.adaptive(
                key: const Key('p3_ai_consent_switch'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Explicit Tenant AI Processing Consent',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Allowed models: ${policy.allowedModels.join(", ")} ? Retention: ${policy.retentionDays}d',
                  style: const TextStyle(fontSize: 12),
                ),
                value: policy.consentGranted,
                onChanged: (val) => _updatePolicy(
                  policy.copyWith(consentGranted: val),
                  val
                      ? 'Tenant AI consent granted & audited.'
                      : 'Tenant AI consent revoked.',
                ),
              ),
              SwitchListTile.adaptive(
                key: const Key('p3_ai_rag_switch'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Tenant-Scoped RAG Knowledge Retrieval',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Strict businessId isolation with automatic retention expiry',
                  style: TextStyle(fontSize: 12),
                ),
                value: policy.ragEnabled,
                onChanged: (val) => _updatePolicy(
                  policy.copyWith(ragEnabled: val),
                  'Tenant RAG setting updated.',
                ),
              ),
              SwitchListTile.adaptive(
                key: const Key('p3_ai_automation_switch'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Human-in-the-Loop Workflow Staging',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Routes AI replenishment & maintenance proposals to Boss Approvals',
                  style: TextStyle(fontSize: 12),
                ),
                value: policy.workflowAutomationEnabled,
                onChanged: (val) => _updatePolicy(
                  policy.copyWith(workflowAutomationEnabled: val),
                  'Workflow automation policy updated.',
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final days in [7, 30, 90])
                    ChoiceChip(
                      key: Key('p3_retention_${days}d'),
                      label: Text(
                        '${days}d Retention',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: policy.retentionDays == days,
                      onSelected: (_) => _updatePolicy(
                        policy.copyWith(retentionDays: days),
                        'AI retention window set to $days days.',
                      ),
                    ),
                  ChoiceChip(
                    key: const Key('p3_model_pro_toggle'),
                    label: const Text(
                      'Allow gemini-2.5-pro',
                      style: TextStyle(fontSize: 11),
                    ),
                    selected: policy.allowedModels.contains('gemini-2.5-pro'),
                    onSelected: (allow) {
                      final models = List<String>.from(policy.allowedModels);
                      if (allow && !models.contains('gemini-2.5-pro')) {
                        models.add('gemini-2.5-pro');
                      } else if (!allow && models.length > 1) {
                        models.remove('gemini-2.5-pro');
                      }
                      _updatePolicy(
                        policy.copyWith(allowedModels: models),
                        'AI model allowlist updated.',
                      );
                    },
                  ),
                ],
              ),
            ],
            const Divider(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '30d AI Forecast Net Cashflow: ${forecast.projectedNetCashflow.toStringAsFixed(0)} ${widget.store.currencyCode} ? Risk Score: ${forecast.compositeRiskScore.toStringAsFixed(0)}/100',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F294A),
                    ),
                  ),
                ),
              ],
            ),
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
      ),
    );
  }
}
