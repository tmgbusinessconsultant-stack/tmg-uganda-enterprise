import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../services/enterprise/enterprise_p2_engine.dart';
import '../../services/offline/tmg_store.dart';

class DeveloperPortalScreen extends StatefulWidget {
  final TmgStore? store;
  final String developerId;
  const DeveloperPortalScreen({super.key, this.store, this.developerId = 'dev_kampala_fintech'});
  @override
  State<DeveloperPortalScreen> createState() => _DeveloperPortalScreenState();
}

class _DeveloperPortalScreenState extends State<DeveloperPortalScreen> {
  int _tabIndex = 0;
  void _openSubmitAppDialog(MarketplaceDeveloperProfile dev) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '20');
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
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'App Name', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder(), isDense: true),
                  items: EnterpriseP2Engine.marketplaceCategories.where((c) => c != 'All').map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monthly Subscription (USD)', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'App Description & Scopes', border: OutlineInputBorder(), isDense: true)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: TmgColors.primaryNavy),
              onPressed: () {
                EnterpriseP2Engine.submitAppForReview(developerId: dev.developerId, developerName: dev.companyName, name: nameCtrl.text.trim().isEmpty ? 'ERP Webhook Bridge' : nameCtrl.text.trim(), description: descCtrl.text.trim().isEmpty ? 'Certified REST & Webhook connector' : descCtrl.text.trim(), category: category, monthlyPriceUsd: double.tryParse(priceCtrl.text.trim()) ?? 20.0, requestedPermissions: const ['read:invoices', 'webhooks:manage']);
                Navigator.pop(ctx);
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Submitted! Awaiting TMG Admin security review before publication.')));
              },
              child: const Text('Submit to Review Queue'),
            ),
          ],
        ),
      ),
    );
  }
  void _openPublishChangelogDialog(MarketplaceAppListing app, String devName) {
    final notesCtrl = TextEditingController(text: 'v1.4.0: Enhanced webhook retry resilience & tax audit fields');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Publish Version Changelog • ${app.name}'),
        content: TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Version & Release Notes', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              EnterpriseP2Engine.publishAppVersion(appId: app.appId, versionNotes: notesCtrl.text.trim(), developerName: devName);
              Navigator.pop(ctx);
              setState(() {});
            },
            child: const Text('Publish Release'),
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final devs = EnterpriseP2Engine.developers;
    final dev = devs.firstWhere((d) => d.developerId == widget.developerId, orElse: () => devs.isNotEmpty ? devs.first : MarketplaceDeveloperProfile(developerId: widget.developerId, companyName: 'Kampala Fintech Studio', taxId: 'TIN-0000', country: 'Uganda', payoutAccount: 'Equity Bank'));
    final kyc = EnterpriseP2Engine.kycChecksForDeveloper(dev.developerId);
    final analytics = EnterpriseP2Engine.developerAnalyticsSnapshot(dev.developerId);
    final myApps = EnterpriseP2Engine.allMarketplaceApps.where((a) => a.developerId == dev.developerId).toList();
    final myLedger = EnterpriseP2Engine.marketplaceRevenueLedger.where((e) => e.developerId == dev.developerId).toList();
    final payouts = EnterpriseP2Engine.completedDeveloperPayouts.where((p) => p['developerId'] == dev.developerId).toList();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text('TMG Developer Portal (TMG_DEVELOPER)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        actions: [TextButton.icon(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.logout, color: TmgColors.accentGold, size: 18), label: const Text('Exit', style: TextStyle(color: TmgColors.accentGold)))],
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
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [Text(dev.companyName, style: const TextStyle(color: TmgColors.accentGold, fontWeight: FontWeight.w900, fontSize: 15)), Chip(label: Text(EnterpriseP2Engine.isDeveloperFullyVerified(dev.developerId) ? '4/4 KYC VERIFIED' : 'KYC PENDING', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)), visualDensity: VisualDensity.compact)]),
                  const SizedBox(height: 4),
                  Text('Role: TMG_DEVELOPER • ${dev.country} • Tax ID: ${dev.taxId} • Status: ${dev.status}', style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                  const SizedBox(height: 8),
                  Text('Pending Payout Balance (80% Share): \$${dev.totalEarningsUsd.toStringAsFixed(2)} • Payout: ${dev.payoutAccount}', style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(label: Text('My Apps (${myApps.length})'), selected: _tabIndex == 0, onSelected: (_) => setState(() => _tabIndex = 0)),
              ChoiceChip(label: const Text('Analytics & Trust KYC'), selected: _tabIndex == 1, onSelected: (_) => setState(() => _tabIndex = 1)),
              ChoiceChip(label: const Text('Payouts, Tax & Sandbox'), selected: _tabIndex == 2, onSelected: (_) => setState(() => _tabIndex = 2)),
            ],
          ),
          const SizedBox(height: 12),
          if (_tabIndex == 0) ...[
            Row(children: [const Expanded(child: Text('CERTIFIED APPS & VERSION CHANGELOGS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black54))), FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: TmgColors.primaryNavy), onPressed: dev.status == 'SUSPENDED' ? null : () => _openSubmitAppDialog(dev), icon: const Icon(Icons.upload, size: 16), label: const Text('Submit New App'))]),
            const SizedBox(height: 8),
            ...myApps.map((app) {
              final changelog = EnterpriseP2Engine.changelogForApp(app.appId);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [Expanded(child: Text('${app.name} (${app.category}) • \$${app.monthlyPriceUsd.toStringAsFixed(0)}/mo', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))), TextButton(onPressed: () => _openPublishChangelogDialog(app, dev.companyName), child: const Text('+ Release Notes', style: TextStyle(fontSize: 11)))]),
                      Text(app.description, style: const TextStyle(fontSize: 11.5)),
                      const SizedBox(height: 4),
                      Text('Certification: ${app.reviewStatus} • Installs: ${app.installCount} • Rating: ${app.rating}★', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: TmgColors.primaryNavy)),
                      const SizedBox(height: 4),
                      Text('Latest Changelog: ${changelog.first}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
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
                final bi = EnterpriseP2Engine.developerSuccessIntelligence(dev.developerId);
                final adoption = bi['featureAdoption'] as List<Map<String, dynamic>>;
                final heatmap = bi['usageHeatmap'] as List<Map<String, dynamic>>;
                final apiIntel = bi['apiAndWebhookIntelligence'] as Map<String, dynamic>;
                final supportIntel = bi['supportAnalytics'] as Map<String, dynamic>;
                final acquisition = bi['acquisitionChannels'] as List<Map<String, dynamic>>;
                final cohorts = bi['revenueCohorts'] as Map<String, dynamic>;
                final churnReasons = bi['churnReasons'] as List<Map<String, dynamic>>;
                final health = bi['appHealth'] as Map<String, dynamic>;
                final funnel = bi['conversionFunnel'] as Map<String, dynamic>;
                final countries = bi['topCountries'] as List<Map<String, dynamic>>;
                final industries = bi['topIndustries'] as List<Map<String, dynamic>>;
                final trend = bi['installTrend30d'] as List<int>;
                return Card(
                  color: Colors.indigo.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.insights, color: TmgColors.primaryNavy, size: 18),
                            const SizedBox(width: 8),
                            const Expanded(child: Text('DEVELOPER BUSINESS INTELLIGENCE & GROWTH ANALYTICS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: TmgColors.primaryNavy))),
                            Chip(label: Text('App Score: ${bi['appPerformanceScore']}/100', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)), visualDensity: VisualDensity.compact),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            Text('30d Revenue Forecast: \$${(bi['projected30dDevRevenueUsd'] as double).toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: TmgColors.statusGreen)),
                            Text('Churn Rate: ${bi['churnPercent']}%', style: const TextStyle(fontSize: 11.5, color: Colors.deepOrange, fontWeight: FontWeight.w600)),
                            Text('Install Trend (3M): ${trend.join(' -> ')}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('Conversion Funnel: ${funnel['storeViews']} Views -> ${funnel['permissionPrompts']} Consent -> ${funnel['activeInstalls']} Installs (${funnel['viewToInstallPercent']}% CVR)', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                        const SizedBox(height: 4),
                        Text('Top Countries: ${countries.map((c) => '${c['country']} (${c['sharePercent']}%)').join(' • ')}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                        Text('Top Industries: ${industries.map((i) => '${i['industry']} (${i['sharePercent']}%)').join(' • ')}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                        const Divider(height: 14),
                        Text('App Reliability Health Score: ${health['healthScore']}/100 (Crash-Free ${health['crashFreePercent']}% • Webhooks ${health['webhookSuccessPercent']}% • API Errors ${health['apiErrorPercent']}% • Sync ${health['syncSuccessPercent']}%)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: TmgColors.statusGreen)),
                        const SizedBox(height: 4),
                        Text('Acquisition Channels: ${acquisition.map((a) => '${a['channel']} (${a['sharePercent']}%)').join(' • ')}', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                        Text('Revenue Cohorts: M1 \$${(cohorts['month1Usd'] as double).toStringAsFixed(0)} -> M2 \$${(cohorts['month2Usd'] as double).toStringAsFixed(0)} -> M3 \$${(cohorts['month3Usd'] as double).toStringAsFixed(0)} (${cohorts['netDollarRetentionPercent']}% NDR)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.indigo)),
                        Text('Churn Reasons: ${churnReasons.map((r) => '${r['reason']} (${r['percent']}%)').join(' • ')}', style: const TextStyle(fontSize: 11, color: Colors.deepOrange)),
                        const Divider(height: 14),
                        Text('Customer Engagement Score: ${bi['customerEngagementScore']}/100 • Daily API Calls: ${apiIntel['dailyApiCalls']} (+${apiIntel['apiGrowth7dPercent']}%) • Webhooks/wk: ${apiIntel['weeklyWebhookEvents']} (Top: ${apiIntel['topWebhookEvent']})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: TmgColors.primaryNavy)),
                        const SizedBox(height: 4),
                        Text('Feature Adoption: ${adoption.map((f) => '${f['feature']} (${f['adoptionPercent']}%)').join(' • ')}', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                        Text('Usage Heatmap: ${heatmap.map((h) => '${h['window']} ${h['sharePercent']}%').join(' • ')} • Support: ${supportIntel['medianResolutionHours']}h median (${supportIntel['csatPercent']}% CSAT)', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
                    const Text('MARKETPLACE PERFORMANCE & RETENTION ANALYTICS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: TmgColors.primaryNavy)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Text('Total Installs: ${analytics['installs']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        Text('Active Businesses: ${analytics['activeBusinesses']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: TmgColors.statusGreen)),
                        Text('Uninstalls: ${analytics['uninstalls']}', style: const TextStyle(fontSize: 12)),
                        Text('Retention: ${(analytics['retentionPercent'] as double).toStringAsFixed(1)}%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.indigo)),
                        Text('Avg Rating: ${(analytics['avgRating'] as double).toStringAsFixed(1)}★', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ],
                    ),
                    const Divider(height: 18),
                    const Text('4-PILLAR DEVELOPER TRUST VERIFICATION', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: TmgColors.primaryNavy)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 8, runSpacing: 6, children: [_kycBadge('Identity', kyc['identityVerified'] ?? false), _kycBadge('Business', kyc['businessVerified'] ?? false), _kycBadge('Tax', kyc['taxVerified'] ?? false), _kycBadge('Bank', kyc['bankVerified'] ?? false)]),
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
final stmt = EnterpriseP2Engine.developerFinancialStatement(dev.developerId);
return Card(
color: Colors.blueGrey.shade50,
child: Padding(
padding: const EdgeInsets.all(12),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text('MONTHLY DEVELOPER STATEMENT (${stmt['statementPeriod']}) • SCHEDULE: ${stmt['payoutCadence']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: TmgColors.primaryNavy)),
const SizedBox(height: 6),
Wrap(
spacing: 12,
runSpacing: 6,
children: [
Text('Gross Revenue: \$${(stmt['grossRevenueUsd'] as double).toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
Text('TMG Commission (20%): \$${(stmt['tmgCommissionUsd'] as double).toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
Text('Net Revenue (Settled): \$${(stmt['settledNetPaidUsd'] as double).toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: TmgColors.statusGreen)),
Text('Pending Net Payout: \$${(stmt['pendingNetUsd'] as double).toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.indigo)),
Text('Tax Withheld: \$${((stmt['settledTaxWithheldUsd'] as double) + (stmt['pendingTaxUsd'] as double)).toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, color: Colors.deepOrange)),
],
),
const SizedBox(height: 4),
Text('Next Scheduled Payout Date: ${stmt['nextPayoutDate']} • Tax ID: ${stmt['taxId']}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
],
),
),
);
},
),
const SizedBox(height: 8),
                    const Text('SANDBOX CREDENTIALS & WEBHOOK SDK', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: TmgColors.primaryNavy)),
                    const SizedBox(height: 6),
                    const SelectableText('Sandbox API Key: tmg_test_sandbox_88419200a4bc', style: TextStyle(fontFamily: 'monospace', fontSize: 12)),
                    const SizedBox(height: 6),
                    Text('Tax Withholding Rate: ${EnterpriseP2Engine.developerWithholdingTaxPercent.toStringAsFixed(0)}% • Tax ID: ${dev.taxId}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text('PAYOUT SETTLEMENTS & TAX DEDUCTION CERTIFICATES', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 6),
            ...payouts.map((p) => Card(child: ListTile(dense: true, leading: const Icon(Icons.receipt_long, color: TmgColors.statusGreen), title: Text('Payout ${p['payoutId']} • Net Paid: \$${(p['netPaidUsd'] as double).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)), subtitle: Text('Gross: \$${(p['grossUsd'] as double).toStringAsFixed(2)} • Withholding Tax Deducted: \$${(p['taxWithheldUsd'] as double).toStringAsFixed(2)}', style: const TextStyle(fontSize: 11))))),
            ...myLedger.take(5).map((entry) => Card(child: ListTile(dense: true, title: Text('${entry.appName} — Gross \$${entry.grossAmountUsd.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)), subtitle: Text('Developer Share (80%): \$${entry.developerShareUsd.toStringAsFixed(2)} • TMG Commission (20%): \$${entry.tmgCommissionUsd.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11))))),
          ],
        ],
      ),
    );
  }
  Widget _kycBadge(String label, bool passed) {
    return Chip(avatar: Icon(passed ? Icons.verified : Icons.hourglass_bottom, size: 15, color: passed ? TmgColors.statusGreen : Colors.orange), label: Text('$label: ${passed ? 'Verified' : 'Pending'}', style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact);
  }
}




