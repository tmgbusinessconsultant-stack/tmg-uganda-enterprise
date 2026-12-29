// F4 family: docs/families/F4.md
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/enterprise/enterprise_p2_engine.dart';
import '../services/offline/tmg_store.dart';

import 'tmg_messenger.dart';

class TmgMarketplaceSheet extends StatefulWidget {
  final TmgStore store;
  final String businessId;
  final String businessName;
  const TmgMarketplaceSheet({
    super.key,
    required this.store,
    required this.businessId,
    required this.businessName,
  });
  @override
  State<TmgMarketplaceSheet> createState() => _TmgMarketplaceSheetState();
}

class _TmgMarketplaceSheetState extends State<TmgMarketplaceSheet> {
  int _tabIndex = 0;
  String _selectedCategory = 'All';

  void _promptPermissionConsentAndInstall(MarketplaceAppListing app) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Install ${app.name}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Publisher: ${app.developerName} • \$${app.monthlyPriceUsd.toStringAsFixed(2)}/month',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: TmgColors.primaryNavy,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'This app requests access to your business workspace:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            ...app.requestedPermissions.map(
              (perm) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle,
                      size: 16,
                      color: TmgColors.statusGreen,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      perm,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Deny'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
            ),
            onPressed: () {
              EnterpriseP2Engine.installMarketplaceApp(
                businessId: widget.businessId,
                appId: app.appId,
                actorName: widget.businessName,
              );
              Navigator.pop(ctx);
              setState(() {});
              TmgMessenger.info(
                context,
                'Installed ${app.name} & provisioned scoped API key + webhooks!',
              );
            },
            icon: const Icon(Icons.verified_user, size: 16),
            label: const Text('Allow & Install'),
          ),
        ],
      ),
    );
  }

  void _promptReviewDialog(InstalledMarketplaceApp inst) {
    final reviewCtrl = TextEditingController();
    double stars = 5.0;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Review ${inst.appName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<double>(
                initialValue: stars,
                decoration: const InputDecoration(
                  labelText: 'Rating',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 5.0,
                    child: Text('5.0/5 — Outstanding'),
                  ),
                  DropdownMenuItem(
                    value: 4.5,
                    child: Text('4.5/5 — Very Good'),
                  ),
                  DropdownMenuItem(value: 4.0, child: Text('4.0/5 — Good')),
                ],
                onChanged: (v) {
                  if (v != null) setDialogState(() => stars = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reviewCtrl,
                decoration: const InputDecoration(
                  labelText: 'Your feedback for other business owners',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                EnterpriseP2Engine.addMarketplaceAppReview(
                  appId: inst.appId,
                  reviewerName: widget.businessName,
                  rating: stars,
                  reviewText: reviewCtrl.text.trim().isEmpty
                      ? 'Reliable integration.'
                      : reviewCtrl.text.trim(),
                );
                Navigator.pop(ctx);
                setState(() {});
              },
              child: const Text('Post Review'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final approvedApps = EnterpriseP2Engine.approvedMarketplaceApps.where((a) {
      if (_selectedCategory == 'All') return true;
      return a.category == _selectedCategory;
    }).toList();
    final installed = EnterpriseP2Engine.installedAppsForBusiness(
      widget.businessId,
    );
    final monthlyTotalUsd = installed.fold(
      0.0,
      (sum, i) => sum + i.monthlyPriceUsd,
    );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.storefront, color: TmgColors.primaryNavy),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'TMG APP STORE (${widget.businessName})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('App Store Catalog'),
                    selected: _tabIndex == 0,
                    onSelected: (_) => setState(() => _tabIndex = 0),
                  ),
                  ChoiceChip(
                    label: Text('Installed & Billing (${installed.length})'),
                    selected: _tabIndex == 1,
                    onSelected: (_) => setState(() => _tabIndex = 1),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_tabIndex == 0) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: EnterpriseP2Engine.marketplaceCategories
                        .map(
                          (cat) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: Text(
                                cat,
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: _selectedCategory == cat,
                              onSelected: (_) =>
                                  setState(() => _selectedCategory = cat),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 8),
                ...approvedApps.map((app) {
                  final alreadyInstalled = installed.any(
                    (i) => i.appId == app.appId,
                  );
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
                                  '${app.name} (${app.category})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Text(
                                '${app.rating}/5 • ${app.installCount} installs',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: TmgColors.executiveGold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            app.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: TmgColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Publisher: ${app.developerName} • \$${app.monthlyPriceUsd.toStringAsFixed(0)}/month',
                            style: const TextStyle(
                              fontSize: 11,
                              color: TmgColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          alreadyInstalled
                              ? const Chip(
                                  label: Text(
                                    'Installed',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                )
                              : FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: TmgColors.primaryNavy,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    minimumSize: const Size(0, 30),
                                  ),
                                  onPressed: () =>
                                      _promptPermissionConsentAndInstall(app),
                                  icon: const Icon(Icons.download, size: 14),
                                  label: const Text(
                                    'Install',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                ),
                        ],
                      ),
                    ),
                  );
                }),
              ] else ...[
                Card(
                  color: TmgColors.bgLight,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      'Monthly App Subscription Total: \$${monthlyTotalUsd.toStringAsFixed(2)}/month (${installed.length} active integrations)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                if (installed.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No marketplace apps installed yet. Browse App Store Catalog to connect certified tools.',
                      ),
                    ),
                  )
                else
                  ...installed.map(
                    (inst) => Card(
                      child: ListTile(
                        title: Text(
                          '${inst.appName} (\$${inst.monthlyPriceUsd.toStringAsFixed(0)}/mo)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          'Scopes: ${inst.grantedPermissions.join(', ')}\nScoped API Key: ${inst.provisionedApiKeyId}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        isThreeLine: true,
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            TextButton(
                              onPressed: () => _promptReviewDialog(inst),
                              child: const Text(
                                'Review',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                EnterpriseP2Engine.openMarketplaceDispute(
                                  businessId: widget.businessId,
                                  appId: inst.appId,
                                  category: 'Refund Request',
                                  description: 'Requested billing review for ',
                                  actorName: widget.businessName,
                                );
                                TmgMessenger.info(
                                  context,
                                  'Dispute submitted to TMG Admin Dispute Resolution Center.',
                                );
                              },
                              child: const Text(
                                'Dispute',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  EnterpriseP2Engine.uninstallMarketplaceApp(
                                    installId: inst.installId,
                                    actorName: widget.businessName,
                                  );
                                });
                              },
                              child: const Text(
                                'Uninstall',
                                style: TextStyle(
                                  color: TmgColors.statusRed,
                                  fontSize: 11,
                                ),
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
        ),
      ),
    );
  }
}
