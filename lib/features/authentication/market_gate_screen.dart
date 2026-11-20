import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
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

  void _openExternal(String url) {
    final uri = Uri.parse(url);
    launchUrl(
      uri,
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 860;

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
                        child: TmgBrandLogo(variant: TmgBrandVariant.consultingDark, 
                          size: 42,
                          subtitle: 'Strategic Solutions & Growth Advisory',
                          wordmarkFontSize: 15.5,
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white24),
                        ),
                        onPressed: () => _openExternal('https://portal.tmgbusinessconsulting.com/'),
                        icon: const Icon(Icons.public, size: 16, color: Color(0xFFFDBA74)),
                        label: const Text('Consulting & AI Hub', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 36),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF97316).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF97316).withValues(alpha: 0.5)),
                    ),
                    child: const Text(
                      'TMG BUSINESS CONSULTING • UNIFIED GLOBAL PLATFORM',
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
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: isWide ? 42 : 28,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: const Text(
                      'Choose your region below to launch TMG Business Suite with local currency, local payments, offline POS, WhatsApp PDF receipts, and AI business analytics.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 14.5, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _buildMarketCard(MarketConfig.ugandaConfig, isPrimary: true)),
                        const SizedBox(width: 20),
                        Expanded(child: _buildMarketCard(MarketConfig.globalConfig, isPrimary: false)),
                      ],
                    )
                  else
                    Column(
                      children: [
                        _buildMarketCard(MarketConfig.ugandaConfig, isPrimary: true),
                        const SizedBox(height: 16),
                        _buildMarketCard(MarketConfig.globalConfig, isPrimary: false),
                      ],
                    ),
                  const SizedBox(height: 28),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1E36),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        const Text(
                          'TMG Ecosystem & Consulting:',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _ecosystemChip('AI Tools Suite (/tools)', 'https://portal.tmgbusinessconsulting.com/', sectionKey: 'tools'),
                            _ecosystemChip('Website Builder (/website-builder)', 'https://portal.tmgbusinessconsulting.com/', sectionKey: 'website-builder'),
                            _ecosystemChip('Digital Store & Power BI (/shop)', 'https://portal.tmgbusinessconsulting.com/', sectionKey: 'shop'),
                            _ecosystemChip('Company Formation', 'https://portal.tmgbusinessconsulting.com/'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    '© 2026 TMG Business Consulting • Kampala, Uganda & Doha, Qatar',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

    Widget _ecosystemChip(String label, String url, {String? sectionKey}) {
    return ActionChip(
      backgroundColor: const Color(0xFF172A46),
      side: const BorderSide(color: Colors.white24),
      label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11.5)),
      onPressed: () {
        if (sectionKey != null && onOpenEcosystemSection != null) {
          onOpenEcosystemSection!(sectionKey);
        } else {
          _openExternal(url);
        }
      },
    );
  }

  Widget _buildMarketCard(MarketConfig cfg, {required bool isPrimary}) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: isPrimary ? const Color(0xFF10233F) : const Color(0xFF0E1B30),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPrimary ? const Color(0xFFF97316) : Colors.white24,
          width: isPrimary ? 2 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isPrimary
                      ? const Color(0xFFF97316).withValues(alpha: 0.2)
                      : Colors.cyanAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${cfg.regionLabel.toUpperCase()} (${cfg.routePrefix})',
                  style: TextStyle(
                    color: isPrimary ? const Color(0xFFFDBA74) : Colors.cyanAccent,
                    fontWeight: FontWeight.w800,
                    fontSize: 10.5,
                  ),
                ),
              ),
              Text(
                cfg.currencyCode,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            cfg.brandTitle,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 20,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            cfg.heroSubheadline,
            style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 14),
          Text(
'Plans: Free (${cfg.currencyCode == "UGX" ? "0 UGX" : "USD 0"}) • Starter (${cfg.starterPriceLabel}) • Business (${cfg.businessPriceLabel})',
style: const TextStyle(
color: Color(0xFFFDBA74),
fontWeight: FontWeight.bold,
fontSize: 12,
),
),
const SizedBox(height: 4),
Text(
'Payments: ${cfg.paymentMethodsLabel}',
style: const TextStyle(color: Colors.white60, fontSize: 11.5),
),
const SizedBox(height: 14),
Wrap(
spacing: 6,
runSpacing: 6,
children: cfg.trustBadges
.map(
(b) => Container(
padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
decoration: BoxDecoration(
color: Colors.white.withValues(alpha: 0.07),
borderRadius: BorderRadius.circular(6),
),
child: Text('✓ $b', style: const TextStyle(color: Colors.white, fontSize: 11)),
),
)
.toList(),
),
const SizedBox(height: 18),
SizedBox(
width: double.infinity,
child: ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: isPrimary ? const Color(0xFFF97316) : TmgColors.statusGreen,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(vertical: 14),
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
),
onPressed: () => onSelectMarket(cfg.market),
icon: const Icon(Icons.arrow_forward_rounded, size: 19),
label: Text(
isPrimary
? 'Enter TMG Uganda / East Africa (${cfg.routePrefix})'
: 'Enter TMG Global / International (${cfg.routePrefix})',
style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
),
),
),
],
),
);
}
}






