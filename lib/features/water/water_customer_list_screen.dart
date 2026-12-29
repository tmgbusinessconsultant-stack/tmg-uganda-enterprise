// F2 family: docs/families/F2.md
import '../../core/constants/bos_architecture.dart';
import 'water_meter_scanner_screen.dart';
import 'water_collector_sheet_screen.dart';
import 'water_repair_tickets_screen.dart';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/water_customer_model.dart';
import '../../services/offline/tmg_store.dart';
import 'water_customer_details_screen.dart';
import 'water_customer_registration_screen.dart';

class WaterCustomerListScreen extends StatefulWidget {
  final TmgStore store;
  final String? defaultBranchId;
  const WaterCustomerListScreen({
    super.key,
    required this.store,
    this.defaultBranchId,
  });
  @override
  State<WaterCustomerListScreen> createState() =>
      _WaterCustomerListScreenState();
}

class _WaterCustomerListScreenState extends State<WaterCustomerListScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  WaterCustomerStatus? _statusFilter;
  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!BosGovernanceGuard.isModuleAllowed(
      widget.store.activeBusiness.businessType,
      'water',
    )) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: TmgColors.primaryNavy,
          foregroundColor: TmgColors.onBrand,
          title: const Text('Sector Module Restricted'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Water Utility Provider tools are only available for registered Water Utility companies. To record your business water or electricity bills, use Expenses -> Utilities.',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final customers = widget.store.waterCustomersForActiveCompany(
          search: _searchQuery,
          status: _statusFilter,
        );
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: Text(
              'Water Customers (${customers.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            actions: [
              IconButton(
                tooltip: 'Bulk / Produced Volume (NRW)',
                icon: const Icon(Icons.water_drop),
                onPressed: () {
                  final zone = TextEditingController();
                  final period = TextEditingController();
                  final vol = TextEditingController();
                  showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Bulk meter reading'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            controller: zone,
                            decoration: const InputDecoration(
                              labelText: 'Zone',
                            ),
                          ),
                          TextField(
                            controller: period,
                            decoration: const InputDecoration(
                              labelText: 'Period e.g. 2026-12',
                            ),
                          ),
                          TextField(
                            controller: vol,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Produced volume m3',
                            ),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            final err = widget.store.addWaterBulkReading(
                              zone: zone.text,
                              periodLabel: period.text,
                              volumeM3: double.tryParse(vol.text) ?? 0,
                            );
                            if (err != null) {
                              ScaffoldMessenger.of(ctx)
                                  .showSnackBar(SnackBar(content: Text(err)));
                              return;
                            }
                            Navigator.pop(ctx);
                          },
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: 'Scan Meter QR / Barcode',
                icon: const Icon(Icons.qr_code_scanner),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        WaterMeterScannerScreen(store: widget.store),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Complaints & Field Repairs',
                icon: const Icon(Icons.build),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        WaterRepairTicketsScreen(store: widget.store),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Collector Route Sheet',
                icon: const Icon(Icons.payments),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        WaterCollectorSheetScreen(store: widget.store),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Load / Refresh Demo for Current Currency',
                icon: const Icon(Icons.auto_awesome),
                onPressed: () =>
                    widget.store.seedWaterDemoSample(forceRefresh: true),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: TmgColors.executiveGreen,
            foregroundColor: TmgColors.onBrand,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WaterCustomerRegistrationScreen(
                  store: widget.store,
                  defaultBranchId: widget.defaultBranchId,
                ),
              ),
            ),
            icon: const Icon(Icons.person_add),
            label: const Text('Register Customer'),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText:
                        'Search by Name, Meter #, WAT-ID, Phone or Zone...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: _statusFilter == null,
                        label: const Text('All'),
                        onSelected: (_) => setState(() => _statusFilter = null),
                      ),
                    ),
                    for (final st in WaterCustomerStatus.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          selected: _statusFilter == st,
                          label: Text(st.label),
                          onSelected: (_) => setState(() => _statusFilter = st),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: customers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('No water customers registered yet.'),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () =>
                                  widget.store.seedWaterDemoSample(),
                              icon: const Icon(Icons.auto_awesome),
                              label: const Text(
                                'Load Water Utility Demo Sample',
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
                        itemCount: customers.length,
                        itemBuilder: (context, idx) {
                          final c = customers[idx];
                          return Card(
                            child: ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: TmgColors.primaryNavy,
                                foregroundColor: TmgColors.onBrand,
                                child: Icon(Icons.water_drop, size: 20),
                              ),
                              title: Text(
                                '${c.fullName} (${c.customerCode})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                'Meter: ${c.meterNumber} - ${c.zoneName}\n${c.phone}',
                              ),
                              isThreeLine: true,
                              trailing: Chip(
                                label: Text(
                                  c.status.label,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => WaterCustomerDetailsScreen(
                                    store: widget.store,
                                    customerId: c.id,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
