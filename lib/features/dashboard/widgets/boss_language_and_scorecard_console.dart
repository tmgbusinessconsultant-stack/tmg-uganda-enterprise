import '../../../services/governance/multi_branch_governance_engine.dart';
import '../../../services/governance/governance_trend_and_health_engine.dart';
import '../../../services/governance/governance_automation_engine.dart';

import 'package:flutter/services.dart';

import '../../../services/governance/executive_governance_export_service.dart';

import 'package:flutter/material.dart';

import '../../../core/localization/language_governance_engine.dart';
import '../../../services/analytics/enterprise_effectiveness_scorecard.dart';
import '../../../services/resilience/self_healing_resilience_engine.dart';
import '../../../services/security/audit_log_service.dart';

import '../../../core/theme/app_theme.dart';

/// Phase 9.3.1 — Phase C: Boss Language Switcher, Regulated Template Preview & Enterprise Scorecard Card
class BossLanguageAndScorecardConsole extends StatefulWidget {
  final String businessId;
  final String bossName;
  final String currencyCode;

  const BossLanguageAndScorecardConsole({
    super.key,
    required this.businessId,
    required this.bossName,
    this.currencyCode = 'UGX',
  });

  @override
  State<BossLanguageAndScorecardConsole> createState() =>
      _BossLanguageAndScorecardConsoleState();
}

