import 'water_meter_scanner_screen.dart';
import 'water_collector_sheet_screen.dart';
import 'water_repair_tickets_screen.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../models/water_customer_model.dart';
import '../../services/offline/tmg_store.dart';
import 'water_customer_details_screen.dart';
import 'water_customer_registration_screen.dart';

class WaterCustomerListScreen extends StatefulWidget {
  final TmgStore store;
  final String? defaultBranchId;
  const WaterCustomerListScreen({super.key, required this.store, this.defaultBranchId});
  @override
  State<WaterCustomerListScreen> createState() => _WaterCustomerListScreenState();
}

class _WaterCustomerListScreenState extends State<WaterCustomerListScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  WaterCustomerStatus? _statusFilter;
  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final customers = widget.store.waterCustomersForActiveCompany(search: _searchQuery, status: _statusFilter);
        return Scaffold(
          appBar: AppBar(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, title: Text('Water Customers (${customers.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)), actions: [IconButton(tooltip: 'Scan Meter QR / Barcode', icon: const Icon(Icons.qr_code_scanner), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WaterMeterScannerScreen(store: widget.store)))), IconButton(tooltip: 'Complaints & Field Repairs', icon: const Icon(Icons.build), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WaterRepairTicketsScreen(store: widget.store)))), IconButton(tooltip: 'Collector Route Sheet', icon: const Icon(Icons.payments), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WaterCollectorSheetScreen(store: widget.store)))), IconButton(tooltip: 'Load / Refresh Demo for Current Currency', icon: const Icon(Icons.auto_awesome), onPressed: () => widget.store.seedWaterDemoSample(forceRefresh: true))]),
          floatingActionButton: FloatingActionButton.extended(backgroundColor: TmgColors.executiveGreen, foregroundColor: Colors.white, onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WaterCustomerRegistrationScreen(store: widget.store, defaultBranchId: widget.defaultBranchId))), icon: const Icon(Icons.person_add), label: const Text('Register Customer')),
          body: Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 6), child: TextField(controller: _searchCtrl, onChanged: (v) => setState(() => _searchQuery = v), decoration: InputDecoration(hintText: 'Search by Name, Meter #, WAT-ID, Phone or Zone...', prefixIcon: const Icon(Icons.search), suffixIcon: _searchQuery.isNotEmpty ? IconButton(icon: const Icon(Icons.clear), onPressed: () { _searchCtrl.clear(); setState(() => _searchQuery = ''); }) : null, border: const OutlineInputBorder(), isDense: true))),
            SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: Row(children: [
              Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(selected: _statusFilter == null, label: const Text('All'), onSelected: (_) => setState(() => _statusFilter = null))),
              for (final st in WaterCustomerStatus.values) Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(selected: _statusFilter == st, label: Text(st.label), onSelected: (_) => setState(() => _statusFilter = st))),
            ])),
            Expanded(child: customers.isEmpty ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('No water customers registered yet.'), const SizedBox(height: 12), ElevatedButton.icon(onPressed: () => widget.store.seedWaterDemoSample(), icon: const Icon(Icons.auto_awesome), label: const Text('Load Water Utility Demo Sample'))])) : ListView.builder(padding: const EdgeInsets.fromLTRB(12, 4, 12, 84), itemCount: customers.length, itemBuilder: (context, idx) {
              final c = customers[idx];
              return Card(child: ListTile(leading: const CircleAvatar(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, child: Icon(Icons.water_drop, size: 18)), title: Text('${c.fullName} (${c.customerCode})', style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Meter: ${c.meterNumber} - ${c.zoneName}\n${c.phone}'), isThreeLine: true, trailing: Chip(label: Text(c.status.label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WaterCustomerDetailsScreen(store: widget.store, customerId: c.id)))));
            })),
          ]),
        );
      },
    );
  }
}

