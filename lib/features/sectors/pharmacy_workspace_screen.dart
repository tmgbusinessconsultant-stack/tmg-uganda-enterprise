import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/v4_sectors_model.dart';
import '../../services/offline/tmg_store.dart';

class PharmacyWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  const PharmacyWorkspaceScreen({super.key, required this.store});
  @override
  State<PharmacyWorkspaceScreen> createState() => _State();
}

class _State extends State<PharmacyWorkspaceScreen> {
  String _q = '';
  String _filter = 'queue';
  int _tab = 0;
  TmgStore get store => widget.store;

  Color _chip(String s) => switch (s) {
    'dispensed' => TmgColors.statusGreen,
    'partial' => TmgColors.accentGold,
    'cancelled' => TmgColors.statusRed,
    'unfilled' => TmgColors.statusRed,
    'checked' => TmgColors.info,
    _ => TmgColors.statusGrey,
  };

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

  List<PharmacyPrescriptionModel> get _list {
    var l = store.prescriptions;
    if (_filter == 'queue') {
      l = l
          .where(
            (r) => ![
              'dispensed',
              'unfilled',
              'cancelled',
            ].contains(r.rxStatus.name),
          )
          .toList();
    } else if (_filter != 'all') {
      l = l.where((r) => r.rxStatus.name == _filter).toList();
    }
    if (_q.isNotEmpty) {
      final q = _q.toLowerCase();
      l = l
          .where(
            (r) =>
                r.patientName.toLowerCase().contains(q) ||
                r.medicinesSummary.toLowerCase().contains(q) ||
                r.doctorName.toLowerCase().contains(q),
          )
          .toList();
    }
    l.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return l;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final all = store.prescriptions;
        final today = DateTime.now();
        final dispToday = all
            .where(
              (r) =>
                  r.rxStatus == RxStatus.dispensed &&
                  r.createdAt.year == today.year &&
                  r.createdAt.month == today.month &&
                  r.createdAt.day == today.day,
            )
            .length;
        final expiry90 = store.expiryBoard
            .where((i) => i.expiryDate!.difference(today).inDays <= 90)
            .length;
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: const Text(
              'Pharmacy Workspace',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          floatingActionButton: _tab == 0
              ? FloatingActionButton.extended(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: TmgColors.onBrand,
                  onPressed: _newRx,
                  icon: const Icon(Icons.add),
                  label: const Text('New Rx'),
                )
              : null,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _kpi(
                      'In queue',
                      '${all.where((r) => !['dispensed', 'unfilled', 'cancelled'].contains(r.rxStatus.name)).length}',
                    ),
                    _kpi('Dispensed today', '$dispToday'),
                    _kpi(
                      'Partials',
                      '${all.where((r) => r.rxStatus == RxStatus.partial).length}',
                    ),
                    _kpi('Expiry <=90d', '$expiry90'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Queue')),
                    ButtonSegment(value: 1, label: Text('Registers')),
                    ButtonSegment(value: 2, label: Text('Expiry')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 0
                    ? _queue(all)
                    : _tab == 1
                    ? _registers()
                    : _expiry(),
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
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 17,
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

  Widget _queue(List<PharmacyPrescriptionModel> all) {
    final list = _list;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search patient, medicine, prescriber',
              prefixIcon: Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              for (final f in [
                'queue',
                'all',
                'received',
                'verified',
                'prepared',
                'checked',
                'partial',
                'dispensed',
                'unfilled',
                'cancelled',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(
                    all.isEmpty
                        ? 'No prescriptions yet.\nTap New Rx to record the first one.'
                        : 'No prescriptions match this filter/search.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: TmgColors.textSecondary),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final r = list[i];
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.local_pharmacy,
                          color: r.hasControlled
                              ? TmgColors.statusRed
                              : TmgColors.primaryNavy,
                        ),
                        title: Text(
                          r.patientName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${r.medicinesSummary}\n${r.doctorName}${r.prescriberRegNo.isEmpty ? '' : ' (${r.prescriberRegNo})'}'
                          '${r.allergiesOrNotes.isEmpty ? '' : '\nALLERGY: ${r.allergiesOrNotes}'}'
                          '${r.rxExpired && r.rxStatus == RxStatus.received ? '\nRx OVER 7 DAYS' : ''}',
                        ),
                        isThreeLine: true,
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Chip(
                              label: Text(
                                r.rxStatus.name,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                ),
                              ),
                              backgroundColor: _chip(r.rxStatus.name),
                              visualDensity: VisualDensity.compact,
                            ),
                            Text(
                              store.formatMoney(r.totalFeeUGX),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        onTap: () => _detail(r),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _registers() {
    final reg = store.rxRegister;
    if (reg.isEmpty) {
      return const Center(
        child: Text(
          'Register is empty. Dispensed and partial Rx appear here.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: reg.length,
      itemBuilder: (_, i) {
        final r = reg[i];
        return Card(
          child: ListTile(
            title: Text(
              '${r.patientName} - ${r.rxStatus.name}${r.hasControlled ? ' [CONTROLLED]' : ''}',
            ),
            subtitle: Text(
              r.lines.isEmpty
                  ? r.medicinesSummary
                  : r.lines
                        .map(
                          (l) =>
                              '${l.dispensedName.isEmpty ? l.prescribedText : l.dispensedName} '
                              '${l.qtyDispensed}/${l.qtyPrescribed} batch ${l.batchNumber.isEmpty ? '-' : l.batchNumber}',
                        )
                        .join('\n'),
            ),
            trailing: Text(store.formatMoney(r.amountPaid)),
          ),
        );
      },
    );
  }

  Widget _expiry() {
    final items = store.expiryBoard;
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No catalog items with expiry dates.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final it = items[i];
        final days = it.expiryDate!.difference(DateTime.now()).inDays;
        return Card(
          color: days < 0
              ? TmgColors.negativeSurface
              : days <= 30
              ? TmgColors.warningSurface
              : null,
          child: ListTile(
            title: Text(it.name),
            subtitle: Text(
              'Batch ${it.batchNumber ?? '-'} - stock ${it.stockQty}',
            ),
            trailing: Text(
              days < 0 ? 'EXPIRED ${-days}d ago' : '$days days',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: days < 0 ? TmgColors.statusRed : TmgColors.textPrimary,
              ),
            ),
          ),
        );
      },
    );
  }

  void _detail(PharmacyPrescriptionModel r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              r.patientName,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Text(
              '${r.medicinesSummary}\n${r.dosageInstructions}\n'
              'Prescriber: ${r.doctorName} ${r.prescriberRegNo} ${r.facility}\n'
              'Payer: ${r.payer} ${r.memberNo} - Total ${store.formatMoney(r.totalFeeUGX)} '
              'Paid ${store.formatMoney(r.amountPaid)} Balance ${store.formatMoney(r.balance)}',
            ),
            if (r.allergiesOrNotes.isNotEmpty)
              Container(
                color: TmgColors.negativeSurface,
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                child: Text(
                  'ALLERGY: ${r.allergiesOrNotes}',
                  style: const TextStyle(
                    color: TmgColors.statusRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            for (final l in r.lines)
              Text(
                '- ${l.prescribedText} -> ${l.dispensedName} '
                '${l.qtyDispensed}/${l.qtyPrescribed} batch ${l.batchNumber} ${l.directions}',
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final next in switch (r.rxStatus.name) {
                  'received' => ['verified'],
                  'verified' => ['prepared'],
                  'prepared' => ['checked'],
                  _ => <String>[],
                })
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _msg(store.advanceRxStatus(r.id, next), 'Rx $next');
                    },
                    child: Text('Mark $next'),
                  ),
                if (['checked', 'partial'].contains(r.rxStatus.name))
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      final qtys = <int, int>{};
                      for (var i = 0; i < r.lines.length; i++) {
                        final left =
                            r.lines[i].qtyPrescribed - r.lines[i].qtyDispensed;
                        if (left > 0) qtys[i] = left;
                      }
                      if (qtys.isEmpty && r.lines.isEmpty) {
                        _msg(
                          store.advanceRxStatus(r.id, 'dispensed'),
                          'Dispensed',
                        );
                      } else {
                        _msg(
                          store.dispenseRxLines(
                            r.id,
                            qtys,
                            amountPaid: r.balance,
                          ),
                          'Dispensed',
                        );
                      }
                    },
                    child: const Text('Dispense remaining + collect balance'),
                  ),
                if ([
                  'received',
                  'verified',
                  'prepared',
                ].contains(r.rxStatus.name))
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _msg(
                        store.advanceRxStatus(
                          r.id,
                          'unfilled',
                          reason: 'Out of stock / could not fill',
                        ),
                        'Rx marked unfilled',
                      );
                    },
                    child: const Text('Unfilled (stockout)'),
                  ),
                if (![
                  'dispensed',
                  'unfilled',
                  'cancelled',
                ].contains(r.rxStatus.name))
                  TextButton(
                    onPressed: () async {
                      final c = TextEditingController();
                      final ok = await showDialog<bool>(
                        context: ctx,
                        builder: (_) => AlertDialog(
                          title: const Text('Cancel Rx'),
                          content: TextField(
                            controller: c,
                            decoration: const InputDecoration(
                              labelText: 'Reason (register)',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Back'),
                            ),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Cancel Rx'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true && ctx.mounted) {
                        Navigator.pop(ctx);
                        _msg(
                          store.advanceRxStatus(
                            r.id,
                            'cancelled',
                            reason: c.text,
                          ),
                          'Rx cancelled',
                        );
                      }
                    },
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: TmgColors.statusRed),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _newRx() {
    final patient = TextEditingController();
    final phone = TextEditingController();
    final allergy = TextEditingController();
    final doctor = TextEditingController();
    final regNo = TextEditingController();
    final qty = TextEditingController(text: '1');
    final directions = TextEditingController(text: '1x2 after meals');
    String? itemId;
    final items = store.catalogItems;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'New Prescription',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                TextField(
                  controller: patient,
                  decoration: const InputDecoration(
                    labelText: 'Patient name *',
                  ),
                ),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Patient phone'),
                ),
                TextField(
                  controller: allergy,
                  decoration: const InputDecoration(
                    labelText: 'Allergies / notes',
                  ),
                ),
                TextField(
                  controller: doctor,
                  decoration: const InputDecoration(
                    labelText: 'Prescriber name',
                  ),
                ),
                TextField(
                  controller: regNo,
                  decoration: const InputDecoration(
                    labelText: 'Prescriber reg no',
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: itemId,
                  decoration: const InputDecoration(
                    labelText: 'Medicine (catalog) *',
                  ),
                  items: items
                      .map(
                        (i) => DropdownMenuItem(
                          value: i.id,
                          child: Text(
                            '${i.name} - stock ${i.stockQty} - ${store.formatMoney(i.sellingPriceUGX)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setS(() => itemId = v),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qty,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Qty prescribed',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: directions,
                        decoration: const InputDecoration(
                          labelText: 'Directions',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      final item = items
                          .where((i) => i.id == itemId)
                          .firstOrNull;
                      if (patient.text.trim().isEmpty || item == null) {
                        _msg('Patient and medicine are required.', '');
                        return;
                      }
                      final q = int.tryParse(qty.text) ?? 0;
                      if (q <= 0) {
                        _msg('Qty must be above zero.', '');
                        return;
                      }
                      final err = store.addPharmacyPrescription(
                        patientName: patient.text,
                        patientPhone: phone.text,
                        allergiesOrNotes: allergy.text,
                        doctorName: doctor.text.trim().isEmpty
                            ? 'Duty Clinician'
                            : doctor.text,
                        prescriberRegNo: regNo.text,
                        medicinesSummary: item.name,
                        dosageInstructions: directions.text,
                        totalFeeUGX: item.sellingPriceUGX * q,
                        lines: [
                          PharmacyRxLine(
                            catalogItemId: item.id,
                            prescribedText: item.name,
                            dispensedName: item.name,
                            qtyPrescribed: q,
                            batchNumber: item.batchNumber ?? '',
                            expiryDate: item.expiryDate,
                            unitPrice: item.sellingPriceUGX,
                            directions: directions.text,
                          ),
                        ],
                      );
                      Navigator.pop(ctx);
                      _msg(err, 'Rx received');
                    },
                    child: const Text('Save Rx'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
