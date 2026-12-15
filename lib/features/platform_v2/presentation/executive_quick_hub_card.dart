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

  const ExecutiveQuickHubCard({
    super.key,
    required this.store,
    required this.selectedBranchId,
    required this.onSelectBranch,
    required this.onOpenBranchesTab,
    required this.onCurrencyChanged,
  });

  void _openTalabatBranchSheet(BuildContext context, List<BranchModel> branches) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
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
                  const Text('Choose Active Branch / Location', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: TmgColors.primaryNavy)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 6),
              ListTile(
                leading: const Icon(Icons.hub, color: TmgColors.primaryNavy),
                title: const Text('All Company Branches (Consolidated)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                trailing: Icon(selectedBranchId == 'ALL' ? Icons.check_circle : Icons.radio_button_unchecked, color: selectedBranchId == 'ALL' ? TmgColors.statusGreen : Colors.grey),
                onTap: () {
                  onSelectBranch('ALL');
                  Navigator.pop(ctx);
                },
              ),
              ...branches.map((br) => ListTile(
                    leading: const Icon(Icons.store_mall_directory, color: TmgColors.primaryNavy),
                    title: Text(br.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                    subtitle: Text('Branch ID: ${br.id}', style: const TextStyle(fontSize: 11.5)),
                    trailing: Icon(selectedBranchId == br.id ? Icons.check_circle : Icons.radio_button_unchecked, color: selectedBranchId == br.id ? TmgColors.statusGreen : Colors.grey),
                    onTap: () {
                      onSelectBranch(br.id);
                      Navigator.pop(ctx);
                    },
                  )),
            ],
          ),
        ),
      ),
    );
  }

  void _openShopifyCurrencySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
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
                  const Text('Select Workspace Currency', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: TmgColors.primaryNavy)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: CurrencyService.allCurrencies
                      .map((c) => ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              radius: 15,
                              backgroundColor: Colors.blue.shade50,
                              child: Text(c.symbol, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: TmgColors.primaryNavy)),
                            ),
                            title: Text('${c.code} \u2022 ${c.name}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            trailing: Icon(
                              CurrencyService.currencyCode == c.code ? Icons.check_circle : Icons.radio_button_unchecked,
                              color: CurrencyService.currencyCode == c.code ? TmgColors.statusGreen : Colors.grey,
                            ),
                            onTap: () {
                              CurrencyService.setActiveCompanyCurrency(c.code);
                              TmgPlatformV2Service.instance.activeUser?.currencyCode = c.code;
                              onCurrencyChanged();
                              Navigator.pop(ctx);
                            },
                          ))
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
    final biz = store.activeBusiness;
    final activeBranchName = selectedBranchId == 'ALL'
        ? 'All Branches (${biz.branches.length})'
        : (biz.branches.where((b) => b.id == selectedBranchId).firstOrNull?.name ?? 'Branch');
    final activePlan = TmgPlatformV2Service.instance.activePlan.name.toUpperCase();

    return LayoutBuilder(builder: (context, constraints) { final compact = constraints.maxWidth < 430; return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Talabat Branch Pill + Shopify Currency Pill
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openTalabatBranchSheet(context, biz.branches),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on, size: 16, color: TmgColors.primaryNavy),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(activeBranchName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                      const Icon(Icons.keyboard_arrow_down, size: 18),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _openShopifyCurrencySheet(context),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: TmgColors.primaryNavy,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(CurrencyService.currencyCode, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down, size: 16, color: Colors.amberAccent),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Uber-Style 2x2 Quick Action Grid
        Row(
          children: [
            Expanded(
              child: _QuickTile(
                icon: Icons.point_of_sale,
                title: 'Operations & POS',
                subtitle: 'Sales & Shifts',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BusinessOperationsScreen(store: store, branchId: selectedBranchId == 'ALL' ? (biz.branches.firstOrNull?.id ?? 'MAIN') : selectedBranchId))),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickTile(
                icon: Icons.auto_awesome,
                title: 'AI Doc Studio',
                subtitle: 'Contracts & PDFs',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, title: const Text('TMG AI Studio')),
                      body: TmgAiCenterScreen(store: store),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _QuickTile(
                icon: Icons.account_balance_wallet,
title: 'Plan & Wallet',
subtitle: '$activePlan Tier',
onTap: () => showSubscriptionUpgradeDialog(context: context, currencyCode: CurrencyService.currencyCode),
),
),
const SizedBox(width: 8),
Expanded(
child: _QuickTile(
icon: Icons.groups,
title: 'Branches & Team',
subtitle: '${biz.branches.length} Locations',
onTap: onOpenBranchesTab,
),
),
],
),
const SizedBox(height: 10),
],
); });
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
borderRadius: BorderRadius.circular(14),
onTap: onTap,
child: Container(
padding: const EdgeInsets.all(11),
decoration: BoxDecoration(
color: Colors.white,
borderRadius: BorderRadius.circular(14),
border: Border.all(color: Colors.grey.shade200),
),
child: Row(
children: [
CircleAvatar(
radius: 17,
backgroundColor: Colors.blue.shade50,
child: Icon(icon, size: 18, color: TmgColors.primaryNavy),
),
const SizedBox(width: 8),
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: Colors.black54)),
],
),
),
],
),
),
);
}
}
