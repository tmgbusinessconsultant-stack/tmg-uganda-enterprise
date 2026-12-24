import '../../../config/app_release_config.dart';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../../platform_v2/domain/platform_v2_models.dart';
import '../../platform_v2/services/tmg_platform_v2_service.dart';

import 'package:flutter/material.dart';

import '../../../core/constants/business_types.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_service.dart';
import '../../../widgets/tmg_brand_logo.dart';

class UnifiedTopNavBar extends StatelessWidget {
  final String displayCurrency;
  final ValueChanged<String> onCurrencyChanged;
  final VoidCallback onLogoTap;
  final VoidCallback onTapPlatform;
  final VoidCallback onTapIndustries;
  final VoidCallback onTapAiTools;
  final VoidCallback onTapPricing;
  final VoidCallback onTapPartners;
  final VoidCallback? onTapMarketplace;
  final VoidCallback? onTapDevelopers;
  final VoidCallback onTapContact;
  final VoidCallback onTapSignIn;
  final VoidCallback onTapStartFree;

  const UnifiedTopNavBar({
    super.key,
    required this.displayCurrency,
    required this.onCurrencyChanged,
    required this.onLogoTap,
    required this.onTapPlatform,
    required this.onTapIndustries,
    required this.onTapAiTools,
    required this.onTapPricing,
    required this.onTapPartners,
    this.onTapMarketplace,
    this.onTapDevelopers,
    required this.onTapContact,
    required this.onTapSignIn,
    required this.onTapStartFree,
  });