class _BossLanguageAndScorecardConsoleState
    extends State<BossLanguageAndScorecardConsole> {
  late SupportedLanguage _selectedLanguage;
  EnterpriseEffectivenessSnapshot? _snapshot;
  GovernanceHealthScore? _healthScore;
  GovernanceTrendWindow _selectedWindow = GovernanceTrendWindow.days7;
  WindowTrendWithDirection? _windowTrendWithDir;
  bool _loading = true;
  String? _lastActionStatus;

  @override
  void initState() {
    super.initState();
    _selectedLanguage =
        LanguageGovernancePolicyStore.defaultLanguageForBusiness(
          widget.businessId,
        );
    _refreshScorecard();
  }

  Future<void> _refreshScorecard() async {
    final snap = await EnterpriseEffectivenessScorecard.evaluate(
      widget.businessId,
    );
    final health = await GovernanceTrendAndHealthEngine.computeHealthScore(
      businessId: widget.businessId,
    );
    final trend = await MultiBranchGovernanceEngine.evaluateWindowWithDirection(
      businessId: widget.businessId,
      window: _selectedWindow,
    );
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      _healthScore = health;
      _windowTrendWithDir = trend;
      _loading = false;
    });
  }

  Future<void> _selectLanguage(SupportedLanguage lang) async {
    LanguageGovernancePolicyStore.setBusinessLanguagePolicy(
      businessId: widget.businessId,
      defaultLanguage: lang,
    );
    AdoptionTelemetryStore.recordLanguageUsage(
      language: lang,
      wasManualOverride: true,
    );
    await AuditLogService.record(
      actorRole: 'BOSS',
      actorName: widget.bossName,
      businessId: widget.businessId,
      action: 'BOSS_LANGUAGE_POLICY_UPDATED',
      details:
          'Updated default governance language to ${lang.code.toUpperCase()} (${lang.nativeLabel})',
    );
    if (!mounted) return;
    setState(() {
      _selectedLanguage = lang;
    });
    await _refreshScorecard();
  }

  @override
  Widget build(BuildContext context) {
    final profile = LanguageLocaleProfile.resolveForCurrency(
      language: _selectedLanguage,
      currencyCode: widget.currencyCode,
    );
    final previewFooter = RegulatedTemplateVault.requireVerified(
      templateKey: 'receipt_legal_footer',
      language: _selectedLanguage,
    ).verifiedBody;
    final snap = _snapshot;
    final selfHealEnabled = SelfHealingResilienceEngine.isSelfHealingEnabled;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: TmgColors.onBrand,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Color(0xFF0F294A).withValues(alpha: 0.14),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.translate_rounded,
                      size: 20,
                      color: Color(0xFF0F294A),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Language Governance & Regulated Templates',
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
                        color: Color(0xFF0F294A).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${profile.localeCode} • ${_selectedLanguage.isRtl ? 'RTL' : 'LTR'}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F294A),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SupportedLanguage.values.map((lang) {
                    final selected = lang == _selectedLanguage;
                    return ChoiceChip(
                      key: Key('boss_lang_chip_${lang.code}'),
                      label: Text(
                        '${lang.code.toUpperCase()} • ${lang.nativeLabel}',
                      ),
                      selected: selected,
                      selectedColor: Color(0xFF0F294A),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected ? TmgColors.onBrand : Color(0xFF0F294A),
                      ),
                      onSelected: (_) => _selectLanguage(lang),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                Directionality(
                  key: const Key('boss_template_preview_dir'),
                  textDirection: _selectedLanguage.isRtl
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.verified_outlined,
                              size: 14,
                              color: TmgColors.positive,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'VERIFIED RECEIPT FOOTER (${_selectedLanguage.code.toUpperCase()})',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: TmgColors.positive,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          previewFooter,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            key: const Key('enterprise_scorecard_card'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: TmgColors.onBrand,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Color(0xFF0F294A).withValues(alpha: 0.14),
              ),
            ),
            child: _loading || snap == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.insights_rounded,
                            size: 20,
                            color: Color(0xFF0F294A),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Enterprise Effectiveness Scorecard',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F294A),
                              ),
                            ),
                          ),
                          Text(
                            'Opens: ${snap.dashboardOpens}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _metricPill(
                            'Layout Accept',
                            '${snap.layoutAcceptancePercent}%',
                          ),
                          _metricPill(
                            'RTL PDF',
                            '${snap.rtlSuccessRatePercent}%',
                          ),
                          _metricPill(
                            'Self-Heal (${snap.selfHealingRecoveryCount})',
                            '${snap.selfHealingSuccessPercent}%',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        snap.totalLanguageSamples == 0
                            ? '4-Language Adoption: No Data (EN / AR / SW / LG)'
                            : '4-Language Adoption (${snap.totalLanguageSamples}): EN ${snap.englishAdoptionPercent}% (${snap.englishSamples}) \u2022 AR ${snap.arabicAdoptionPercent}% (${snap.arabicSamples}) \u2022 SW ${snap.swahiliAdoptionPercent}% (${snap.swahiliSamples}) \u2022 LG ${snap.lugandaAdoptionPercent}% (${snap.lugandaSamples})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                      if (_healthScore != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          key: const Key('governance_health_score_banner'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 16,
                                    color: Color(0xFF0F294A),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Governance Health Score: ${_healthScore!.totalScore}/100 (${_healthScore!.band.label})',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F294A),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'Risks: ${_healthScore!.activeRisks.length}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: _healthScore!.activeRisks.isEmpty
                                          ? TmgColors.positive
                                          : TmgColors.warning,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: GovernanceTrendWindow.values.map((w) {
                                  final selected = w == _selectedWindow;
                                  return ChoiceChip(
                                    key: ValueKey('trend_window_${w.name}'),
                                    label: Text(
                                      w.label,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    selected: selected,
                                    onSelected: (_) {
                                      setState(() => _selectedWindow = w);
                                      _refreshScorecard();
                                    },
                                  );
                                }).toList(),
                              ),
                              if (_windowTrendWithDir != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${_windowTrendWithDir!.current.window.label} Trend (${_windowTrendWithDir!.badgeText}): Opens ${_windowTrendWithDir!.current.dashboardOpens} \u2022 Policy Changes ${_windowTrendWithDir!.current.policyChanges} \u2022 Heal ${_windowTrendWithDir!.current.selfHealingSuccessPercent}%',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const Divider(height: 18),
                      Row(
                        children: [
                          const Icon(
                            Icons.health_and_safety_outlined,
                            size: 16,
                            color: TmgColors.positive,
                          ),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'Autonomous Queue Self-Healing',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            key: const Key('self_healing_kill_switch'),
                            value: selfHealEnabled,
                            onChanged: (val) {
                              SelfHealingResilienceEngine.setKillSwitch(
                                enabled: val,
                                businessId: widget.businessId,
                                actorName: widget.bossName,
                              );
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            key: const ValueKey('export_governance_json_btn'),
                            onPressed: () async {
                              final bundle =
                                  await ExecutiveGovernanceExportService.buildBundle(
                                    businessId: widget.businessId,
                                    bossName: widget.bossName,
                                    currencyCode: widget.currencyCode,
                                  );
                              final jsonStr = bundle.toJsonString();
                              try {
                                await Clipboard.setData(
                                  ClipboardData(text: jsonStr),
                                );
                              } catch (e) {
                                // Ignore incognito clipboard restriction
                              }
                              if (!context.mounted) return;
                              setState(
                                () => _lastActionStatus = 'Governance Scorecard JSON copied to clipboard.',
                              );
                              _showExportPreviewDialog(
                                context,
                                'Governance Scorecard (JSON)',
                                jsonStr,
                              );
                            },
                            icon: const Icon(Icons.data_object, size: 16),
                            label: const Text(
                              'Export JSON',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('export_governance_csv_btn'),
                            onPressed: () async {
                              final bundle =
                                  await ExecutiveGovernanceExportService.buildBundle(
                                    businessId: widget.businessId,
                                    bossName: widget.bossName,
                                    currencyCode: widget.currencyCode,
                                  );
                              final csvStr = bundle.toCsvString();
                              try {
                                await Clipboard.setData(
                                  ClipboardData(text: csvStr),
                                );
                              } catch (e) {
                                // Ignore incognito clipboard restriction
                              }
                              if (!context.mounted) return;
                              setState(
                                () => _lastActionStatus = 'Governance Scorecard CSV copied to clipboard.',
                              );
                              _showExportPreviewDialog(
                                context,
                                'Governance Scorecard (CSV)',
                                csvStr,
                              );
                            },
                            icon: const Icon(Icons.table_chart, size: 16),
                            label: const Text(
                              'Export CSV',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          ElevatedButton.icon(
                            key: const ValueKey('export_governance_pdf_btn'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F294A),
                              foregroundColor: TmgColors.onBrand,
                            ),
                            onPressed: () async {
                              setState(
                                () => _lastActionStatus =
                                    'Preparing Board Governance PDF...',
                              );
                              try {
                                final bundle =
                                    await ExecutiveGovernanceExportService.buildBundle(
                                      businessId: widget.businessId,
                                      bossName: widget.bossName,
                                      currencyCode: widget.currencyCode,
                                    );
                                await ExecutiveGovernanceExportService.exportPdf(
                                  bundle,
                                );
                                if (!mounted) return;
                                setState(
                                  () => _lastActionStatus =
                                      'Board Governance PDF generated & ready.',
                                );
                              } catch (e) {
                                if (!mounted) return;
                                setState(
                                  () => _lastActionStatus =
                                      'Board PDF export triggered ($e).',
                                );
                              }
                            },
                            icon: const Icon(Icons.picture_as_pdf, size: 16),
                            label: const Text(
                              'Board PDF',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('daily_governance_digest_btn'),
                            onPressed: () async {
                              final digest =
                                  await GovernanceAutomationEngine.generateDailyDigest(
                                    businessId: widget.businessId,
                                    bossName: widget.bossName,
                                  );
                              final text = digest.toExecutiveText();
                              try {
                                await Clipboard.setData(
                                  ClipboardData(text: text),
                                );
                              } catch (e) {
                                // Ignore incognito clipboard restriction
                              }
                              if (!context.mounted) return;
                              setState(
                                () => _lastActionStatus =
                                    'Daily Governance Digest copied (${digest.criticalAlertCount} critical alerts).',
                              );
                              _showExportPreviewDialog(
                                context,
                                'Daily Governance Digest',
                                text,
                              );
                            },
                            icon: const Icon(
                              Icons.summarize_outlined,
                              size: 16,
                            ),
                            label: const Text(
                              'Daily Digest',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('sync_language_policy_btn'),
                            onPressed: () async {
                              setState(
                                () => _lastActionStatus =
                                    'Syncing language policy across devices...',
                              );
                              final res =
                                  await ExecutiveGovernanceExportService.syncLanguagePolicyAcrossDevices(
                                    businessId: widget.businessId,
                                    actorName: widget.bossName,
                                  );
                              if (!mounted) return;
                              setState(() => _lastActionStatus = res.message);
                              await _refreshScorecard();
                            },
                            icon: const Icon(Icons.sync, size: 16),
                            label: const Text(
                              'Sync Policy Across Devices',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      if (_lastActionStatus != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          key: const Key('governance_action_status_banner'),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: TmgColors.positive.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: TmgColors.positive.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_outline,
                                size: 16,
                                color: TmgColors.positive,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _lastActionStatus!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0F294A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  void _showExportPreviewDialog(
    BuildContext context,
    String title,
    String content,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: SelectableText(
              content,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _metricPill(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F294A),
            ),
          ),
        ],
      ),
    );
  }
}
