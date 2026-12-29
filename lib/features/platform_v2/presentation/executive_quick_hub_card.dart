import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_service.dart';
import '../../../models/business_model.dart';
import '../../../services/offline/tmg_store.dart';
import '../../ai_center/presentation/tmg_ai_center_screen.dart';
import '../../operations/business_operations_screen.dart';
import '../services/tmg_platform_v2_service.dart';
import 'subscription_upgrade_dialog.dart';

class ExecutiveQuickHubCard extends StatelessWidget {
  final TmgStore store;
  final String selectedBranchId;
  final ValueChanged<String> onSelectBranch;
  final VoidCallback onOpenBranchesTab;
  final VoidCallback onCurrencyChanged;
  final bool showHeader;
  final bool showActions;

  const ExecutiveQuickHubCard({
    super.key,
    required this.store,
    required this.selectedBranchId,
    required this.onSelectBranch,
    required this.onOpenBranchesTab,
    required this.onCurrencyChanged,
    this.showHeader = true,
    this.showActions = true,
  });

  void _openTalabatBranchSheet(
    BuildContext context,
    List<BranchModel> branches,
  ) {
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
                    'Choose Active Branch / Location',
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
              const SizedBox(height: 6),
              ListTile(
                leading: const Icon(Icons.hub, color: TmgColors.primaryNavy),
                title: const Text(
                  'All Company Branches (Consolidated)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                trailing: Icon(
                  selectedBranchId == 'ALL'
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: selectedBranchId == 'ALL'
                      ? TmgColors.statusGreen
                      : TmgColors.textMuted,
                ),
                onTap: () {
                  onSelectBranch('ALL');
                  Navigator.pop(ctx);
                },
              ),
              ...branches.map(
                (br) => ListTile(
                  leading: const Icon(
                    Icons.store_mall_directory,
                    color: TmgColors.primaryNavy,
                  ),
                  title: Text(
                    br.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    'Branch ID: ${br.id}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Icon(
                    selectedBranchId == br.id
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: selectedBranchId == br.id
                        ? TmgColors.statusGreen
                        : TmgColors.textMuted,
                  ),
                  onTap: () {
                    onSelectBranch(br.id);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void openCurrencySheet(BuildContext context, VoidCallback onChanged) {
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
                    'Select Workspace Currency',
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
              const SizedBox(height: 6),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: CurrencyService.allCurrencies
                      .map(
                        (c) => ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 15,
                            backgroundColor: TmgColors.infoSurface,
                            child: Text(
                              c.symbol,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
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
                            TmgPlatformV2Service
                                    .instance
                                    .activeUser
                                    ?.currencyCode =
                                c.code;
                            onChanged();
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

  List<Widget> _tiles(
    BuildContext context,
    BusinessModel biz,
    String activePlan,
  ) => [
    _QuickTile(
      icon: Icons.point_of_sale,
      title: 'Operations & POS',
      subtitle: 'Sales & Shifts',
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BusinessOperationsScreen(
            store: store,
            branchId: selectedBranchId == 'ALL'
                ? (biz.branches.firstOrNull?.id ?? 'MAIN')
                : selectedBranchId,
          ),
        ),
      ),
    ),
    _QuickTile(
      icon: Icons.auto_awesome,
      title: 'AI Doc Studio',
      subtitle: 'Contracts & PDFs',
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: TmgColors.onBrand,
              title: const Text('TMG AI Studio'),
            ),
            body: TmgAiCenterScreen(store: store),
          ),
        ),
      ),
    ),
    _QuickTile(
      icon: Icons.account_balance_wallet,
      title: 'Plan & Wallet',
      subtitle: '$activePlan Tier',
      onTap: () => showSubscriptionUpgradeDialog(
        context: context,
        currencyCode: CurrencyService.currencyCode,
      ),
    ),
    _QuickTile(
      icon: Icons.groups,
      title: 'Branches & Team',
      subtitle: '${biz.branches.length} Locations',
      onTap: onOpenBranchesTab,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final biz = store.activeBusiness;
    final activeBranchName = selectedBranchId == 'ALL'
        ? 'All Branches (${biz.branches.length})'
        : (biz.branches
                  .where((b) => b.id == selectedBranchId)
                  .firstOrNull
                  ?.name ??
              'Branch');
    final activePlan = TmgPlatformV2Service.instance.activePlan.name
        .toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          // Top Talabat Branch Pill + Shopify Currency Pill
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _openTalabatBranchSheet(context, biz.branches),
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
                          Icons.location_on,
                          size: 16,
                          color: TmgColors.primaryNavy,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            activeBranchName,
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
                onTap: () => openCurrencySheet(context, onCurrencyChanged),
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
        ],
        if (showActions) ...[
          LayoutBuilder(
            builder: (context, c) {
              final tiles = _tiles(context, biz, activePlan);
              Widget row(List<Widget> t) => Row(
                children: [
                  for (int i = 0; i < t.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: t[i]),
                  ],
                ],
              );
              if (c.maxWidth >= 840) return row(tiles);
              return Column(
                children: [
                  row(tiles.sublist(0, 2)),
                  const SizedBox(height: 8),
                  row(tiles.sublist(2)),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _QuickTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _QuickTile({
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
