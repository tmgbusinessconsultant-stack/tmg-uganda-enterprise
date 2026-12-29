import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/business_model.dart';
import '../../../services/analytics/executive_360_command_engine.dart';
import '../../../services/platform_core/enterprise_tenant_health_and_routing.dart';

class Executive360CeoDashboardCard extends StatefulWidget {
  final String businessId;
  final String businessName;
  final String currencyCode;
  final List<BranchModel> branches;

  const Executive360CeoDashboardCard({
    super.key,
    required this.businessId,
    required this.businessName,
    required this.currencyCode,
    required this.branches,
  });

  @override
  State<Executive360CeoDashboardCard> createState() =>
      _Executive360CeoDashboardCardState();
}

class _Executive360CeoDashboardCardState
    extends State<Executive360CeoDashboardCard> {
  Executive360Snapshot? _snap;
  String? _copiedBanner;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await Executive360CommandEngine.evaluate(
      businessId: widget.businessId,
      businessName: widget.businessName,
      currencyCode: widget.currencyCode,
      branches: widget.branches,
    );
    if (!mounted) return;
    setState(() => _snap = res);
  }

  @override
  Widget build(BuildContext context) {
    final s = _snap;
    final tenantHealth = EnterpriseTenantHealthEngine.evaluate(
      widget.businessId,
    );
    final marginPositive = (s?.netMarginPercent ?? 0) >= 0;
    final complianceScore = s?.enterpriseComplianceScore ?? 0;
    final complianceColor = complianceScore >= 80
        ? TmgColors.statusGreen
        : complianceScore >= 60
        ? TmgColors.accentGold
        : TmgColors.negative;
    final tenantColor = tenantHealth.overallHealthPercent >= 80
        ? TmgColors.positive
        : tenantHealth.overallHealthPercent >= 60
        ? TmgColors.executiveGold
        : TmgColors.negative;

    return Container(
      key: const Key('executive_360_ceo_dashboard_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A1F3A), Color(0xFF173F73)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: TmgColors.primaryNavy.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: s == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: TmgColors.onBrand,
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.radar_rounded,
                      size: 20,
                      color: TmgColors.executiveGold,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Executive 360\u00B0 CEO Command View',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: TmgColors.onBrand,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: tenantColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: tenantColor),
                      ),
                      child: Text(
                        tenantHealth.healthStatus,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: tenantColor,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('refresh_exec_360_btn'),
                      tooltip: 'Refresh 360\u00B0 KPIs',
                      icon: const Icon(
                        Icons.refresh,
                        size: 16,
                        color: TmgColors.onBrandMuted,
                      ),
                      onPressed: _load,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final heroCards = [
                      _heroMetricCard(
                        label: 'GL Revenue',
                        value:
                            '${s.currencyCode} ${s.recognizedRevenue.toStringAsFixed(0)}',
                        sub: 'Recognized Ledger',
                        accent: TmgColors.executiveGold,
                        icon: Icons.account_balance_outlined,
                      ),
                      _heroMetricCard(
                        label: 'Net Margin',
                        value: '${s.netMarginPercent}%',
                        sub: marginPositive
                            ? 'Positive Margin'
                            : 'Margin Watch',
                        accent: marginPositive
                            ? TmgColors.positive
                            : TmgColors.negative,
                        icon: Icons.trending_up_rounded,
                      ),
                      _heroMetricCard(
                        label: 'Net Cash',
                        value:
                            '${s.currencyCode} ${s.netCashPosition.toStringAsFixed(0)}',
                        sub: 'Treasury Liquidity',
                        accent: Colors.lightBlueAccent,
                        icon: Icons.account_balance_wallet_outlined,
                      ),
                      _heroMetricCard(
                        label: 'Weighted CRM',
                        value:
                            '${s.currencyCode} ${s.weightedForecastValue.toStringAsFixed(0)}',
                        sub: 'Pipeline Forecast',
                        accent: TmgColors.infoSurface,
                        icon: Icons.filter_alt_outlined,
                      ),
                    ];
                    final textScale = MediaQuery.textScalerOf(context)
                        .scale(1.0);
                    final isCompact =
                        constraints.maxWidth < 380 || textScale > 1.25;
                    if (constraints.maxWidth >= 600) {
                      return Row(
                        children: [
                          for (int i = 0; i < heroCards.length; i++) ...[
                            Expanded(child: heroCards[i]),
                            if (i < heroCards.length - 1)
                              const SizedBox(width: 8),
                          ],
                        ],
                      );
                    }
                    if (isCompact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < heroCards.length; i++) ...[
                            if (i > 0) const SizedBox(height: 8),
                            heroCards[i],
                          ],
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: heroCards[0]),
                            const SizedBox(width: 8),
                            Expanded(child: heroCards[1]),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: heroCards[2]),
                            const SizedBox(width: 8),
                            Expanded(child: heroCards[3]),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _gaugeCard(
                        label: 'Compliance',
                        value: '${s.enterpriseComplianceScore}/100',
                        progress: (complianceScore / 100.0).clamp(0.05, 1.0),
                        accent: complianceColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _gaugeCard(
                        label: 'Tenant Health',
                        value:
                            '${tenantHealth.overallHealthPercent}% (${tenantHealth.healthStatus})',
                        progress: (tenantHealth.overallHealthPercent / 100.0)
                            .clamp(0.05, 1.0),
                        accent: tenantColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _metricTile(
                      'Asset NBV',
                      '${s.currencyCode} ${s.totalAssetNetBookValue.toStringAsFixed(0)}',
                    ),
                    _metricTile(
                      'Action Queue',
                      '${s.openApprovalsAndTasks} Open',
                    ),
                    _metricTile(
                      'Unread Alerts',
                      '${s.unreadNotificationsCount} Alerts',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey('copy_ceo_360_briefing_btn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TmgColors.onBrand,
                    side: const BorderSide(color: TmgColors.onBrand54),
                  ),
                  onPressed: () {
                    final text = s.toCeoBriefingText();
                    Clipboard.setData(ClipboardData(text: text));
                    setState(() => _copiedBanner = text);
                  },
                  icon: const Icon(Icons.copy_all_outlined, size: 16),
                  label: const Text(
                    'Copy Executive 360\u00B0 Board Briefing',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                if (_copiedBanner != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: const Key('ceo_360_briefing_preview'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: TmgColors.textPrimary.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _copiedBanner!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: TmgColors.onBrand,
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _heroMetricCard({
    required String label,
    required String value,
    required String sub,
    required Color accent,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TmgColors.onBrand.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.onBrandMuted,
                  ),
                ),
              ),
              Icon(icon, size: 14, color: accent),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: TmgColors.onBrand,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _gaugeCard({
    required String label,
    required String value,
    required double progress,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: TmgColors.onBrand.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: TmgColors.onBrand54),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.onBrandMuted,
                ),
              ),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: TmgColors.onBrand54,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: TmgColors.onBrand.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: TmgColors.onBrand54),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: TmgColors.onBrandMuted),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.onBrand,
            ),
          ),
        ],
      ),
    );
  }
}
