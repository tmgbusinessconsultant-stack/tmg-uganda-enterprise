// F7 family: docs/families/F7.md
import '../developer_auth/developer_auth_gate.dart';
import '../../models/developer/developer_identity_model.dart';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/enterprise/enterprise_p2_engine.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class DeveloperPortalScreen extends StatefulWidget {
  final TmgStore? store;
  final String developerId;
  final DeveloperIdentity? session;
  const DeveloperPortalScreen({
    super.key,
    this.store,
    required this.developerId,
    this.session,
  });
  @override
  State<DeveloperPortalScreen> createState() => _DeveloperPortalScreenState();
}

class _DeveloperPortalScreenState extends State<DeveloperPortalScreen> {
  int _tabIndex = 0;
  int _keyRotationVersion = 1;
  Map<String, dynamic>? _lastWebhookTest;
  String? _sandboxStatusBanner;
  void _openSubmitAppDialog(MarketplaceDeveloperProfile dev) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '20');
    final fieldErrors = <String, String?>{};
    String category = 'Tax';
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Submit App for TMG Certification'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  onChanged: (_) {
                    if (fieldErrors.containsKey('name')) {
                      setDialogState(() => fieldErrors.remove('name'));
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'App Name',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ).copyWith(errorText: fieldErrors['name']),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: EnterpriseP2Engine.marketplaceCategories
                      .where((c) => c != 'All')
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) {
                    if (fieldErrors.containsKey('price')) {
                      setDialogState(() => fieldErrors.remove('price'));
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Monthly Subscription (USD)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ).copyWith(errorText: fieldErrors['price']),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  onChanged: (_) {
                    if (fieldErrors.containsKey('description')) {
                      setDialogState(() => fieldErrors.remove('description'));
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'App Description & Scopes',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ).copyWith(errorText: fieldErrors['description']),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
              ),
              onPressed: () {
                final name = nameCtrl.text.trim();
                final description = descCtrl.text.trim();
                final price = double.tryParse(priceCtrl.text.trim());
                if (name.isEmpty) fieldErrors['name'] = 'App Name is required.';
                if (description.isEmpty) {
                  fieldErrors['description'] =
                      'App Description & Scopes is required.';
                }
                if (price == null || !price.isFinite || price < 0) {
                  fieldErrors['price'] =
                      'Enter a valid monthly USD amount of 0 or greater.';
                }
                if (fieldErrors.isNotEmpty) {
                  setDialogState(() {});
                  return;
                }
                if (price == null) return;
                EnterpriseP2Engine.submitAppForReview(
                  developerId: dev.developerId,
                  developerName: dev.companyName,
                  name: name,
                  description: description,
                  category: category,
                  monthlyPriceUsd: price,
                  requestedPermissions: const [
                    'read:invoices',
                    'webhooks:manage',
                  ],
                );
                Navigator.pop(ctx);
                setState(() {});
                TmgMessenger.info(
                  context,
                  'Submitted! Awaiting TMG Admin security review before publication.',
                );
              },
              child: const Text('Submit to Review Queue'),
            ),
          ],
        ),
      ),
    );
  }

  void _openPublishChangelogDialog(MarketplaceAppListing app, String devName) {
    final notesCtrl = TextEditingController();
    String? notesError;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Publish Version Changelog • ${app.name}'),
          content: TextField(
            controller: notesCtrl,
            onChanged: (_) {
              if (notesError != null) setDialogState(() => notesError = null);
            },
            decoration: const InputDecoration(
              labelText: 'Version & Release Notes',
              border: OutlineInputBorder(),
            ).copyWith(errorText: notesError),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final notes = notesCtrl.text.trim();
                if (notes.isEmpty) {
                  setDialogState(
                    () => notesError = 'Version & Release Notes are required.',
                  );
                  return;
                }
                EnterpriseP2Engine.publishAppVersion(
                  appId: app.appId,
                  versionNotes: notes,
                  developerName: devName,
                  actorDeveloperId:
                      widget.session?.developerId ?? widget.developerId,
                );
                Navigator.pop(ctx);
                setState(() {});
              },
              child: const Text('Publish Release'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeSession =
        widget.session ?? DeveloperSessionManager.currentSession;
    if (activeSession == null ||
        !activeSession.emailVerified ||
        !activeSession.mfaEnabled ||
        activeSession.developerId != widget.developerId) {
      return Scaffold(
        appBar: AppBar(title: const Text('Developer Access Denied')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Access denied: Verified email and active multi-factor authentication (MFA) are required to access the Developer Portal.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final devs = EnterpriseP2Engine.developers;
    final dev = devs.firstWhere(
      (d) => d.developerId == widget.developerId,
      orElse: () => devs.isNotEmpty
          ? devs.first
          : MarketplaceDeveloperProfile(
              developerId: widget.developerId,
              companyName: 'Kampala Fintech Studio',
              taxId: 'TIN-0000',
              country: 'Uganda',
              payoutAccount: 'Equity Bank',
            ),
    );
    final kyc = EnterpriseP2Engine.kycChecksForDeveloper(dev.developerId);
    final analytics = EnterpriseP2Engine.developerAnalyticsSnapshot(
      dev.developerId,
    );
    final myApps = EnterpriseP2Engine.allMarketplaceApps
        .where((a) => a.developerId == dev.developerId)
        .toList();
    final myLedger = EnterpriseP2Engine.marketplaceRevenueLedger
        .where((e) => e.developerId == dev.developerId)
        .toList();
    final payouts = EnterpriseP2Engine.completedDeveloperPayouts
        .where((p) => p['developerId'] == dev.developerId)
        .toList();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'TMG Developer Portal (TMG_DEVELOPER)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(
              Icons.logout,
              color: TmgColors.accentGold,
              size: 20,
            ),
            label: const Text(
              'Exit',
              style: TextStyle(color: TmgColors.accentGold),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: TmgColors.primaryNavy,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        dev.companyName,
                        style: const TextStyle(
                          color: TmgColors.accentGold,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: TmgColors.onBrand54,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          EnterpriseP2Engine.isDeveloperFullyVerified(
                                dev.developerId,
                              )
                              ? '4/4 KYC VERIFIED'
                              : 'KYC PENDING',
                          style: const TextStyle(
                            color: TmgColors.onBrand,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Role: TMG_DEVELOPER • ${dev.country} • Tax ID: ${dev.taxId} • Status: ${dev.status}',
                    style: const TextStyle(
                      color: TmgColors.onBrandMuted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pending Payout Balance (80% Share): \$${dev.totalEarningsUsd.toStringAsFixed(2)} • Payout: ${dev.payoutAccount}',
                    style: const TextStyle(
                      color: TmgColors.positive,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _tabPill('My Apps (${myApps.length})', 0),
              _tabPill('Analytics & Trust KYC', 1),
              _tabPill('Payouts, Tax & Sandbox', 2),
            ],
          ),
          const SizedBox(height: 12),
          if (_tabIndex == 0) ...[
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'CERTIFIED APPS & VERSION CHANGELOGS',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                  ),
                  onPressed: dev.status == 'SUSPENDED'
                      ? null
                      : () => _openSubmitAppDialog(dev),
                  icon: const Icon(Icons.upload, size: 16),
                  label: const Text('Submit New App'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...myApps.map((app) {
              final changelog = EnterpriseP2Engine.changelogForApp(app.appId);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${app.name} (${app.category}) • \$${app.monthlyPriceUsd.toStringAsFixed(0)}/mo',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _openPublishChangelogDialog(
                              app,
                              dev.companyName,
                            ),
                            child: const Text(
                              '+ Release Notes',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        app.description,
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Status: ${app.reviewStatus} | Tier: ${app.certificationTier.badgeLabel} | Risk: ${EnterpriseP2Engine.evaluatePermissionRisk(app.requestedPermissions).level.badgeLabel} • Installs: ${app.installCount} • Rating: ${app.rating}/5',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Latest Changelog: ${changelog.first}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ] else if (_tabIndex == 1) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Builder(
                      builder: (_) {
                        final bi =
                            EnterpriseP2Engine.developerSuccessIntelligence(
                              dev.developerId,
                            );
                        final adoption =
                            bi['featureAdoption'] as List<Map<String, dynamic>>;
                        final heatmap =
                            bi['usageHeatmap'] as List<Map<String, dynamic>>;
                        final apiIntel =
                            bi['apiAndWebhookIntelligence']
                                as Map<String, dynamic>;
                        final supportIntel =
                            bi['supportAnalytics'] as Map<String, dynamic>;
                        final acquisition =
                            bi['acquisitionChannels']
                                as List<Map<String, dynamic>>;
                        final cohorts =
                            bi['revenueCohorts'] as Map<String, dynamic>;
                        final churnReasons =
                            bi['churnReasons'] as List<Map<String, dynamic>>;
                        final health = bi['appHealth'] as Map<String, dynamic>;
                        final funnel =
                            bi['conversionFunnel'] as Map<String, dynamic>;
                        final countries =
                            bi['topCountries'] as List<Map<String, dynamic>>;
                        final industries =
                            bi['topIndustries'] as List<Map<String, dynamic>>;
                        final trend = bi['installTrend30d'] as List<int>;
                        return Card(
                          color: TmgColors.infoSurface,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.insights,
                                      color: TmgColors.primaryNavy,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    const Expanded(
                                      child: Text(
                                        'DEVELOPER BUSINESS INTELLIGENCE & GROWTH ANALYTICS',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: TmgColors.primaryNavy,
                                        ),
                                      ),
                                    ),
                                    Chip(
                                      label: Text(
                                        'App Score: ${bi['appPerformanceScore']}/100',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 6,
                                  children: [
                                    Text(
                                      '30d Revenue Forecast: \$${(bi['projected30dDevRevenueUsd'] as double).toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: TmgColors.statusGreen,
                                      ),
                                    ),
                                    Text(
                                      'Churn Rate: ${bi['churnPercent']}%',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: TmgColors.warning,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      'Install Trend (3M): ${trend.join(' -> ')}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Conversion Funnel: ${funnel['storeViews']} Views -> ${funnel['permissionPrompts']} Consent -> ${funnel['activeInstalls']} Installs (${funnel['viewToInstallPercent']}% CVR)',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: TmgColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Top Countries: ${countries.map((c) => '${c['country']} (${c['sharePercent']}%)').join(' • ')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: TmgColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  'Top Industries: ${industries.map((i) => '${i['industry']} (${i['sharePercent']}%)').join(' • ')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: TmgColors.textSecondary,
                                  ),
                                ),
                                const Divider(height: 14),
                                Text(
                                  'App Reliability Health Score: ${health['healthScore']}/100 (Crash-Free ${health['crashFreePercent']}% • Webhooks ${health['webhookSuccessPercent']}% • API Errors ${health['apiErrorPercent']}% • Sync ${health['syncSuccessPercent']}%)',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: TmgColors.statusGreen,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Acquisition Channels: ${acquisition.map((a) => '${a['channel']} (${a['sharePercent']}%)').join(' • ')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: TmgColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Revenue Cohorts: M1 \$${(cohorts['month1Usd'] as double).toStringAsFixed(0)} -> M2 \$${(cohorts['month2Usd'] as double).toStringAsFixed(0)} -> M3 \$${(cohorts['month3Usd'] as double).toStringAsFixed(0)} (${cohorts['netDollarRetentionPercent']}% NDR)',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: TmgColors.info,
                                  ),
                                ),
                                Text(
                                  'Churn Reasons: ${churnReasons.map((r) => '${r['reason']} (${r['percent']}%)').join(' • ')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: TmgColors.warning,
                                  ),
                                ),
                                const Divider(height: 14),
                                Text(
                                  'Customer Engagement Score: ${bi['customerEngagementScore']}/100 • Daily API Calls: ${apiIntel['dailyApiCalls']} (+${apiIntel['apiGrowth7dPercent']}%) • Webhooks/wk: ${apiIntel['weeklyWebhookEvents']} (Top: ${apiIntel['topWebhookEvent']})',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Feature Adoption: ${adoption.map((f) => '${f['feature']} (${f['adoptionPercent']}%)').join(' • ')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: TmgColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Usage Heatmap: ${heatmap.map((h) => '${h['window']} ${h['sharePercent']}%').join(' • ')} • Support: ${supportIntel['medianResolutionHours']}h median (${supportIntel['csatPercent']}% CSAT)',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: TmgColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'MARKETPLACE PERFORMANCE & RETENTION ANALYTICS',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Text(
                          'Total Installs: ${analytics['installs']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          'Active Businesses: ${analytics['activeBusinesses']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: TmgColors.statusGreen,
                          ),
                        ),
                        Text(
                          'Uninstalls: ${analytics['uninstalls']}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          'Retention: ${(analytics['retentionPercent'] as double).toStringAsFixed(1)}%',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: TmgColors.info,
                          ),
                        ),
                        Text(
                          'Avg Rating: ${(analytics['avgRating'] as double).toStringAsFixed(1)}/5',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 18),
                    const Text(
                      '4-PILLAR DEVELOPER TRUST VERIFICATION',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _kycBadge('Identity', kyc['identityVerified'] ?? false),
                        _kycBadge('Business', kyc['businessVerified'] ?? false),
                        _kycBadge('Tax', kyc['taxVerified'] ?? false),
                        _kycBadge('Bank', kyc['bankVerified'] ?? false),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Builder(
                      builder: (_) {
                        final stmt =
                            EnterpriseP2Engine.developerFinancialStatement(
                              dev.developerId,
                            );
                        return Card(
                          color: TmgColors.bgLight,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'MONTHLY DEVELOPER STATEMENT (${stmt['statementPeriod']}) • SCHEDULE: ${stmt['payoutCadence']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 6,
                                  children: [
                                    Text(
                                      'Gross Revenue: \$${(stmt['grossRevenueUsd'] as double).toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'TMG Commission (20%): \$${(stmt['tmgCommissionUsd'] as double).toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: TmgColors.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      'Net Revenue (Settled): \$${(stmt['settledNetPaidUsd'] as double).toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: TmgColors.statusGreen,
                                      ),
                                    ),
                                    Text(
                                      'Pending Net Payout: \$${(stmt['pendingNetUsd'] as double).toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: TmgColors.info,
                                      ),
                                    ),
                                    Text(
                                      'Tax Withheld: \$${((stmt['settledTaxWithheldUsd'] as double) + (stmt['pendingTaxUsd'] as double)).toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: TmgColors.warning,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Next Scheduled Payout Date: ${stmt['nextPayoutDate']} • Tax ID: ${stmt['taxId']}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: TmgColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'SANDBOX DEMO ONLY - NOT CONNECTED TO A LIVE ENDPOINT',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Builder(
                      builder: (context) {
                        final creds =
                            EnterpriseP2Engine.generateDeveloperSandboxCredentials(
                              dev.developerId,
                              rotationVersion: _keyRotationVersion,
                            );
                        final preflight =
                            EnterpriseP2Engine.evaluateAppCertificationPreflight(
                              developerId: dev.developerId,
                              appName: myApps.isNotEmpty
                                  ? myApps.first.name
                                  : 'TMG Partner Connector',
                            );
                        final checks = preflight['checks'] as Map<String, bool>;
                        final cert = EnterpriseP2Engine.issueCertificationBadge(
                          developerId: dev.developerId,
                          appId: myApps.isNotEmpty
                              ? myApps.first.appId
                              : 'app_sandbox_01',
                          appName: myApps.isNotEmpty
                              ? myApps.first.name
                              : 'TMG Partner Connector',
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sandbox API Key: ${creds['sandboxApiKey']}',
                              key: const Key('dev_sandbox_api_key_text'),
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Webhook Secret: ${creds['webhookSigningSecret']}',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: TmgColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _sandboxActionBtn(
                                  key: const Key('dev_rotate_sandbox_key_btn'),
                                  icon: Icons.refresh,
                                  label: 'Rotate Keys',
                                  primary: false,
                                  onTap: () {
                                    setState(() {
                                      _keyRotationVersion += 1;
                                      _sandboxStatusBanner =
                                          'Rotated Sandbox credentials to v$_keyRotationVersion.';
                                    });
                                  },
                                ),
                                _sandboxActionBtn(
                                  key: const Key('dev_fire_test_webhook_btn'),
                                  icon: Icons.bolt,
                                  label: 'Simulate Demo Webhook',
                                  primary: true,
                                  onTap: () {
                                    final res =
                                        EnterpriseP2Engine.simulateSandboxWebhookEvent(
                                          developerId: dev.developerId,
                                          rotationVersion: _keyRotationVersion,
                                        );
                                    setState(() => _lastWebhookTest = res);
                                  },
                                ),
                                _sandboxActionBtn(
                                  key: const Key('dev_copy_cert_btn'),
                                  icon: Icons.verified_user,
                                  label: 'Cert: ${cert['certificateId']}',
                                  primary: false,
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(
                                        text: cert['certificateId']!,
                                      ),
                                    );
                                    setState(() {
                                      _sandboxStatusBanner =
                                          'Copied Certificate ID ${cert['certificateId']}';
                                    });
                                  },
                                ),
                              ],
                            ),
                            if (_sandboxStatusBanner != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _sandboxStatusBanner!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: TmgColors.statusGreen,
                                ),
                              ),
                            ],
                            if (_lastWebhookTest != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                key: const Key('dev_webhook_delivery_banner'),
                                width: double.infinity,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: TmgColors.warningSurface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: TmgColors.warning),
                                ),
                                child: Text(
                                  'DEMO ONLY - NOT CONNECTED: Simulated webhook payload; no request was sent to an endpoint.\nEvent: ${_lastWebhookTest!['eventType']}\nSignature: ${_lastWebhookTest!['signatureHeader']}',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    color: TmgColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                            const Divider(height: 16),
                            Text(
                              '5-POINT CERTIFICATION PRE-FLIGHT GATE (${preflight['scorePercent']}% READY)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: checks.entries
                                  .map((e) => _kycBadge(e.key, e.value))
                                  .toList(),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tax Withholding Rate: ${EnterpriseP2Engine.developerWithholdingTaxPercent.toStringAsFixed(0)}% • Tax ID: ${dev.taxId}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'PAYOUT SETTLEMENTS & TAX DEDUCTION CERTIFICATES',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: TmgColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            ...payouts.map(
              (p) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Payout ${p['payoutId']} - Net Paid: \$${(p['netPaidUsd'] as double).toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        'Gross: \$${(p['grossUsd'] as double).toStringAsFixed(2)} - Withholding Tax Deducted: \$${(p['taxWithheldUsd'] as double).toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ...myLedger
                .take(5)
                .map(
                  (entry) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${entry.appName} - Gross \$${entry.grossAmountUsd.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            'Developer Share (80%): \$${entry.developerShareUsd.toStringAsFixed(2)} - TMG Commission (20%): \$${entry.tmgCommissionUsd.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: TmgColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _sandboxActionBtn({
    required Key key,
    required IconData icon,
    required String label,
    required bool primary,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: primary ? TmgColors.primaryNavy : TmgColors.onBrand,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: TmgColors.primaryNavy.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: primary ? TmgColors.onBrand : TmgColors.primaryNavy,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primary ? TmgColors.onBrand : TmgColors.primaryNavy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabPill(String label, int index) {
    final active = _tabIndex == index;
    return InkWell(
      onTap: () => setState(() => _tabIndex = index),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? TmgColors.primaryNavy : TmgColors.border,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? TmgColors.onBrand : TmgColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _kycBadge(String label, bool passed) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: passed ? TmgColors.activeSurface : TmgColors.warningSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: passed ? TmgColors.activeSurface : TmgColors.warningSurface,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            passed ? Icons.verified : Icons.hourglass_bottom,
            size: 14,
            color: passed ? TmgColors.statusGreen : TmgColors.warning,
          ),
          const SizedBox(width: 4),
          Text(
            '$label: ${passed ? 'Verified' : 'Pending'}',
            style: const TextStyle(fontSize: 11),
          ),
        ],
      ),
    );
  }
}
