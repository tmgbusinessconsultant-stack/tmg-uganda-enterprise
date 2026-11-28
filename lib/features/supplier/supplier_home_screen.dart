import '../../widgets/tmg_ai_copilot_sheet.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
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
              foregroundColor: Colors.white,
              title: const Text('First Login - Set Your Personal PIN'),
              actions: [
                IconButton(
                  tooltip: 'Logout',
                  icon: const Icon(Icons.logout, color: Colors.amberAccent),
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
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: TmgColors.primaryNavy),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'For your account security, you must replace your temporary initial PIN with a personal 6-digit PIN before viewing orders.',
                            style: TextStyle(fontSize: 12.5, color: Colors.black87),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _oldPinCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            obscureText: true,
                            decoration: const InputDecoration(labelText: 'Temporary Initial PIN *', counterText: '', border: OutlineInputBorder()),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _newPinCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            obscureText: true,
                            decoration: const InputDecoration(labelText: 'New 6-Digit PIN *', counterText: '', border: OutlineInputBorder()),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _confirmPinCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            obscureText: true,
                            decoration: const InputDecoration(labelText: 'Confirm New 6-Digit PIN *', counterText: '', border: OutlineInputBorder()),
                          ),
                          if (_pinError != null) ...[
                            const SizedBox(height: 8),
                            Text(_pinError!, style: const TextStyle(color: TmgColors.statusRed, fontWeight: FontWeight.bold, fontSize: 12)),
                          ],
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: TmgColors.executiveGreen, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                            onPressed: () {
                              if (_newPinCtrl.text.trim() != _confirmPinCtrl.text.trim()) {
                                setState(() => _pinError = 'New PIN and Confirm PIN do not match.');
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
        final linkedClients = widget.store.linkedSupplierAccountsForCurrentSupplier();
        final myOrders = widget.store.supplierOrdersForCurrentSupplier(filterBusinessId: _selectedClientBizId);
        final filtered = _statusFilter == 'ALL'
            ? myOrders
            : myOrders.where((o) => o.status == _statusFilter).toList();
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: Colors.white,
            title: Text(
              'SUPPLIER PORTAL \u2022 ${supplier.name} (${supplier.supplierCode})',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            actions: [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.amberAccent, padding: const EdgeInsets.symmetric(horizontal: 8)),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => TmgAiCopilotSheet(store: widget.store),
                ),
                icon: const Icon(Icons.auto_awesome, color: Colors.amberAccent, size: 17),
                label: const Text('Ask AI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
              ),
              IconButton(
                tooltip: 'Logout',
                icon: const Icon(Icons.logout, color: Colors.amberAccent),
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
                                label: Text('All Clients (${linkedClients.length})'),
                                onSelected: (_) => setState(() => _selectedClientBizId = 'ALL'),
                              ),
                            ),
                            for (final cl in linkedClients)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  selected: _selectedClientBizId == cl.businessId,
                                  label: Text(widget.store.clientBusinessNameForId(cl.businessId)),
                                  onSelected: (_) => setState(() => _selectedClientBizId = cl.businessId),
                                ),
                              ),
                          ],
                        ),
                      ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                                selected: _statusFilter == f,
                                label: Text(f == 'ALL' ? 'All (${myOrders.length})' : SupplierOrderStatus.label(f)),
                                onSelected: (_) => setState(() => _statusFilter = f),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(child: Text('No assigned orders in this status.'))
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: filtered.length,
                              itemBuilder: (context, idx) {
                                final o = filtered[idx];
                                return Card(
                                  child: ListTile(
                                    title: Text('${o.id} \u2022 ${o.branchName}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text(
                                      '${SupplierOrderStatus.label(o.status)} \u2022 Needed ${DateFormat('dd MMM').format(o.neededBy)} \u2022 ${o.items.length} item(s)',
                                    ),
                                    trailing: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          CurrencyService.format(o.totalAmount, o.currencyCode),
                                          style: const TextStyle(fontWeight: FontWeight.w900, color: TmgColors.primaryNavy),
                                        ),
                                        const Text('Open ->', style: TextStyle(fontSize: 11, color: TmgColors.executiveGreen)),
                                      ],
                                    ),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => SupplierOrderDetailScreen(store: widget.store, orderId: o.id),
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
                            Text(supplier.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: TmgColors.primaryNavy)),
                            const SizedBox(height: 6),
                            Text('Supplier ID: ${supplier.supplierCode}'),
                            Text('Phone: ${supplier.phone}'),
                            Text('Category: ${supplier.category}'),
                            Text('Account Status: ${supplier.status}'),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusRed, foregroundColor: Colors.white),
                              onPressed: widget.store.logout,
                              icon: const Icon(Icons.logout),
                              label: const Text('LOGOUT'),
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
              NavigationDestination(icon: Icon(Icons.shopping_bag), label: 'My Orders'),
              NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
            ],
          ),
        );
      },
    );
  }
}

