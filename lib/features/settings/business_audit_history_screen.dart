// F7 family: docs/families/F7.md
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../models/business_audit_log.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class BusinessAuditHistoryScreen extends StatefulWidget {
  final TmgStore store;
  const BusinessAuditHistoryScreen({super.key, required this.store});

  @override
  State<BusinessAuditHistoryScreen> createState() =>
      _BusinessAuditHistoryScreenState();
}

class _BusinessAuditHistoryScreenState
    extends State<BusinessAuditHistoryScreen> {
  BusinessProfileCategory? _categoryFilter;

  Future<void> _openPriceConversionWizard() async {
    final rateCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final rate = double.tryParse(rateCtrl.text.trim()) ?? 0.0;
          final previews = rate > 0
              ? widget.store
                    .previewCatalogPriceConversion(rate)
                    .take(5)
                    .toList()
              : [];
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 18,
            ),
            title: const Text('Optional Product Price Conversion Wizard'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Historical sales and receipts are NEVER altered. Enter a conversion multiplier to preview updated catalog prices:',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: rateCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Conversion Multiplier (e.g. 0.2747 or 3.64)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (previews.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Live Preview:',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    for (final p in previews)
                      Text(
                        '\u2022 ${p.name}: ${p.oldPrice.toStringAsFixed(2)} -> ${p.newPrice.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: rate <= 0
                    ? null
                    : () {
                        final count = widget.store.applyCatalogPriceConversion(
                          rate,
                        );
                        Navigator.pop(ctx);
                        TmgMessenger.info(
                          context,
                          'Updated $count catalog item prices.',
                        );
                      },
                child: const Text('Confirm & Apply'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final logs = widget.store.businessAuditLogsForActiveCompany(
          category: _categoryFilter,
        );
        final revByCur = widget.store.revenueByCurrency();

        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: const Text(
              'Business Audit History & Currency Policy',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            actions: [
              IconButton(
                tooltip: 'Product Price Conversion Wizard',
                icon: const Icon(Icons.currency_exchange),
                onPressed: _openPriceConversionWizard,
              ),
              IconButton(
                tooltip: 'Export Audit Log CSV',
                icon: const Icon(Icons.download),
                onPressed: () async {
                  final buf = StringBuffer(
                    'Date,Category,Field,OldValue,NewValue,ChangedBy\n',
                  );
                  for (final l in logs) {
                    buf.writeln(
                      '${l.changedAt.toIso8601String()},${l.category.label},${l.fieldName},${l.oldValue ?? ''},${l.newValue ?? ''},${l.changedBy}',
                    );
                  }
                  await SharePlus.instance.share(
                    ShareParams(
                      text: buf.toString(),
                      subject: 'TMG Business Profile Audit Log',
                    ),
                  );
                },
              ),
            ],
          ),
          body: Column(
            children: [
              if (revByCur.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: TmgColors.infoSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: TmgColors.infoSurface),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'REVENUE BY CURRENCY (SEGREGATED)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 12,
                        children: revByCur.entries
                            .map(
                              (e) => Chip(
                                label: Text(
                                  '${e.key}: ${e.value.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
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
                        selected: _categoryFilter == null,
                        label: const Text('All Changes'),
                        onSelected: (_) =>
                            setState(() => _categoryFilter = null),
                      ),
                    ),
                    for (final cat in BusinessProfileCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          selected: _categoryFilter == cat,
                          label: Text(cat.label),
                          onSelected: (_) =>
                              setState(() => _categoryFilter = cat),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: logs.isEmpty
                    ? const Center(
                        child: Text(
                          'No business profile or currency changes logged yet.',
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: logs.length,
                        itemBuilder: (context, idx) {
                          final l = logs[idx];
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    l.category ==
                                        BusinessProfileCategory.financialControl
                                    ? TmgColors.statusRed
                                    : TmgColors.primaryNavy,
                                foregroundColor: TmgColors.onBrand,
                                child: const Icon(Icons.history, size: 20),
                              ),
                              title: Text(
                                '${DateFormat('dd MMM yyyy').format(l.changedAt)} \u2022 ${l.fieldName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                '${l.oldValue ?? '(empty)'} -> ${l.newValue ?? '(empty)'}\nChanged By: ${l.changedBy} (${l.category.label})',
                              ),
                              isThreeLine: true,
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
