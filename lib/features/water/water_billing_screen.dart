// F2 family: docs/families/F2.md
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../models/water_billing_models.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class WaterBillingScreen extends StatefulWidget {
  final TmgStore store;
  final String customerId;
  const WaterBillingScreen({
    super.key,
    required this.store,
    required this.customerId,
  });
  @override
  State<WaterBillingScreen> createState() => _WaterBillingScreenState();
}

class _WaterBillingScreenState extends State<WaterBillingScreen> {
  final _tariffCtrl = TextEditingController();
  final _periodCtrl = TextEditingController();
  final _prevCtrl = TextEditingController();
  final _currCtrl = TextEditingController();
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _periodCtrl.text = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final cust = widget.store
        .waterCustomersForActiveCompany()
        .where((c) => c.id == widget.customerId)
        .toList();
    double prev = cust.isEmpty ? 0 : cust.first.initialReading;
    final readings = widget.store.waterReadingsForActiveCompany(
      customerId: widget.customerId,
    );
    if (readings.isNotEmpty) prev = readings.last.currentReading;
    _prevCtrl.text = prev.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _tariffCtrl.dispose();
    _periodCtrl.dispose();
    _prevCtrl.dispose();
    _currCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) => TmgMessenger.info(context, msg);

  Future<void> _payDialog(WaterBillModel bill) async {
    final amtCtrl = TextEditingController(
      text: bill.balanceDue.toStringAsFixed(0),
    );
    final refCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: Text('Pay ${bill.billNumber}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Balance due: ${bill.balanceDue.toStringAsFixed(0)} ${bill.currencyCode}',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: refCtrl,
              decoration: const InputDecoration(
                labelText: 'Reference (optional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Record Payment'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
    final err = widget.store.recordWaterPayment(
      billId: bill.id,
      amount: amt,
      method: 'Cash',
      reference: refCtrl.text.trim(),
    );
    _snack(err ?? 'Payment recorded');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final custList = widget.store
            .waterCustomersForActiveCompany()
            .where((c) => c.id == widget.customerId)
            .toList();
        if (custList.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Billing')),
            body: const Center(child: Text('Customer not found')),
          );
        }
        final c = custList.first;
        final tariff = widget.store.activeWaterTariff();
        final readings = widget.store.waterReadingsForActiveCompany(
          customerId: widget.customerId,
        );
        final bills = widget.store.waterBillsForActiveCompany(
          customerId: widget.customerId,
        );
        final totalDue = bills.fold<double>(0, (s, b) => s + b.balanceDue);
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: Text(
              'Billing - ${c.fullName}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TARIFF',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tariff == null
                            ? 'No active tariff - set one below'
                            : 'Active: ${tariff.pricePerUnit.toStringAsFixed(0)} ${tariff.currencyCode} / m3  (v${tariff.version})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final textScale = MediaQuery.textScalerOf(context)
                              .scale(1.0);
                          final isCompact =
                              constraints.maxWidth < 360 || textScale > 1.25;
                          final tariffField = TextField(
                            controller: _tariffCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Price per m3',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          );
                          final setBtn = SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: () {
                                final p =
                                    double.tryParse(_tariffCtrl.text.trim()) ??
                                    0;
                                final err = widget.store.setWaterTariff(
                                  pricePerUnit: p,
                                );
                                _snack(err ?? 'Tariff set');
                                if (err == null) {
                                  _tariffCtrl.clear();
                                }
                              },
                              child: const Text('Set Tariff'),
                            ),
                          );
                          if (isCompact) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                tariffField,
                                const SizedBox(height: 8),
                                setBtn,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: tariffField),
                              const SizedBox(width: 8),
                              setBtn,
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                color: totalDue > 0
                    ? const Color(0xFFFFF3E0)
                    : const Color(0xFFE8F5E9),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final currencyLabel = bills.isNotEmpty
                          ? bills.first.currencyCode
                          : (tariff?.currencyCode ?? widget.store.currencyCode);
                      final amountText =
                          '${totalDue.toStringAsFixed(2)} $currencyLabel';
                      final textScale = MediaQuery.textScalerOf(context)
                          .scale(1.0);
                      final stackSummary =
                          constraints.maxWidth < 360 || textScale > 1.2;
                      if (stackSummary) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Outstanding',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              amountText,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 20,
                              ),
                            ),
                          ],
                        );
                      }
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'Total Outstanding',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              amountText,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'NEW READING',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _periodCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Billing period (YYYY-MM)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final textScale = MediaQuery.textScalerOf(context)
                              .scale(1.0);
                          final stackReadings =
                              constraints.maxWidth < 360 || textScale > 1.2;
                          final prevField = TextField(
                            controller: _prevCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Previous (m3)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          );
                          final currField = TextField(
                            controller: _currCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Current (m3)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          );
                          if (stackReadings) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                prevField,
                                const SizedBox(height: 8),
                                currField,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: prevField),
                              const SizedBox(width: 8),
                              Expanded(child: currField),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            final prev =
                                double.tryParse(_prevCtrl.text.trim()) ?? 0;
                            final cur = double.tryParse(_currCtrl.text.trim());
                            if (cur == null) {
                              _snack('Enter current reading');
                              return;
                            }
                            final err = widget.store.submitWaterReading(
                              customerId: c.id,
                              billingPeriod: _periodCtrl.text.trim(),
                              previousReading: prev,
                              currentReading: cur,
                            );
                            _snack(err ?? 'Reading submitted for approval');
                            if (err == null) {
                              _prevCtrl.text = cur.toStringAsFixed(2);
                              _currCtrl.clear();
                            }
                          },
                          child: const Text('Submit Reading'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'READINGS',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 6),
              if (readings.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('No readings yet.'),
                  ),
                ),
              for (final r in readings)
                Card(
                  child: ListTile(
                    title: Text(
                      '${r.billingPeriod} - ${r.consumption.toStringAsFixed(2)} m3',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Prev ${r.previousReading.toStringAsFixed(2)} -> Curr ${r.currentReading.toStringAsFixed(2)}\nStatus: ${r.status.name}',
                    ),
                    isThreeLine: true,
                    trailing: r.status == WaterReadingStatus.pendingApproval
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.check,
                                  color: TmgColors.positive,
                                ),
                                onPressed: () {
                                  final err = widget.store.approveWaterReading(
                                    readingId: r.id,
                                  );
                                  _snack(err ?? 'Reading approved');
                                },
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: TmgColors.negative,
                                ),
                                onPressed: () {
                                  final err = widget.store.rejectWaterReading(
                                    readingId: r.id,
                                  );
                                  _snack(err ?? 'Reading rejected');
                                },
                              ),
                            ],
                          )
                        : r.status == WaterReadingStatus.approved
                        ? ElevatedButton(
                            onPressed: () {
                              final err = widget.store
                                  .generateWaterBillForReading(
                                    readingId: r.id,
                                    branchId: c.branchId,
                                  );
                              _snack(err ?? 'Bill generated');
                            },
                            child: const Text('Bill'),
                          )
                        : null,
                  ),
                ),
              const SizedBox(height: 10),
              const Text(
                'BILLS',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 6),
              if (bills.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'No bills yet. Approve a reading, then tap Bill.',
                    ),
                  ),
                ),
              for (final b in bills)
                Card(
                  child: ListTile(
                    title: Text(
                      '${b.billNumber} - ${b.totalAmount.toStringAsFixed(0)} ${b.currencyCode}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Consumption ${b.consumption.toStringAsFixed(2)} m3 @ ${b.tariffPerUnit.toStringAsFixed(0)} + Arrears ${b.arrearsCarriedForward.toStringAsFixed(0)}\nPaid ${b.amountPaid.toStringAsFixed(0)} - Due ${b.balanceDue.toStringAsFixed(0)}\nStatus: ${b.status.name} - ${DateFormat('dd MMM yyyy').format(b.createdAt)}',
                    ),
                    isThreeLine: true,
                    trailing: b.status == WaterBillStatus.paid
                        ? const Chip(label: Text('PAID'))
                        : ElevatedButton(
                            onPressed: () => _payDialog(b),
                            child: const Text('Pay'),
                          ),
                  ),
                ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}
