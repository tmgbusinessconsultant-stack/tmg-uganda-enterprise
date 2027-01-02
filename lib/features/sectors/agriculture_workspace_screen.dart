import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/v4_sectors_model.dart';
import '../../services/offline/tmg_store.dart';

class AgricultureWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  const AgricultureWorkspaceScreen({super.key, required this.store});
  @override
  State<AgricultureWorkspaceScreen> createState() => _State();
}

class _State extends State<AgricultureWorkspaceScreen> {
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
        final acres = store.farmPlots.fold(0.0, (a, p) => a + p.acres);
        final invested = store.farmRecords
            .where((r) => r.isCost)
            .fold(0.0, (a, r) => a + r.amount);
        final harvest = store.farmRecords
            .where((r) => r.type == 'harvest')
            .fold(0.0, (a, r) => a + r.qtyKg);
        final sales = store.farmRecords
            .where((r) => r.type == 'sale')
            .fold(0.0, (a, r) => a + r.amount);
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: const Text(
              'Agriculture',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          floatingActionButton: _tab == 0
              ? FloatingActionButton.extended(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: TmgColors.onBrand,
                  onPressed: _addPlot,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Plot'),
                )
              : null,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _kpi('Acres', acres.toStringAsFixed(1)),
                    _kpi('Invested', store.formatMoney(invested)),
                    _kpi('Harvest kg', harvest.toStringAsFixed(0)),
                    _kpi('Sales', store.formatMoney(sales)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Plots')),
                    ButtonSegment(value: 1, label: Text('Records')),
                    ButtonSegment(value: 2, label: Text('Summary')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 0
                    ? _plots()
                    : _tab == 1
                    ? _records()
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

  double _plotKg(String plotId) => store.farmRecords
      .where((r) => r.plotId == plotId && r.type == 'harvest')
      .fold(0.0, (a, r) => a + r.qtyKg);

  Widget _plots() {
    final list = store.farmPlots;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No plots yet.\nTap Add Plot to register the first shamba.',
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
        final profit = store.isOwnerRole ? store.farmPlotProfit(p.id) : null;
        return Card(
          child: ListTile(
            leading: Icon(
              Icons.grass,
              color: p.status == 'harvested'
                  ? TmgColors.accentGold
                  : TmgColors.statusGreen,
            ),
            title: Text(
              '${p.name} - ${p.crop}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${p.acres} acres - ${p.status}'
              '${p.plantedDate.isEmpty ? '' : '\nPlanted ${p.plantedDate}'}'
              '\nHarvest ${_plotKg(p.id).toStringAsFixed(0)} kg',
            ),
            isThreeLine: true,
            trailing: profit == null
                ? null
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        store.formatMoney(profit),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: profit >= 0
                              ? TmgColors.statusGreen
                              : TmgColors.statusRed,
                        ),
                      ),
                      const Text('profit', style: TextStyle(fontSize: 11)),
                    ],
                  ),
            onTap: () => _addRecord(p),
          ),
        );
      },
    );
  }

  Widget _records() {
    final list = store.farmRecords;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No records yet. Tap a plot to add input, labour, harvest or sale.',
          textAlign: TextAlign.center,
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final r = list[i];
        return Card(
          child: ListTile(
            leading: Icon(
              r.type == 'sale'
                  ? Icons.payments
                  : r.type == 'harvest'
                  ? Icons.agriculture
                  : Icons.shopping_basket,
              color: r.isCost ? TmgColors.statusRed : TmgColors.statusGreen,
            ),
            title: Text(
              '${r.type.toUpperCase()} - ${r.plotName}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(r.note),
            trailing: store.isOwnerRole
                ? Text(
                    r.type == 'harvest'
                        ? '${r.qtyKg.toStringAsFixed(0)} kg'
                        : store.formatMoney(r.amount),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  )
                : r.type == 'harvest'
                ? Text('${r.qtyKg.toStringAsFixed(0)} kg')
                : null,
          ),
        );
      },
    );
  }

  Widget _summary() {
    final list = store.farmPlots;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No plots yet.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final p = list[i];
        final kg = _plotKg(p.id);
        final yieldPerAcre = p.acres <= 0 ? 0.0 : kg / p.acres;
        return Card(
          child: ListTile(
            title: Text(
              '${p.name} - ${p.crop}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text('Yield ${yieldPerAcre.toStringAsFixed(0)} kg/acre'),
            trailing: store.isOwnerRole
                ? Text(
                    store.formatMoney(store.farmPlotProfit(p.id)),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  )
                : null,
          ),
        );
      },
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

  void _addPlot() {
    final name = TextEditingController();
    final crop = TextEditingController();
    final acres = TextEditingController();
    final planted = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Plot'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(name, 'Plot name *'),
              _field(crop, 'Crop (Maize, Beans, Coffee)'),
              _field(acres, 'Acres', number: true),
              _field(planted, 'Planted date (2026-03-01)'),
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
                _msg('Plot name required.', '');
                return;
              }
              store.addFarmPlot(
                name: name.text,
                crop: crop.text,
                acres: double.tryParse(acres.text) ?? 0,
                plantedDate: planted.text,
              );
              Navigator.pop(ctx);
              _msg(null, 'Plot added');
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _addRecord(FarmPlotModel p) {
    final amount = TextEditingController();
    final qty = TextEditingController(text: '0');
    final note = TextEditingController();
    String type = 'input';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Record - ${p.name} ${p.crop}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: 'input', child: Text('Input cost')),
                    DropdownMenuItem(
                      value: 'labour',
                      child: Text('Labour cost'),
                    ),
                    DropdownMenuItem(value: 'harvest', child: Text('Harvest')),
                    DropdownMenuItem(value: 'sale', child: Text('Sale')),
                  ],
                  onChanged: (v) => setS(() => type = v ?? type),
                ),
                _field(amount, 'Amount', number: true),
                _field(qty, 'Qty kg (harvest/sale)', number: true),
                _field(note, 'Note (fertilizer, buyer...)'),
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
                final err = store.addFarmRecord(
                  plotId: p.id,
                  type: type,
                  amount: double.tryParse(amount.text) ?? 0,
                  qtyKg: double.tryParse(qty.text) ?? 0,
                  note: note.text,
                );
                Navigator.pop(ctx);
                _msg(err, 'Record saved');
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
