// F9 family: docs/families/F9.md
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/analytics/multi_branch_command_engine.dart';
import '../../services/offline/tmg_store.dart';
import 'bos_enterprise_workspace_screen.dart';
import '../../widgets/tmg_messenger.dart';

class MultiBranchCommandCenterScreen extends StatefulWidget {
  final TmgStore store;
  const MultiBranchCommandCenterScreen({super.key, required this.store});
  @override
  State<MultiBranchCommandCenterScreen> createState() =>
      _MultiBranchCommandCenterScreenState();
}

class _MultiBranchCommandCenterScreenState
    extends State<MultiBranchCommandCenterScreen> {
  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final matrix = MultiBranchCommandEngine.buildBranchMatrix(widget.store);
    final transfers = MultiBranchCommandEngine.transfersForBusiness(biz.id);
    final totalSales = matrix.fold<double>(0, (sum, m) => sum + m.totalSales);
    final totalProfit = matrix.fold<double>(0, (sum, m) => sum + m.netProfit);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Multi-Branch Command Center',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (biz.branches.length >= 2)
            IconButton(
              tooltip: 'Transfer Stock Between Branches',
              icon: const Icon(Icons.swap_horiz),
              onPressed: _showStockTransferDialog,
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
                  Text(
                    'ENTERPRISE NETWORK (${biz.branches.length} BRANCHES)',
                    style: const TextStyle(
                      color: TmgColors.onBrandMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Consolidated Sales: ${widget.store.formatMoney(totalSales)} • Net Profit: ${widget.store.formatMoney(totalProfit)}',
                    style: const TextStyle(
                      color: TmgColors.onBrand,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.statusGreen,
                      foregroundColor: TmgColors.onBrand,
                    ),
                    onPressed: biz.branches.length >= 2
                        ? _showStockTransferDialog
                        : () {
                            TmgMessenger.info(
                              context,
                              'Add at least 2 branches in Branches & Team to transfer stock.',
                            );
                          },
                    icon: const Icon(Icons.swap_horiz, size: 16),
                    label: const Text(
                      'Inter-Branch Stock Transfer',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'BRANCH HEALTH MATRIX & LEADERBOARD',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ...List.generate(matrix.length, (index) {
            final m = matrix[index];
            final badgeColor = m.healthScore >= 85
                ? TmgColors.statusGreen
                : m.healthScore >= 65
                ? TmgColors.warning
                : TmgColors.statusRed;
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => BosEnterpriseWorkspaceScreen(
                      store: widget.store,
                      branchId: m.branchId,
                    ),
                  ),
                ).then((_) => setState(() {})),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '#${index + 1} ${m.branchName}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Score ${m.healthScore}/100',
                              style: const TextStyle(
                                color: TmgColors.onBrand,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Sales: ${widget.store.formatMoney(m.totalSales)} • Net Profit: ${widget.store.formatMoney(m.netProfit)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Low Stock: ${m.lowStockCount} • Open POs: ${m.openPoCount} • Asset Issues: ${m.assetIssuesCount} • Leads: ${m.openLeadsCount} • Approvals: ${m.pendingApprovalsCount}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          Text(
            'RECENT INTER-BRANCH TRANSFERS (${transfers.length})',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          if (transfers.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'No inter-branch stock transfers recorded yet.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            )
          else
            ...transfers
                .take(15)
                .map(
                  (t) => Card(
                    child: ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.local_shipping,
                        color: TmgColors.primaryNavy,
                      ),
                      title: Text(
                        '${t.quantity} x ${t.itemName} (${t.id})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        '${t.fromBranchName} -> ${t.toBranchName} • ${DateFormat('dd MMM, HH:mm').format(t.transferredAt)} by ${t.transferredBy}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  void _showStockTransferDialog() {
    final biz = widget.store.activeBusiness;
    if (biz.branches.length < 2) return;
    String fromId = biz.branches.first.id;
    String toId = biz.branches[1].id;
    final qtyCtrl = TextEditingController(text: '5');
    String? selectedItemId;
    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final sourceItems = widget.store.allCatalogItems
              .where((i) => i.businessId == biz.id && i.branchId == fromId)
              .toList();
          if (sourceItems.isNotEmpty &&
              (selectedItemId == null ||
                  !sourceItems.any((i) => i.id == selectedItemId))) {
            selectedItemId = sourceItems.first.id;
          }
          return AlertDialog(
            title: const Text(
              'Inter-Branch Stock Transfer',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: fromId,
                    decoration: const InputDecoration(
                      labelText: 'From Source Branch',
                    ),
                    items: biz.branches
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(b.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setModalState(() {
                        fromId = v;
                        selectedItemId = null;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: toId,
                    decoration: const InputDecoration(
                      labelText: 'To Destination Branch',
                    ),
                    items: biz.branches
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(b.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => toId = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  if (sourceItems.isEmpty)
                    const Text(
                      'No catalog items in selected source branch.',
                      style: TextStyle(fontSize: 12, color: TmgColors.negative),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: selectedItemId,
                      decoration: const InputDecoration(labelText: 'Item'),
                      items: sourceItems
                          .map(
                            (i) => DropdownMenuItem(
                              value: i.id,
                              child: Text('${i.name} (Avail: ${i.stockQty})'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => selectedItemId = v);
                      },
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Transfer Quantity',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dCtx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: selectedItemId == null
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final nav = Navigator.of(dCtx);
                        final err =
                            await MultiBranchCommandEngine.transferStockBetweenBranches(
                              store: widget.store,
                              fromBranchId: fromId,
                              toBranchId: toId,
                              sourceItemId: selectedItemId!,
                              quantity: int.tryParse(qtyCtrl.text) ?? 0,
                            );
                        nav.pop();
                        if (err != null) {
                          messenger.showSnackBar(SnackBar(content: Text(err)));
                        } else {
                          messenger.showSnackBar(
                            const SnackBar(
                              backgroundColor: TmgColors.statusGreen,
                              content: Text(
                                'Inter-branch stock transfer completed & logged!',
                              ),
                            ),
                          );
                          if (mounted) setState(() {});
                        }
                      },
                child: const Text('Transfer Stock'),
              ),
            ],
          );
        },
      ),
    );
  }
}
