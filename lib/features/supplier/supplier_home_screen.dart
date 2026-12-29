// F2 family: docs/families/F2.md
import 'package:share_plus/share_plus.dart';

import '../../widgets/tmg_ai_copilot_sheet.dart';

import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_service.dart';
import '../../models/supplier_order.dart';
import '../../services/offline/tmg_store.dart';
import 'supplier_order_detail_screen.dart';

class SupplierHomeScreen extends StatefulWidget {
  final TmgStore store;
  const SupplierHomeScreen({super.key, required this.store});
  @override
  State<SupplierHomeScreen> createState() => _SupplierHomeScreenState();
}

class _SupplierHomeScreenState extends State<SupplierHomeScreen> {
  int _tab = 0; // 0 = My Orders, 1 = Profile
  String _statusFilter = 'ALL';
  String _selectedClientBizId = 'ALL';
  final _oldPinCtrl = TextEditingController();
  final _newPinCtrl = TextEditingController();
  final _confirmPinCtrl = TextEditingController();
  String? _pinError;

  @override
  void dispose() {
    _oldPinCtrl.dispose();
    _newPinCtrl.dispose();
    _confirmPinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final supplier = widget.store.currentSupplier;
        if (supplier == null) {
          return Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: widget.store.logout,
                child: const Text('Session expired - Sign In Again'),
              ),
            ),
          );
        }
        // First-Login Forced PIN Change Gate
        if (supplier.mustChangePin) {
          return Scaffold(
            appBar: AppBar(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: TmgColors.onBrand,
              title: const Text('First Login - Set Your Personal PIN'),
              actions: [
                IconButton(
                  tooltip: 'Logout',
                  icon: const Icon(
                    Icons.logout,
                    color: TmgColors.executiveGold,
                  ),
                  onPressed: widget.store.logout,
                ),
              ],
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Welcome, ${supplier.name} (${supplier.supplierCode})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'For your account security, you must replace your temporary initial PIN with a personal 6-digit PIN before viewing orders.',
                            style: TextStyle(
                              fontSize: 13,
                              color: TmgColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _oldPinCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Temporary Initial PIN *',
                              counterText: '',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _newPinCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'New 6-Digit PIN *',
                              counterText: '',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _confirmPinCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Confirm New 6-Digit PIN *',
                              counterText: '',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          if (_pinError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _pinError!,
                              style: const TextStyle(
                                color: TmgColors.statusRed,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.executiveGreen,
                              foregroundColor: TmgColors.onBrand,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: () {
                              if (_newPinCtrl.text.trim() !=
                                  _confirmPinCtrl.text.trim()) {
                                setState(
                                  () => _pinError =
                                      'New PIN and Confirm PIN do not match.',
                                );
                                return;
                              }
                              final err = widget.store.changeCurrentSupplierPin(
                                currentPlainPin: _oldPinCtrl.text,
                                newPlainPin: _newPinCtrl.text,
                              );
                              if (err != null) {
                                setState(() => _pinError = err);
                                return;
                              }
                              setState(() => _pinError = null);
                            },
                            icon: const Icon(Icons.lock_reset),
                            label: const Text('SAVE NEW PIN & OPEN ORDERS'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        final linkedClients = widget.store
            .linkedSupplierAccountsForCurrentSupplier();
        final myOrders = widget.store.supplierOrdersForCurrentSupplier(
          filterBusinessId: _selectedClientBizId,
        );
        final filtered = _statusFilter == 'ALL'
            ? myOrders
            : myOrders.where((o) => o.status == _statusFilter).toList();
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: Text(
              'SUPPLIER PORTAL \u2022 ${supplier.name} (${supplier.supplierCode})',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            actions: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: TmgColors.executiveGold,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => TmgAiCopilotSheet(store: widget.store),
                ),
                icon: const Icon(
                  Icons.auto_awesome,
                  color: TmgColors.executiveGold,
                  size: 16,
                ),
                label: const Text(
                  'Ask AI',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
                ),
              ),
              IconButton(
                tooltip: 'Logout',
                icon: const Icon(Icons.logout, color: TmgColors.executiveGold),
                onPressed: widget.store.logout,
              ),
            ],
          ),
          body: _tab == 0
              ? Column(
                  children: [
                    if (linkedClients.length > 1)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                        child: Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                selected: _selectedClientBizId == 'ALL',
                                label: Text(
                                  'All Clients (${linkedClients.length})',
                                ),
                                onSelected: (_) => setState(
                                  () => _selectedClientBizId = 'ALL',
                                ),
                              ),
                            ),
                            for (final cl in linkedClients)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  selected:
                                      _selectedClientBizId == cl.businessId,
                                  label: Text(
                                    widget.store.clientBusinessNameForId(
                                      cl.businessId,
                                    ),
                                  ),
                                  onSelected: (_) => setState(
                                    () => _selectedClientBizId = cl.businessId,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          for (final f in [
                            'ALL',
                            SupplierOrderStatus.pending,
                            SupplierOrderStatus.accepted,
                            SupplierOrderStatus.preparing,
                            SupplierOrderStatus.onTheWay,
                            SupplierOrderStatus.delivered,
                            SupplierOrderStatus.cancelled,
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                selectedColor: TmgColors.primaryNavy,
                                selected: _statusFilter == f,
                                label: Text(
                                  f == 'ALL'
                                      ? 'All (${myOrders.length})'
                                      : SupplierOrderStatus.label(f),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _statusFilter == f
                                        ? TmgColors.onBrand
                                        : TmgColors.primaryNavy,
                                  ),
                                ),
                                onSelected: (_) =>
                                    setState(() => _statusFilter = f),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Builder(
                      builder: (ctx) {
                        final deliveredTotal = myOrders
                            .where(
                              (o) => o.status == SupplierOrderStatus.delivered,
                            )
                            .fold<double>(0.0, (s, o) => s + o.totalAmount);
                        final pipelineTotal = myOrders
                            .where(
                              (o) =>
                                  o.status != SupplierOrderStatus.delivered &&
                                  o.status != SupplierOrderStatus.cancelled,
                            )
                            .fold<double>(0.0, (s, o) => s + o.totalAmount);
                        final nonCancelled = myOrders
                            .where(
                              (o) => o.status != SupplierOrderStatus.cancelled,
                            )
                            .length;
                        final deliveredCount = myOrders
                            .where(
                              (o) => o.status == SupplierOrderStatus.delivered,
                            )
                            .length;
                        final slaPct = nonCancelled == 0
                            ? 100
                            : ((deliveredCount / nonCancelled) * 100).round();
                        final dispCurrency = myOrders.isNotEmpty
                            ? myOrders.first.currencyCode
                            : widget.store.currencyCode;

                        Widget kpiPill(String label, String val, Color accent) {
                          return Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: TmgColors.onBrand,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: TmgColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    val,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  kpiPill(
                                    'DELIVERED',
                                    CurrencyService.format(
                                      deliveredTotal,
                                      dispCurrency,
                                    ),
                                    TmgColors.statusGreen,
                                  ),
                                  const SizedBox(width: 6),
                                  kpiPill(
                                    'ACTIVE POs',
                                    CurrencyService.format(
                                      pipelineTotal,
                                      dispCurrency,
                                    ),
                                    TmgColors.primaryNavy,
                                  ),
                                  const SizedBox(width: 6),
                                  kpiPill(
                                    'FULFILL SLA',
                                    '$slaPct% ($deliveredCount/$nonCancelled)',
                                    TmgColors.executiveGreen,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: (slaPct / 100.0).clamp(0.05, 1.0),
                                  minHeight: 5,
                                  backgroundColor: TmgColors.border,
                                  color: TmgColors.positive,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text('No assigned orders in this status.'),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: filtered.length,
                              itemBuilder: (context, idx) {
                                final o = filtered[idx];
                                return Card(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            SupplierOrderDetailScreen(
                                              store: widget.store,
                                              orderId: o.id,
                                            ),
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${o.id} \u2022 ${o.branchName}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  '${SupplierOrderStatus.label(o.status)} \u2022 Needed ${DateFormat('dd MMM').format(o.neededBy)} \u2022 ${o.items.length} item(s)',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        TmgColors.textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                CurrencyService.format(
                                                  o.totalAmount,
                                                  o.currencyCode,
                                                ),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  color: TmgColors.primaryNavy,
                                                  fontSize: 13,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              const Text(
                                                'Open ->',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      TmgColors.executiveGreen,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              supplier.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 20,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text('Supplier ID: ${supplier.supplierCode}'),
                            Text('Phone: ${supplier.phone}'),
                            Text('Category: ${supplier.category}'),
                            Text('Account Status: ${supplier.status}'),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.primaryNavy,
                                    foregroundColor: TmgColors.onBrand,
                                  ),
                                  onPressed: () {
                                    final delivered = myOrders
                                        .where(
                                          (o) =>
                                              o.status ==
                                              SupplierOrderStatus.delivered,
                                        )
                                        .fold(0.0, (s, o) => s + o.totalAmount);
                                    final active = myOrders
                                        .where(
                                          (o) =>
                                              o.status !=
                                                  SupplierOrderStatus
                                                      .delivered &&
                                              o.status !=
                                                  SupplierOrderStatus.cancelled,
                                        )
                                        .fold(0.0, (s, o) => s + o.totalAmount);
                                    final code = myOrders.isNotEmpty
                                        ? myOrders.first.currencyCode
                                        : widget.store.currencyCode;
                                    final report =
                                        'TMG SUPPLIER B2B STATEMENT\n'
                                        'Supplier: ${supplier.name} (${supplier.supplierCode})\n'
                                        'Linked Clients: ${linkedClients.length}\n'
                                        'Total Orders: ${myOrders.length}\n'
                                        'Delivered Value: ${CurrencyService.format(delivered, code)}\n'
                                        'Active PO Pipeline: ${CurrencyService.format(active, code)}';
                                    SharePlus.instance.share(
                                      ShareParams(text: report),
                                    );
                                  },
                                  icon: const Icon(Icons.share, size: 16),
                                  label: const Text('SHARE STATEMENT'),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.statusRed,
                                    foregroundColor: TmgColors.onBrand,
                                  ),
                                  onPressed: widget.store.logout,
                                  icon: const Icon(Icons.logout, size: 16),
                                  label: const Text('LOGOUT'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (idx) => setState(() => _tab = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.shopping_bag),
                label: 'My Orders',
              ),
              NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
            ],
          ),
        );
      },
    );
  }
}
