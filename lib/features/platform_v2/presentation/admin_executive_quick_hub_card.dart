import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_service.dart';
import '../services/subscription_payment_service.dart';
import '../services/tmg_platform_v2_service.dart';

class AdminExecutiveQuickHubCard extends StatelessWidget {
  final int totalClients;
  final int pendingMoMoCount;
  final String activeFilter;
  final ValueChanged<String> onSelectFilter;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onCurrencyChanged;

  const AdminExecutiveQuickHubCard({
    super.key,
    required this.totalClients,
    required this.pendingMoMoCount,
    required this.activeFilter,
    required this.onSelectFilter,
    required this.onSelectTab,
    required this.onCurrencyChanged,
  });

  void _openFleetFilterSheet(BuildContext context) {
    const options = <Map<String, String>>[
      {
        'code': 'ALL',
        'label': 'All Registered Workspaces',
        'sub': 'Show complete global client fleet',
      },
      {
        'code': 'PAID',
        'label': 'Active & Paid Accounts',
        'sub': 'Zero overdue balance',
      },
      {
        'code': 'DUE',
        'label': 'Balance Due / Renewal',
        'sub': 'Accounts with pending subscription balance',
      },
      {
        'code': 'BLOCKED',
        'label': 'Suspended / Locked Accounts',
        'sub': 'Accounts under billing or security lock',
      },
    ];
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Filter Client Fleet',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              ...options.map((opt) {
                final selected = activeFilter == opt['code'];
                return ListTile(
                  title: Text(
                    opt['label']!,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    opt['sub']!,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Icon(
                    selected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: selected
                        ? TmgColors.statusGreen
                        : TmgColors.textMuted,
                  ),
                  onTap: () {
                    onSelectFilter(opt['code']!);
                    onSelectTab(0);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _openCurrencySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Admin Reporting Currency',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: CurrencyService.allCurrencies
                      .map(
                        (c) => ListTile(
                          dense: true,
                          title: Text(
                            '${c.code} \u2022 ${c.name}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          trailing: Icon(
                            CurrencyService.currencyCode == c.code
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            color: CurrencyService.currencyCode == c.code
                                ? TmgColors.statusGreen
                                : TmgColors.textMuted,
                          ),
                          onTap: () {
                            CurrencyService.setActiveCompanyCurrency(c.code);
                            onCurrencyChanged();
                            Navigator.pop(ctx);
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingSubs =
        SubscriptionPaymentService.instance.pendingIntents.length;
    final totalUsers = TmgPlatformV2Service.instance.allUsers.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openFleetFilterSheet(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: TmgColors.onBrand,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: TmgColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.filter_list,
                        size: 16,
                        color: TmgColors.primaryNavy,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Fleet Filter: $activeFilter ($totalClients)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down, size: 20),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _openCurrencySheet(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: TmgColors.primaryNavy,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      CurrencyService.currencyCode,
                      style: const TextStyle(
                        color: TmgColors.onBrand,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.keyboard_arrow_down,
                      size: 16,
                      color: TmgColors.executiveGold,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _AdminTile(
                icon: Icons.storefront,
                title: 'Client Fleet',
                subtitle: '$totalClients Businesses',
                onTap: () => onSelectTab(0),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _AdminTile(
                icon: Icons.tune,
                title: 'Plans & Queue',
                subtitle: '$pendingSubs Pending \u2022 $totalUsers Users',
                onTap: () => onSelectTab(5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _AdminTile(
                icon: Icons.payments,
                title: 'Billing & AI',
                subtitle: '$pendingMoMoCount Awaiting Verify',
                onTap: () => onSelectTab(1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _AdminTile(
                icon: Icons.shield_outlined,
                title: 'Audit & Health',
                subtitle: 'System Telemetry',
                onTap: () => onSelectTab(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}

class _AdminTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _AdminTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: TmgColors.onBrand,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: TmgColors.border),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: TmgColors.infoSurface,
              child: Icon(icon, size: 20, color: TmgColors.primaryNavy),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
