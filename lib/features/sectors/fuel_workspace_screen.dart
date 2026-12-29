import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/v4_sectors_model.dart';
import '../../services/offline/tmg_store.dart';

class FuelWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  const FuelWorkspaceScreen({super.key, required this.store});
  @override
  State<FuelWorkspaceScreen> createState() => _State();
}

class _State extends State<FuelWorkspaceScreen> {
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
        final now = DateTime.now();
        final today = store.fuelShifts
            .where(
              (s) =>
                  s.createdAt.year == now.year &&
                  s.createdAt.month == now.month &&
                  s.createdAt.day == now.day,
            )
            .toList();
        final litres = today.fold(0.0, (a, s) => a + s.litresSold);
        final expected = today.fold(0.0, (a, s) => a + s.expectedSales);
        final variance = today.fold(0.0, (a, s) => a + s.variance);
        final low = store.fuelPumps.where((p) => p.isLowTank).length;
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: const Text(
              'Fuel Station',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          floatingActionButton: _tab == 0
              ? FloatingActionButton.extended(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: TmgColors.onBrand,
                  onPressed: _addPump,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Pump'),
                )
              : null,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _kpi('Litres today', litres.toStringAsFixed(0)),
                    _kpi('Expected', store.formatMoney(expected)),
                    _kpi('Variance', store.formatMoney(variance)),
                    _kpi('Low tanks', '$low'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Pumps')),
                    ButtonSegment(value: 1, label: Text('Shifts')),
                    ButtonSegment(value: 2, label: Text('Tanks')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 0
                    ? _pumps()
                    : _tab == 1
                    ? _shifts()
                    : _tanks(),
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

  Widget _pumps() {
    final list = store.fuelPumps;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No pumps yet.\nTap Add Pump to set up the first pump.',
          textAlign: TextAlign.center,
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final p = list[i];
        return Card(
          child: ListTile(
            leading: Icon(
              Icons.local_gas_station,
              color: p.isLowTank ? TmgColors.statusRed : TmgColors.accentGold,
            ),
            title: Text(
              '${p.name} - ${p.product}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${store.formatMoney(p.pricePerLitre)}/L'
              '\nMeter ${p.currentMeter.toStringAsFixed(1)}'
              '\nTank ${p.tankLevelLitres.toStringAsFixed(0)}/${p.tankCapacityLitres.toStringAsFixed(0)}L (${p.tankPct.toStringAsFixed(0)}%)',
            ),
            isThreeLine: true,
            trailing: ElevatedButton(
              onPressed: () => _closeShift(p),
              child: const Text('Close shift'),
            ),
          ),
        );
      },
    );
  }

  Widget _shifts() {
    final list = store.fuelShifts;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No shifts closed yet.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final s = list[i];
        return Card(
          child: ListTile(
            leading: Icon(
              s.isShort ? Icons.warning : Icons.check_circle,
              color: s.isShort ? TmgColors.statusRed : TmgColors.statusGreen,
            ),
            title: Text(
              '${s.pumpName} ${s.product} - ${s.litresSold.toStringAsFixed(1)}L',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${s.attendant.isEmpty ? 'Attendant -' : s.attendant}'
              '\nExpected ${store.formatMoney(s.expectedSales)}'
              ' Collected ${store.formatMoney(s.totalCollected)}',
            ),
            isThreeLine: true,
            trailing: Text(
              store.formatMoney(s.variance),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: s.isShort ? TmgColors.statusRed : TmgColors.statusGreen,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tanks() {
    final list = store.fuelPumps;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No tanks yet.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final p = list[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${p.name} ${p.product} tank',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      '${p.tankLevelLitres.toStringAsFixed(0)}L (${p.tankPct.toStringAsFixed(0)}%)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: p.isLowTank
                            ? TmgColors.statusRed
                            : TmgColors.statusGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: p.tankCapacityLitres <= 0
                      ? 0
                      : (p.tankPct / 100).clamp(0, 1).toDouble(),
                  color: p.isLowTank
                      ? TmgColors.statusRed
                      : TmgColors.primaryNavy,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => _refill(p),
                      child: const Text('Refill'),
                    ),
                    TextButton(
                      onPressed: () => _changePrice(p),
                      child: const Text('Change price'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _dialog(
    String title,
    List<Widget> fields,
    String action,
    VoidCallback onSave,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: fields),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Back'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              onSave();
            },
            child: Text(action),
          ),
        ],
      ),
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

  void _addPump() {
    final name = TextEditingController();
    final price = TextEditingController();
    final meter = TextEditingController(text: '0');
    final capacity = TextEditingController();
    final level = TextEditingController(text: '0');
    String product = 'Petrol';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add Pump'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(name, 'Pump name *'),
                DropdownButtonFormField<String>(
                  initialValue: product,
                  decoration: const InputDecoration(labelText: 'Product'),
                  items: ['Petrol', 'Diesel', 'Kerosene']
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) => setS(() => product = v ?? product),
                ),
                _field(price, 'Price per litre *', number: true),
                _field(meter, 'Opening meter', number: true),
                _field(capacity, 'Tank capacity (L)', number: true),
                _field(level, 'Tank level now (L)', number: true),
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
                if (name.text.trim().isEmpty) {
                  _msg('Pump name required.', '');
                  return;
                }
                store.addFuelPump(
                  name: name.text,
                  product: product,
                  pricePerLitre: double.tryParse(price.text) ?? 0,
                  openingMeter: double.tryParse(meter.text) ?? 0,
                  tankCapacityLitres: double.tryParse(capacity.text) ?? 0,
                  tankLevelLitres: double.tryParse(level.text) ?? 0,
                );
                Navigator.pop(ctx);
                _msg(null, 'Pump added');
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  void _closeShift(FuelPumpModel p) {
    final closing = TextEditingController();
    final attendant = TextEditingController();
    final cash = TextEditingController(text: '0');
    final mobile = TextEditingController(text: '0');
    final credit = TextEditingController(text: '0');
    _dialog(
      'Close shift - ${p.name}',
      [
        Text(
          'Opening meter ${p.currentMeter.toStringAsFixed(1)}'
          ' at ${store.formatMoney(p.pricePerLitre)}/L',
        ),
        _field(closing, 'Closing meter *', number: true),
        _field(attendant, 'Attendant'),
        _field(cash, 'Cash collected', number: true),
        _field(mobile, 'Mobile collected', number: true),
        _field(credit, 'Credit given', number: true),
      ],
      'Close shift',
      () {
        final err = store.closeFuelShift(
          pumpId: p.id,
          closingMeter: double.tryParse(closing.text) ?? 0,
          attendant: attendant.text,
          cashCollected: double.tryParse(cash.text) ?? 0,
          mobileCollected: double.tryParse(mobile.text) ?? 0,
          creditGiven: double.tryParse(credit.text) ?? 0,
        );
        _msg(err, 'Shift closed');
      },
    );
  }

  void _refill(FuelPumpModel p) {
    final litres = TextEditingController();
    _dialog(
      'Refill - ${p.name}',
      [
        Text(
          'Level ${p.tankLevelLitres.toStringAsFixed(0)}/'
          '${p.tankCapacityLitres.toStringAsFixed(0)}L',
        ),
        _field(litres, 'Litres delivered *', number: true),
      ],
      'Refill',
      () {
        _msg(
          store.refillFuelTank(p.id, double.tryParse(litres.text) ?? 0),
          'Tank refilled',
        );
      },
    );
  }

  void _changePrice(FuelPumpModel p) {
    final price = TextEditingController(
      text: p.pricePerLitre.toStringAsFixed(0),
    );
    _dialog(
      'Price - ${p.name} ${p.product}',
      [_field(price, 'New price per litre *', number: true)],
      'Save',
      () {
        store.updateFuelPrice(p.id, double.tryParse(price.text) ?? 0);
        _msg(null, 'Price updated');
      },
    );
  }
}
