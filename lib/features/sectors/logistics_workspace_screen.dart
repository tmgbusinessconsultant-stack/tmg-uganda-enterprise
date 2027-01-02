import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/v4_sectors_model.dart';
import '../../services/offline/tmg_store.dart';

class LogisticsWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  const LogisticsWorkspaceScreen({super.key, required this.store});
  @override
  State<LogisticsWorkspaceScreen> createState() => _State();
}

class _State extends State<LogisticsWorkspaceScreen> {
  int _tab = 0;
  TmgStore get store => widget.store;

  void _msg(String? err, String ok) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? ok),
        backgroundColor: err == null
            ? TmgColors.statusGreen
            : TmgColors.statusRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final active = store.trips.where((t) => t.isActive).length;
        final billed = store.trips.fold(0.0, (a, t) => a + t.freightCharge);
        final unpaid = store.trips.fold(0.0, (a, t) => a + t.balance);
        final profit = store.trips.fold(0.0, (a, t) => a + t.profit);
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: const Text(
              'Logistics',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            onPressed: _tab == 1 ? _addVehicle : _addTrip,
            icon: const Icon(Icons.add),
            label: Text(_tab == 1 ? 'Add Vehicle' : 'New Trip'),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _kpi('Active trips', '$active'),
                    _kpi('Freight', store.formatMoney(billed)),
                    _kpi('Unpaid', store.formatMoney(unpaid)),
                    if (store.isOwnerRole)
                      _kpi('Profit', store.formatMoney(profit)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Trips')),
                    ButtonSegment(value: 1, label: Text('Vehicles')),
                    ButtonSegment(value: 2, label: Text('Summary')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 0
                    ? _trips()
                    : _tab == 1
                    ? _vehicles()
                    : _summary(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _kpi(String label, String value) => Expanded(
    child: Card(
      color: TmgColors.activeSurface,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: TmgColors.primaryNavy,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: TmgColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  String _statusLabel(String s) =>
      s == 'in_transit' ? 'IN TRANSIT' : s.toUpperCase();

  Widget _trips() {
    final list = store.trips;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No trips yet.\nTap New Trip to book the first load.',
          textAlign: TextAlign.center,
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final t = list[i];
        return Card(
          child: ListTile(
            leading: Icon(
              Icons.local_shipping,
              color: t.isActive ? TmgColors.accentGold : TmgColors.statusGreen,
            ),
            title: Text(
              '${t.fromPlace} to ${t.toPlace}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${t.plate.isEmpty ? 'No vehicle' : t.plate}'
              ' - ${_statusLabel(t.status)}'
              '${t.cargo.isEmpty ? '' : '\n${t.cargo}'}'
              '${t.clientName.isEmpty ? '' : '\n${t.clientName} ${t.clientPhone}'}',
            ),
            isThreeLine: true,
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  store.formatMoney(t.freightCharge),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  t.balance > 0
                      ? 'bal ${store.formatMoney(t.balance)}'
                      : 'PAID',
                  style: TextStyle(
                    fontSize: 11,
                    color: t.balance > 0
                        ? TmgColors.statusRed
                        : TmgColors.statusGreen,
                  ),
                ),
              ],
            ),
            onTap: () => _tripDetail(t),
          ),
        );
      },
    );
  }

  Widget _vehicles() {
    final list = store.fleetVehicles;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No vehicles yet. Tap Add Vehicle.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final v = list[i];
        final vTrips = store.trips.where((t) => t.vehicleId == v.id).toList();
        final vProfit = vTrips.fold(0.0, (a, t) => a + t.profit);
        return Card(
          child: ListTile(
            leading: const Icon(
              Icons.directions_car,
              color: TmgColors.primaryNavy,
            ),
            title: Text(
              '${v.plate} - ${v.vehicleType}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${v.driverName} ${v.driverPhone}'
              '\n${vTrips.length} trips',
            ),
            isThreeLine: true,
            trailing: store.isOwnerRole
                ? Text(
                    store.formatMoney(vProfit),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  )
                : null,
          ),
        );
      },
    );
  }

  Widget _summary() {
    final delivered = store.trips.where((t) => !t.isActive).length;
    final fuel = store.trips.fold(0.0, (a, t) => a + t.fuelCost);
    final collected = store.trips.fold(0.0, (a, t) => a + t.amountPaid);
    final rows = <String, String>{
      'Total trips': '${store.trips.length}',
      'Delivered': '$delivered',
      'Collected': store.formatMoney(collected),
      if (store.isOwnerRole) 'Fuel cost': store.formatMoney(fuel),
      'Vehicles': '${store.fleetVehicles.length}',
    };
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final e in rows.entries)
          Card(
            child: ListTile(
              title: Text(e.key),
              trailing: Text(
                e.value,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
      ],
    );
  }

  TextField _field(
    TextEditingController c,
    String label, {
    bool number = false,
  }) => TextField(
    controller: c,
    keyboardType: number ? TextInputType.number : TextInputType.text,
    decoration: InputDecoration(labelText: label),
  );

  void _addVehicle() {
    final plate = TextEditingController();
    final driver = TextEditingController();
    final phone = TextEditingController();
    String type = 'Truck';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add Vehicle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(plate, 'Plate *'),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: ['Truck', 'Pickup', 'Van', 'Boda', 'Tricycle']
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) => setS(() => type = v ?? type),
                ),
                _field(driver, 'Driver name'),
                _field(phone, 'Driver phone'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Back'),
            ),
            ElevatedButton(
              onPressed: () {
                if (plate.text.trim().isEmpty) {
                  _msg('Plate required.', '');
                  return;
                }
                store.addFleetVehicle(
                  plate: plate.text,
                  vehicleType: type,
                  driverName: driver.text,
                  driverPhone: phone.text,
                );
                Navigator.pop(ctx);
                _msg(null, 'Vehicle added');
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  void _addTrip() {
    final from = TextEditingController();
    final to = TextEditingController();
    final cargo = TextEditingController();
    final client = TextEditingController();
    final phone = TextEditingController();
    final freight = TextEditingController();
    final fuel = TextEditingController(text: '0');
    final paid = TextEditingController(text: '0');
    String vehicleId = '';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('New Trip'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (store.fleetVehicles.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: vehicleId,
                    decoration: const InputDecoration(labelText: 'Vehicle'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('No vehicle'),
                      ),
                      for (final v in store.fleetVehicles)
                        DropdownMenuItem(value: v.id, child: Text(v.plate)),
                    ],
                    onChanged: (v) => setS(() => vehicleId = v ?? ''),
                  ),
                _field(from, 'From *'),
                _field(to, 'To *'),
                _field(cargo, 'Cargo'),
                _field(client, 'Client name'),
                _field(phone, 'Client phone'),
                _field(freight, 'Freight charge *', number: true),
                _field(fuel, 'Fuel cost est.', number: true),
                _field(paid, 'Paid upfront', number: true),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Back'),
            ),
            ElevatedButton(
              onPressed: () {
                final err = store.addTrip(
                  vehicleId: vehicleId,
                  fromPlace: from.text,
                  toPlace: to.text,
                  cargo: cargo.text,
                  clientName: client.text,
                  clientPhone: phone.text,
                  freightCharge: double.tryParse(freight.text) ?? 0,
                  fuelCost: double.tryParse(fuel.text) ?? 0,
                  amountPaid: double.tryParse(paid.text) ?? 0,
                );
                Navigator.pop(ctx);
                _msg(err, 'Trip booked');
              },
              child: const Text('Book'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _whatsapp(TripModel t) async {
    final digits = t.clientPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final msg =
        'Trip Update\n${t.fromPlace} to ${t.toPlace} (${t.plate})\n'
        'Cargo: ${t.cargo}\nStatus: ${_statusLabel(t.status)}\n'
        'Freight: ${store.formatMoney(t.freightCharge)}\n'
        'Balance: ${store.formatMoney(t.balance)}';
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: digits.isEmpty ? '' : '/$digits',
      queryParameters: {'text': msg},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      _msg(null, 'Update prepared');
    }
  }

  void _tripDetail(TripModel t) {
    final pay = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${t.fromPlace} to ${t.toPlace}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${t.plate} - ${_statusLabel(t.status)}\n'
                'Cargo: ${t.cargo}\nClient: ${t.clientName} ${t.clientPhone}\n'
                'Freight ${store.formatMoney(t.freightCharge)}\n'
                '${store.isOwnerRole ? 'Fuel ${store.formatMoney(t.fuelCost)} Other ${store.formatMoney(t.otherCost)} Profit ${store.formatMoney(t.profit)}\n' : ''}'
                'Balance ${store.formatMoney(t.balance)}',
              ),
              const SizedBox(height: 10),
              _field(pay, 'Record payment', number: true),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton(
                    onPressed: () {
                      final err = store.updateTrip(
                        t.id,
                        addPayment: double.tryParse(pay.text) ?? 0,
                      );
                      Navigator.pop(ctx);
                      _msg(err, 'Payment recorded');
                    },
                    child: const Text('Save payment'),
                  ),
                  if (t.status == 'booked')
                    ElevatedButton(
                      onPressed: () {
                        store.updateTrip(t.id, status: 'in_transit');
                        Navigator.pop(ctx);
                        _msg(null, 'In transit');
                      },
                      child: const Text('Start trip'),
                    ),
                  if (t.status == 'in_transit')
                    ElevatedButton(
                      onPressed: () {
                        store.updateTrip(t.id, status: 'delivered');
                        Navigator.pop(ctx);
                        _msg(null, 'Delivered');
                      },
                      child: const Text('Mark delivered'),
                    ),
                  OutlinedButton(
                    onPressed: () => _whatsapp(t),
                    child: const Text('WhatsApp client'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
