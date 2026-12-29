// F8 family: docs/families/F8.md
import 'package:flutter/material.dart';

import '../../core/config/market_config.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/tmg_brand_logo.dart';

class TmgMarketGateScreen extends StatelessWidget {
  final ValueChanged<TmgMarket> onSelectMarket;
  final ValueChanged<String>? onOpenEcosystemSection;

  const TmgMarketGateScreen({
    super.key,
    required this.onSelectMarket,
    this.onOpenEcosystemSection,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 840;

    return Scaffold(
      backgroundColor: const Color(0xFF071120),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: TmgBrandLogo(
                          variant: TmgBrandVariant.consultingDark,
                          size: 42,
                          subtitle: 'TMG Business Suite',
                          wordmarkFontSize: 15.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF97316).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFF97316).withValues(alpha: 0.5),
                      ),
                    ),
                    child: const Text(
                      'BUILT FOR AFRICA. READY FOR THE WORLD.',
                      style: TextStyle(
                        color: Color(0xFFFDBA74),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'One System. Two Worlds.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: TmgColors.onBrand,
                      fontWeight: FontWeight.w800,
                      fontSize: isWide ? 42 : 28,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: const Text(
                      'Run your entire business from one platform. Sales, inventory, payroll, AI insights, and customer management in one simple system.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: TmgColors.onBrandMuted,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _heroTrustPill(Icons.offline_bolt, 'Works Offline'),
                      _heroTrustPill(Icons.auto_awesome, 'AI Powered'),
                      _heroTrustPill(
                        Icons.payments_outlined,
                        'Mobile Money Ready',
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildMarketCard(
                            MarketConfig.ugandaConfig,
                            isPrimary: true,
                            coreSummary: 'POS + Inventory + Payroll + CRM',
                            operationsSummary:
                                'Works 100% offline. MTN MoMo + Airtel Money.',
                            plansSummary:
                                'Plans: Free (${MarketConfig.ugandaConfig.formatPrice(0)}) \u2022 Starter (${MarketConfig.ugandaConfig.formatPrice(20000)} / month) \u2022 Business (${MarketConfig.ugandaConfig.formatPrice(50000)} / month)',
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _buildMarketCard(
                            MarketConfig.globalConfig,
                            isPrimary: false,
                            coreSummary: 'POS + Inventory + Payroll + CRM',
                            operationsSummary:
                                'Cloud + Offline Sync. PayPal + Card Ready.',
                            plansSummary: 'Plans: Free (USD 0) \u2022 Starter (\$9 / month) \u2022 Business (\$19 / month)',
                          ),
                        ),
                      ],
                    )
                  else
                    Column(
                      children: [
                        _buildMarketCard(
                          MarketConfig.ugandaConfig,
                          isPrimary: true,
                          coreSummary: 'POS + Inventory + Payroll + CRM',
                          operationsSummary:
                              'Works 100% offline. MTN MoMo + Airtel Money.',
                          plansSummary:
                              'Plans: Free (${MarketConfig.ugandaConfig.formatPrice(0)}) \u2022 Starter (${MarketConfig.ugandaConfig.formatPrice(20000)} / month) \u2022 Business (${MarketConfig.ugandaConfig.formatPrice(50000)} / month)',
                        ),
                        const SizedBox(height: 16),
                        _buildMarketCard(
                          MarketConfig.globalConfig,
                          isPrimary: false,
                          coreSummary: 'POS + Inventory + Payroll + CRM',
                          operationsSummary:
                              'Cloud + Offline Sync. PayPal + Card Ready.',
                          plansSummary: 'Plans: Free (USD 0) \u2022 Starter (\$9 / month) \u2022 Business (\$19 / month)',
                        ),
                      ],
                    ),
                  const SizedBox(height: 26),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1E36),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: TmgColors.onBrand54),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TMG PLATFORM',
                          style: TextStyle(
                            color: Color(0xFFFDBA74),
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _platformChip(
                              'TMG Business Suite',
                              'POS \u2022 Inventory \u2022 Payroll \u2022 CRM',
                              () => onSelectMarket(TmgMarket.uganda),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Operating Across Africa & Middle East',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: TmgColors.onBrandMuted,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Kampala, Uganda | Doha, Qatar',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: TmgColors.onBrand54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heroTrustPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: TmgColors.onBrand.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TmgColors.onBrand54),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: const Color(0xFFFDBA74)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: TmgColors.onBrand,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _platformChip(String title, String subtitle, VoidCallback onTap) {
    return ActionChip(
      backgroundColor: const Color(0xFF172A46),
      side: const BorderSide(color: TmgColors.onBrand54),
      label: Text(
        '$title \u2014 $subtitle',
        style: const TextStyle(color: TmgColors.onBrand, fontSize: 12),
      ),
      onPressed: onTap,
    );
  }

  Widget _buildMarketCard(
    MarketConfig cfg, {
    required bool isPrimary,
    required String coreSummary,
    required String operationsSummary,
    required String plansSummary,
  }) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: isPrimary ? const Color(0xFF10233F) : const Color(0xFF0E1B30),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPrimary ? const Color(0xFFF97316) : TmgColors.onBrand54,
          width: isPrimary ? 2 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: TmgColors.textPrimary.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isPrimary
                      ? const Color(0xFFF97316).withValues(alpha: 0.2)
                      : TmgColors.info.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${cfg.regionLabel.toUpperCase()} (${cfg.routePrefix})',
                  style: TextStyle(
                    color: isPrimary ? const Color(0xFFFDBA74) : TmgColors.info,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
              Text(
                cfg.currencyCode,
                style: const TextStyle(
                  color: TmgColors.onBrand,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            cfg.brandTitle,
            style: const TextStyle(
              color: TmgColors.onBrand,
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            coreSummary,
            style: const TextStyle(
              color: TmgColors.onBrand,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            operationsSummary,
            style: const TextStyle(
              color: TmgColors.onBrandMuted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            plansSummary,
            style: const TextStyle(
              color: Color(0xFFFDBA74),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isPrimary
                    ? const Color(0xFFF97316)
                    : TmgColors.statusGreen,
                foregroundColor: TmgColors.onBrand,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => onSelectMarket(cfg.market),
              icon: const Icon(Icons.arrow_forward_rounded, size: 20),
              label: Text(
                isPrimary
                    ? 'Enter TMG Uganda / East Africa (${cfg.routePrefix})'
                    : 'Enter TMG Global / International (${cfg.routePrefix})',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
