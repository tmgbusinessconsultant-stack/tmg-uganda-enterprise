// F4 family: docs/families/F4.md
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../models/water_billing_models.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class WaterCollectorSheetScreen extends StatefulWidget {
  final TmgStore store;
  const WaterCollectorSheetScreen({super.key, required this.store});

  @override
  State<WaterCollectorSheetScreen> createState() =>
      _WaterCollectorSheetScreenState();
}

class _WaterCollectorSheetScreenState extends State<WaterCollectorSheetScreen> {
  String _selectedZoneId = 'ALL';

  Future<void> _collectDialog(WaterBillModel bill) async {
    final amtCtrl = TextEditingController(
      text: bill.balanceDue.toStringAsFixed(0),
    );
    final refCtrl = TextEditingController();
    var method = 'Cash';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: Text('Collect \u2022 ${bill.customerName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Bill ${bill.billNumber} (${bill.billingPeriod}) \u2022 Due: ${bill.currencyCode} ${bill.balanceDue.toStringAsFixed(0)}',
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: method,
                decoration: const InputDecoration(
                  labelText: 'Payment Method',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                  DropdownMenuItem(
                    value: 'Mobile Money',
                    child: Text('Mobile Money'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setModalState(() => method = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount Collected',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: refCtrl,
                decoration: const InputDecoration(
                  labelText: 'Receipt / MoMo Ref (Optional)',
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
              child: const Text('Confirm Collection'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
    final err = widget.store.recordWaterPayment(
      billId: bill.id,
      amount: amt,
      method: method,
      reference: refCtrl.text.trim(),
    );
    if (!mounted) return;
    TmgMessenger.error(
      context,
      err ??
          'Collected ${bill.currencyCode} ${amt.toStringAsFixed(0)} ($method)',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final zones = widget.store.waterZonesForActiveCompany();
        final customers = widget.store.waterCustomersForActiveCompany(
          zoneId: _selectedZoneId,
        );
        final allowedCustIds = customers.map((c) => c.id).toSet();
        final openBills = widget.store
            .waterBillsForActiveCompany()
            .where(
              (b) =>
                  b.balanceDue > 0 &&
                  (_selectedZoneId == 'ALL' ||
                      allowedCustIds.contains(b.customerId)),
            )
            .toList();

        final now = DateTime.now();
        final todayPayments = widget.store
            .waterPaymentsForActiveCompany()
            .where(
              (p) =>
                  p.paidAt.year == now.year &&
                  p.paidAt.month == now.month &&
                  p.paidAt.day == now.day,
            )
            .toList();
        final cashToday = todayPayments
            .where((p) => p.method == 'Cash')
            .fold<double>(0, (s, p) => s + p.amount);
        final momoToday = todayPayments
            .where((p) => p.method != 'Cash')
            .fold<double>(0, (s, p) => s + p.amount);
        final totalCollectible = openBills.fold<double>(
          0,
          (s, b) => s + b.balanceDue,
        );
        final cur = widget.store.currencyCode;

        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: const Text(
              'Collector Daily Route Sheet',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            actions: [
              IconButton(
                tooltip: 'Export Daily Collection CSV',
                icon: const Icon(Icons.download),
                onPressed: () async {
                  final buf = StringBuffer(
                    'Date,BillID,CustomerID,Amount,Currency,Method,Reference,Collector\n',
                  );
                  for (final p in todayPayments) {
                    buf.writeln(
                      '${p.paidAt.toIso8601String()},${p.billId},${p.customerId},${p.amount},${p.currencyCode},${p.method},${p.reference},${p.recordedBy}',
                    );
                  }
                  await SharePlus.instance.share(
                    ShareParams(
                      text: buf.toString(),
                      subject:
                          'Water Collector Sheet ${DateFormat('yyyy-MM-dd').format(now)}',
                    ),
                  );
                },
              ),
            ],
          ),
          body: Column(
            children: [
              Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TmgColors.activeSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: TmgColors.activeSurface),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TODAY RECONCILIATION ($cur)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Cash: $cur ${cashToday.toStringAsFixed(0)}  |  MoMo: $cur ${momoToday.toStringAsFixed(0)}  |  Pending Route: $cur ${totalCollectible.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _selectedZoneId,
                  decoration: const InputDecoration(
                    labelText: 'Filter by Service Area Zone',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'ALL',
                      child: Text('All Service Zones'),
                    ),
                    ...zones.map(
                      (z) => DropdownMenuItem(value: z.id, child: Text(z.name)),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedZoneId = v);
                  },
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: openBills.isEmpty
                    ? const Center(
                        child: Text('All bills in this route are settled!'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                        itemCount: openBills.length,
                        itemBuilder: (context, idx) {
                          final b = openBills[idx];
                          return Card(
                            child: ListTile(
                              title: Text(
                                '${b.customerName} (${b.meterNumber})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${b.billNumber} \u2022 Period ${b.billingPeriod} \u2022 Due: ${b.currencyCode} ${b.balanceDue.toStringAsFixed(0)}',
                              ),
                              trailing: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TmgColors.executiveGreen,
                                  foregroundColor: TmgColors.onBrand,
                                ),
                                onPressed: () => _collectDialog(b),
                                child: const Text('Collect'),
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