  static const List<String> quickCurrencies = [
    'USD',
    'QAR',
    'UGX',
    'KES',
    'AED',
    'SAR',
    'GBP',
    'EUR',
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final isWide = maxW >= 1460;
        final isCompact = maxW < 720;

        final currencyPill = Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: TmgColors.executiveGold.withValues(alpha: 0.5),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isDense: true,
              value: quickCurrencies.contains(displayCurrency)
                  ? displayCurrency
                  : 'USD',
              dropdownColor: const Color(0xFF0F1E36),
              icon: const Icon(
                Icons.expand_more,
                color: Colors.amberAccent,
                size: 15,
              ),
              style: const TextStyle(
                color: Colors.amberAccent,
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
              ),
              items: quickCurrencies
                  .map(
                    (code) => DropdownMenuItem(
                      value: code,
                      child: Text(CurrencyService.byCode(code).code),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) onCurrencyChanged(val);
              },
            ),
          ),
        );

        final signInBtn = OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white38),
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 10 : 14,
              vertical: 9,
            ),
          ),
          onPressed: onTapSignIn,
          child: const Text(
            'Sign In',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
        );

        final startFreeBtn = ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: TmgColors.executiveGold,
            foregroundColor: Colors.black,
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 12 : 16,
              vertical: 9,
            ),
          ),
          onPressed: onTapStartFree,
          child: const Text(
            'Start Free',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
          ),
        );

        return Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 12 : 16,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF071120),
            border: Border(
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: isCompact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: onLogoTap,
                                child: const TmgBrandLogo(
                                  variant: TmgBrandVariant.consultingDark,
                                  size: 28,
                                  subtitle: null,
                                  wordmarkFontSize: 12.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            currencyPill,
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            signInBtn,
                            startFreeBtn,
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.amberAccent,
                                side: BorderSide(
                                  color: TmgColors.executiveGold.withValues(
                                    alpha: 0.55,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: () => _openMobileNavSheet(context),
                              icon: const Icon(Icons.menu_rounded, size: 16),
                              label: const Text(
                                'Menu',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: onLogoTap,
                                child: const TmgBrandLogo(
                                  variant: TmgBrandVariant.consultingDark,
                                  size: 34,
                                  subtitle: 'Global Business OS',
                                  wordmarkFontSize: 14,
                                ),
                              ),
                            ),
                            if (isWide) ...[
                              _navLink('Platform', onTapPlatform),
                              _navLink('Industries', onTapIndustries),
                              if (onTapMarketplace != null)
                                _navLink('Marketplace', onTapMarketplace!),
                              _navLink('Pricing', onTapPricing),
                              _navLink('Partners', onTapPartners),
                              if (onTapDevelopers != null)
                                _navLink('Developers', onTapDevelopers!),
                              _navLink('Contact', onTapContact),
                              const SizedBox(width: 8),
                            ],
                            currencyPill,
                            const SizedBox(width: 8),
                            signInBtn,
                            const SizedBox(width: 8),
                            startFreeBtn,
                            if (!isWide) ...[
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: 'Navigation Menu',
                                icon: const Icon(
                                  Icons.menu_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                                onPressed: () => _openMobileNavSheet(context),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _navLink(String label, VoidCallback onTap) {
    return TextButton(
      onPressed: onTap,
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  void _openMobileNavSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1628),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'TMG ENTERPRISE NAVIGATION',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white70,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(color: Colors.white12),
              if (onTapMarketplace != null)
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.storefront_rounded,
                    color: Colors.amberAccent,
                  ),
                  title: const Text(
                    'Browse Live Marketplace',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    onTapMarketplace!();
                  },
                ),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.dashboard_customize_outlined,
                  color: Colors.amberAccent,
                ),
                title: const Text(
                  'Platform & Departments',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  onTapPlatform();
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.category_outlined,
                  color: Colors.amberAccent,
                ),
                title: const Text(
                  '12 Built-In Industries',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  onTapIndustries();
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.payments_outlined,
                  color: Colors.amberAccent,
                ),
                title: const Text(
                  'Global Plans & Pricing',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  onTapPricing();
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.handshake_outlined,
                  color: Colors.amberAccent,
                ),
                title: const Text(
                  'Partner Economy',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  onTapPartners();
                },
              ),
              if (onTapDevelopers != null)
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.code_rounded,
                    color: Colors.amberAccent,
                  ),
                  title: const Text(
                    'Developers & API Portal',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    onTapDevelopers!();
                  },
                ),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.support_agent_outlined,
                  color: Colors.amberAccent,
                ),
                title: const Text(
                  'Contact & Enterprise Sales',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  onTapContact();
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white38),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        onTapSignIn();
                      },
                      child: const Text('Sign In'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.executiveGold,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        onTapStartFree();
                      },
                      child: const Text(
                        'Start Free',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UnifiedHeroSection extends StatelessWidget {
  final String displayCurrency;
  final VoidCallback onStartFreeToday;
  final VoidCallback onTryLiveDemo;
  final VoidCallback onWatchDemo;
  final VoidCallback? onDownloadAndroid;
  final VoidCallback? onDownloadWindows;
  final Widget previewCard;

  const UnifiedHeroSection({
    super.key,
    required this.displayCurrency,
    required this.onStartFreeToday,
    required this.onTryLiveDemo,
    required this.onWatchDemo,
    this.onDownloadAndroid,
    this.onDownloadWindows,
    required this.previewCard,
  });

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 920;
    const badges = [
      'Offline & Online',
      'Multi-Currency',
      'AI Powered',
      'Multi-Branch',
      'Secure Cloud Sync',
    ];

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: TmgColors.executiveGold.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: TmgColors.executiveGold.withValues(alpha: 0.5),
            ),
          ),
          child: const Text(
            'GLOBAL SME OPERATING SYSTEM \u2022 190+ CURRENCIES',
            style: TextStyle(
              color: Colors.amberAccent,
              fontWeight: FontWeight.w800,
              fontSize: 11,
              letterSpacing: 0.6,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'RUN YOUR ENTIRE BUSINESS. ANYWHERE.',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: isWide ? 42 : 28,
            height: 1.12,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'The AI-Powered Business Operating System for Modern Businesses. Manage sales, inventory, payroll, finance, employees, customers, public marketplace listings, documents, and AI-powered insights from a single platform. Works for retail, pharmacies, restaurants, schools, wholesalers, SACCOs, service businesses, and growing enterprises worldwide.',
          style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: badges
              .map(
                (b) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Text(
                    '\u2713 $b',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.executiveGold,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
              ),
              onPressed: onStartFreeToday,
              icon: const Icon(Icons.rocket_launch, size: 18),
              label: const Text(
                'Start Free Today',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
              ),
              onPressed: onTryLiveDemo,
              icon: const Icon(Icons.play_circle_filled, size: 18),
              label: const Text(
                'Try Live Demo',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white38),
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 18 : 11,
                  vertical: 13,
                ),
              ),
              onPressed: onWatchDemo,
              icon: const Icon(Icons.ondemand_video, size: 18),
              label: Text(
                'Watch 2-Minute Demo',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: isWide ? 13 : 11.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'No credit card required. Setup in minutes.',
          style: TextStyle(
            color: Colors.white54,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (kIsWeb &&
            (onDownloadAndroid != null || onDownloadWindows != null)) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FutureBuilder<String>(
                  future: AppReleaseConfig.resolveLatestReleaseVersion(),
                  initialData: AppReleaseConfig.installedVersion,
                  builder: (context, snap) {
                    final ver = (snap.data ?? AppReleaseConfig.installedVersion)
                        .trim();
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: Colors.greenAccent,
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'OFFICIAL NATIVE INSTALLERS \u2022 LATEST RELEASE v$ver',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    if (onDownloadAndroid != null)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.greenAccent,
                          side: BorderSide(
                            color: Colors.greenAccent.withValues(alpha: 0.6),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        onPressed: onDownloadAndroid,
                        icon: const Icon(Icons.android, size: 17),
                        label: const Text(
                          'Download Android (.apk)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    if (onDownloadWindows != null)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.lightBlueAccent,
                          side: BorderSide(
                            color: Colors.lightBlueAccent.withValues(
                              alpha: 0.6,
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        onPressed: onDownloadWindows,
                        icon: const Icon(Icons.desktop_windows, size: 17),
                        label: const Text(
                          'Download Windows (.exe)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
    const impactStats = [
      ('190+', 'Global Currencies', Colors.amberAccent),
      ('14+', 'Industry Verticals', Colors.lightBlueAccent),
      ('100%', 'Offline-First POS & Sync', Colors.greenAccent),
      ('AES-256', 'Encrypted & Audit-Ready', Color(0xFFC4B5FD)),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 34, 20, 30),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF050C18), Color(0xFF0B1E38), Color(0xFF102B4E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            children: [
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 6, child: leftColumn),
                    const SizedBox(width: 28),
                    Expanded(flex: 5, child: previewCard),
                  ],
                )
              else ...[
                leftColumn,
                const SizedBox(height: 22),
                previewCard,
              ],
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, c) {
                  final cols = c.maxWidth >= 760 ? 4 : 2;
                  const gap = 10.0;
                  final tileW = (c.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: impactStats
                        .map(
                          (st) => Container(
                            width: tileW,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: st.$3.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  st.$1,
                                  style: TextStyle(
                                    color: st.$3,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 20,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  st.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: const Text(
                  'Trusted by businesses across Africa, the Middle East, and beyond.  \u2022  Retail  \u2022  Restaurants  \u2022  Pharmacies  \u2022  Schools  \u2022  SACCOs  \u2022  Service Companies',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UnifiedPricingSection extends StatelessWidget {
  final String displayCurrency;
  final ValueChanged onSelectPlanKey;
  final VoidCallback onContactSales;
  const UnifiedPricingSection({
    super.key,
    required this.displayCurrency,
    required this.onSelectPlanKey,
    required this.onContactSales,
  });
  String _formatPlanPrice(String planKey) {
    final fee = CurrencyService.planFeeForCurrency(planKey, displayCurrency);
    return CurrencyService.format(fee, displayCurrency);
  }

  List<
    ({
      String key,
      String title,
      String price,
      String subtitle,
      List<String> features,
      String cta,
      bool highlight,
    })
  >
  _buildDynamicPlans() {
    final v2 = TmgPlatformV2Service.instance;
    const orderedKeys = [
      'personal_free',
      'personal_premium',
      'free',
      'starter',
      'business',
      'enterprise',
    ];
    return orderedKeys
        .map((id) => v2.planById(id))
        .where((p) => p.isEnabled && !p.isArchived)
        .map((plan) {
          final isFreeBiz = plan.planId == 'free';
          final displayTitle = isFreeBiz
              ? 'BUSINESS FREE'
              : plan.name.toUpperCase();
          return (
            key: plan.planId,
            title: displayTitle,
            price: '${_formatPlanPrice(plan.planId)}/month',
            subtitle: plan.dynamicSubtitle(displayCurrency),
            features: plan.dynamicFeatureBullets,
            cta: 'START $displayTitle',
            highlight: plan.planId == 'business',
          );
        })
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final plans = _buildDynamicPlans();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      color: Colors.white,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            children: [
              const Text(
                'SIMPLE, TRANSPARENT GLOBAL PRICING',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 24,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Canonical USD pricing with instant local currency conversion ($displayCurrency). Upgrade or cancel anytime.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54, fontSize: 13.5),
              ),
              const SizedBox(height: 22),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 1020
                      ? 3
                      : (constraints.maxWidth >= 620 ? 2 : 1);
                  final cardWidth =
                      (constraints.maxWidth - ((cols - 1) * 14)) / cols;
                  return Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: plans.map((p) {
                      return _HoverActiveCard(
                        width: cardWidth,
                        padding: const EdgeInsets.all(20),
                        borderRadius: 16,
                        baseColor: p.highlight
                            ? const Color(0xFF0B1C32)
                            : Colors.grey.shade50,
                        hoverColor: p.highlight
                            ? const Color(0xFF0F2644)
                            : Colors.white,
                        baseBorderColor: p.highlight
                            ? TmgColors.executiveGold
                            : Colors.black12,
                        hoverBorderColor: TmgColors.executiveGold,
                        baseBorderWidth: p.highlight ? 2.0 : 1.0,
                        hoverBorderWidth: 2.2,
                        isFeatured: p.highlight,
                        onTap: () {
                          if (p.key == 'ENTERPRISE') {
                            onContactSales();
                          } else {
                            onSelectPlanKey(p.key);
                          }
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    p.title,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                      color: p.highlight
                                          ? Colors.amberAccent
                                          : TmgColors.primaryNavy,
                                    ),
                                  ),
                                ),
                                if (p.highlight)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: TmgColors.executiveGold,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      'MOST POPULAR',
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 9.5,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              p.price,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 22,
                                color: p.highlight
                                    ? Colors.white
                                    : Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              p.subtitle,
                              style: TextStyle(
                                fontSize: 11,
                                color: p.highlight
                                    ? Colors.white60
                                    : Colors.black54,
                              ),
                            ),
                            const Divider(height: 22),
                            ...p.features.map(
                              (f) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.check_circle,
                                      size: 15,
                                      color: p.highlight
                                          ? Colors.lightGreenAccent
                                          : TmgColors.statusGreen,
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        f,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: p.highlight
                                              ? Colors.white
                                              : Colors.black87,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: p.highlight
                                      ? TmgColors.executiveGold
                                      : TmgColors.primaryNavy,
                                  foregroundColor: p.highlight
                                      ? Colors.black
                                      : Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: () {
                                  if (p.key == 'ENTERPRISE') {
                                    onContactSales();
                                  } else {
                                    onSelectPlanKey(p.key);
                                  }
                                },
                                child: Text(
                                  p.cta,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UnifiedOverviewModulesSection extends StatelessWidget {
  final Key? industriesKey;
  final VoidCallback onTryLiveDemo;
  final VoidCallback onOpenAiTools;
  final VoidCallback onBecomePartner;
  final VoidCallback onStartFree;
  final VoidCallback onBookDemo;
  final ValueChanged onOpenPolicy;
  const UnifiedOverviewModulesSection({
    super.key,
    this.industriesKey,
    required this.onTryLiveDemo,
    required this.onOpenAiTools,
    required this.onBecomePartner,
    required this.onStartFree,
    required this.onBookDemo,
    required this.onOpenPolicy,
  });
  @override
  Widget build(BuildContext context) {
    final departments = [
      (
        'SALES & POS',
        'Fast checkout, Receipts, Discounts, Returns, Mobile & Card payments',
        Icons.point_of_sale,
        TmgColors.statusGreen,
      ),
      (
        'INVENTORY',
        'Stock tracking, Purchase orders, Supplier management, Low-stock alerts',
        Icons.inventory_2,
        Colors.orange.shade800,
      ),
      (
        'PAYROLL & HR',
        'Employee management, Attendance, Payroll processing, Salary reports',
        Icons.badge,
        Colors.indigo,
      ),
      (
        'CRM',
        'Customer profiles, Loyalty tracking, Sales history, Follow-ups',
        Icons.groups,
        Colors.teal.shade700,
      ),
      (
        'ACCOUNTING',
        'Double-entry ledger, Expenses, Profit reports, Audit-ready records',
        Icons.account_balance_wallet,
        TmgColors.primaryNavy,
      ),
      (
        'AI ASSISTANT',
        'Business insights, Forecasting, Document generation, Marketplace discovery',
        Icons.auto_awesome,
        Colors.deepPurple,
      ),
    ];
    final whyTmg = [
      (
        'Offline-First POS & Sync',
        'Sell without internet on dedicated counter devices and auto-sync when reconnected.',
        Icons.wifi_off,
      ),
      (
        '13 Industry Engines',
        'Pre-built workflows for Retail, Pharmacy, Restaurant, Hardware, Fuel, Water, School, SACCO, Rentals & Fleet.',
        Icons.category_rounded,
      ),
      (
        'Staff PIN & Anti-Shrinkage',
        'Branch-locked worker PINs, shift cash checks, audit trails & AI anomaly alerts.',
        Icons.verified_user,
      ),
      (
        'Device & Hardware Ready',
        'Works with TMG POS terminals, barcode scanners, thermal receipt printers & desktop stations.',
        Icons.point_of_sale_rounded,
      ),
      (
        'Global Multi-Currency',
        'Canonical USD analytics with automatic local display conversion across global branches.',
        Icons.currency_exchange,
      ),
      (
        'All-Platform Access',
        'Runs natively across Android POS, iPhone, Tablet, Windows Desktop & Web.',
        Icons.devices,
      ),
    ];
    final aiCapabilities = [
      'AI Business Advisor',
      'AI Marketing Studio & Campaigns',
      'Global & Nearby Marketplace',
      'AI Document Generator (PDF/DOCX)',
      'AI Analytics & Anomaly Auditor',
      'Omnichannel Team & Client Desk',
    ];
    final faqs = [
      (
        'Can TMG work without internet?',
        'Yes. TMG is built offline-first with local Hive storage and an idempotent sync outbox that automatically reconciles when you reconnect.',
      ),
      (
        'Does TMG support my currency?',
        'Yes. TMG supports 18+ global & regional currencies (USD, QAR, UGX, KES, AED, SAR, GBP, EUR, and more) with automatic conversion.',
      ),
      (
        'Can I manage multiple branches?',
        'Yes. Business and Enterprise plans support multi-branch operations with separate staff PINs, stock transfers, and consolidated reports.',
      ),
      (
        'Is there a free plan?',
        'Yes. Start immediately on the Free Plan (USD 0/month) or launch an instant 24-hour Live Demo Workspace with zero registration.',
      ),
      (
        'How long does setup take?',
        'Minutes. Choose your industry, enter your business details, and start selling or generating documents right away.',
      ),
    ];
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
          color: const Color(0xFFF8FAFC),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                children: [
                  const Text(
                    'ONE PLATFORM. EVERY DEPARTMENT.',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 23,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Replace disconnected spreadsheets, cashbooks, and point tools with one unified Business Operating System.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13.5),
                  ),
                  const SizedBox(height: 22),
                  LayoutBuilder(
                    builder: (context, c) {
                      final cols = c.maxWidth >= 920
                          ? 3
                          : (c.maxWidth >= 600 ? 2 : 1);
                      final w = (c.maxWidth - ((cols - 1) * 14)) / cols;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: departments
                            .map(
                              (d) => _HoverActiveCard(
                                width: w,
                                padding: const EdgeInsets.all(18),
                                borderRadius: 14,
                                baseColor: Colors.white,
                                hoverColor: d.$4.withValues(alpha: 0.04),
                                baseBorderColor: d.$4.withValues(alpha: 0.24),
                                hoverBorderColor: d.$4,
                                baseBorderWidth: 1.0,
                                hoverBorderWidth: 1.8,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: d.$4.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Icon(d.$3, color: d.$4, size: 20),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            d.$1,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 13,
                                              color: d.$4,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            d.$2,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.black87,
                                              height: 1.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          key: industriesKey,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
          color: Colors.white,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                children: [
                  const Text(
                    'BUILT FOR YOUR INDUSTRY',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 23,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Choose your business type and start immediately\u2014zero custom development required.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13.5),
                  ),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final cols = w >= 920 ? 4 : (w >= 620 ? 3 : 2);
                      const gap = 10.0;
                      final cardWidth = ((w - gap * (cols - 1)) / cols).clamp(
                        130.0,
                        360.0,
                      );
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        alignment: WrapAlignment.start,
                        children: BusinessType.values.map((t) {
                          final cfg = BusinessTypeConfig.configs[t]!;
                          return SizedBox(
                            width: cardWidth,
                            child: _HoverActiveCard(
                              constraints: const BoxConstraints(minHeight: 58),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 10,
                              ),
                              borderRadius: 12,
                              baseColor: const Color(0xFFF8FAFC),
                              hoverColor: Colors.white,
                              baseBorderColor: TmgColors.primaryNavy.withValues(
                                alpha: 0.14,
                              ),
                              hoverBorderColor: TmgColors.primaryNavy,
                              baseBorderWidth: 1.0,
                              hoverBorderWidth: 1.8,
                              onTap: onStartFree,
                              child: Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: TmgColors.primaryNavy.withValues(
                                        alpha: 0.08,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(
                                      switch (t.name.toLowerCase()) {
                                        final n when n.contains('retail') =>
                                          Icons.storefront,
                                        final n when n.contains('pharm') =>
                                          Icons.local_pharmacy,
                                        final n
                                            when n.contains('rest') ||
                                                n.contains('cafe') =>
                                          Icons.restaurant,
                                        final n when n.contains('hard') =>
                                          Icons.hardware,
                                        final n when n.contains('serv') =>
                                          Icons.handyman,
                                        final n when n.contains('water') =>
                                          Icons.water_drop,
                                        final n
                                            when n.contains('estate') ||
                                                n.contains('rent') =>
                                          Icons.apartment,
                                        final n
                                            when n.contains('sacco') ||
                                                n.contains('micro') =>
                                          Icons.account_balance,
                                        final n when n.contains('school') =>
                                          Icons.school,
                                        final n
                                            when n.contains('fuel') ||
                                                n.contains('energy') =>
                                          Icons.local_gas_station,
                                        final n
                                            when n.contains('agri') ||
                                                n.contains('farm') =>
                                          Icons.agriculture,
                                        _ => Icons.business_center,
                                      },
                                      size: 16,
                                      color: TmgColors.primaryNavy,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      cfg.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11.8,
                                        height: 1.22,
                                        color: TmgColors.primaryNavy,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
          color: const Color(0xFF071120),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                children: [
                  const Text(
                    'WHY GLOBAL ENTERPRISES CHOOSE TMG',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (context, c) {
                      final cols = c.maxWidth >= 920
                          ? 3
                          : (c.maxWidth >= 600 ? 2 : 1);
                      final w = (c.maxWidth - ((cols - 1) * 14)) / cols;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: whyTmg
                            .map(
                              (item) => _HoverActiveCard(
                                width: w,
                                padding: const EdgeInsets.all(16),
                                borderRadius: 14,
                                baseColor: Colors.white.withValues(alpha: 0.06),
                                hoverColor: Colors.white.withValues(
                                  alpha: 0.12,
                                ),
                                baseBorderColor: TmgColors.executiveGold
                                    .withValues(alpha: 0.25),
                                hoverBorderColor: TmgColors.executiveGold,
                                baseBorderWidth: 1.0,
                                hoverBorderWidth: 1.8,
                                isFeatured: true,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: TmgColors.executiveGold
                                                .withValues(alpha: 0.16),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Icon(
                                            item.$3,
                                            size: 16,
                                            color: Colors.amberAccent,
                                          ),
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Text(
                                            item.$1,
                                            style: const TextStyle(
                                              color: Colors.amberAccent,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      item.$2,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                  const SizedBox(height: 26),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF132A4A), Color(0xFF0F3D3E)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.greenAccent.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 14,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'EXPERIENCE TMG INSTANTLY \u2014 24-HOUR LIVE DEMO',
                              style: TextStyle(
                                color: Colors.lightGreenAccent,
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Fully populated workspace: Products, Customers, Employees, Sales Data, Reports & Dashboards. No signup required.',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 14,
                            ),
                          ),
                          onPressed: onTryLiveDemo,
                          icon: const Icon(Icons.play_arrow_rounded, size: 20),
                          label: const Text(
                            'TRY LIVE DEMO',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
          color: const Color(0xFFF8FAFC),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                children: [
                  const Text(
                    'MEET YOUR BUSINESS AI ASSISTANT',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: aiCapabilities
                        .map(
                          (cap) => Chip(
                            backgroundColor: Colors.white,
                            side: const BorderSide(
                              color: TmgColors.primaryNavy,
                            ),
                            avatar: const Icon(
                              Icons.auto_awesome,
                              size: 16,
                              color: TmgColors.primaryNavy,
                            ),
                            label: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 250),
                              child: Text(
                                cap,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 780),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PARTNER PROGRAM \u2014 EARN WITH TMG',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Affiliate: Share link & earn 20% Year 1 + 10% renewal commissions. Reseller: Manage client workspaces. White-Label: Offer TMG under your brand.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 13,
                            ),
                          ),
                          onPressed: onBecomePartner,
                          icon: const Icon(Icons.handshake, size: 17),
                          label: const Text(
                            'BECOME A PARTNER',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
          color: Colors.white,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                children: [
                  const Text(
                    'FREQUENTLY ASKED QUESTIONS',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...faqs.map(
                    (f) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ExpansionTile(
                        title: Text(
                          f.$1,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            child: Text(
                              f.$2,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.black87,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF071120),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'READY TO GROW?',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 24,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'TMG ENTERPRISE \u2014 One Platform. Unlimited Possibilities.',
                          style: TextStyle(
                            color: Colors.amberAccent,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TmgColors.executiveGold,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 13,
                                ),
                              ),
                              onPressed: onStartFree,
                              child: const Text(
                                'Register Business',
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 13,
                                ),
                              ),
                              onPressed: onTryLiveDemo,
                              child: const Text(
                                'Try Live Demo',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 13,
                                ),
                              ),
                              onPressed: onBookDemo,
                              child: const Text(
                                'Book Demo',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.greenAccent,
                                side: BorderSide(
                                  color: Colors.greenAccent.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: () => onOpenPolicy('DOWNLOAD_ANDROID'),
                              icon: const Icon(Icons.android, size: 17),
                              label: const Text(
                                'Download Android (.apk)',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.lightBlueAccent,
                                side: BorderSide(
                                  color: Colors.lightBlueAccent.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: () => onOpenPolicy('DOWNLOAD_WINDOWS'),
                              icon: const Icon(Icons.desktop_windows, size: 17),
                              label: const Text(
                                'Download Windows (.exe)',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 88),
      ],
    );
  }
}

class _HoverActiveCard extends StatefulWidget {
  final double? width;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color baseColor;
  final Color hoverColor;
  final Color baseBorderColor;
  final Color hoverBorderColor;
  final double baseBorderWidth;
  final double hoverBorderWidth;
  final bool isFeatured;
  final VoidCallback? onTap;
  final Widget child;
  const _HoverActiveCard({
    this.width,
    this.constraints,
    required this.padding,
    required this.borderRadius,
    required this.baseColor,
    required this.hoverColor,
    required this.baseBorderColor,
    required this.hoverBorderColor,
    this.baseBorderWidth = 1.0,
    this.hoverBorderWidth = 2.0,
    this.isFeatured = false,
    this.onTap,
    required this.child,
  });
  @override
  State<_HoverActiveCard> createState() => _HoverActiveCardState();
}

class _HoverActiveCardState extends State<_HoverActiveCard> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) {
    final active = _hovered;
    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          width: widget.width,
          constraints: widget.constraints,
          padding: widget.padding,
          decoration: BoxDecoration(
            color: active ? widget.hoverColor : widget.baseColor,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(
              color: active ? widget.hoverBorderColor : widget.baseBorderColor,
              width: active ? widget.hoverBorderWidth : widget.baseBorderWidth,
            ),
            boxShadow: [
              BoxShadow(
                color: active
                    ? widget.hoverBorderColor.withValues(alpha: 0.24)
                    : (widget.isFeatured
                          ? TmgColors.executiveGold.withValues(alpha: 0.16)
                          : Colors.black.withValues(alpha: 0.04)),
                blurRadius: active ? 18 : (widget.isFeatured ? 14 : 8),
                offset: Offset(0, active ? 6 : 4),
              ),
            ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
