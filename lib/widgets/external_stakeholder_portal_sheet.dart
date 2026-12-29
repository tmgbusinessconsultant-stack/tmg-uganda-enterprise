// F4 family: docs/families/F4.md
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/currency_service.dart';
import '../services/enterprise/enterprise_p2_engine.dart';
import '../services/offline/tmg_store.dart';

import 'tmg_messenger.dart';

class ExternalStakeholderPortalSheet extends StatefulWidget {
  final TmgStore store;
  final String businessId;
  final String businessName;
  final String reportingCurrency;
  const ExternalStakeholderPortalSheet({
    super.key,
    required this.store,
    required this.businessId,
    required this.businessName,
    required this.reportingCurrency,
  });
  @override
  State<ExternalStakeholderPortalSheet> createState() =>
      _ExternalStakeholderPortalSheetState();
}

class _ExternalStakeholderPortalSheetState
    extends State<ExternalStakeholderPortalSheet> {
  int _tabIndex = 0;
  String _selectedPackType = EnterpriseP2Engine.executivePackTypes.first;
  String _selectedCadence = 'Weekly';

  @override
  Widget build(BuildContext context) {
    final docs = EnterpriseP2Engine.documentsForBusiness(widget.businessId);
    final orders = EnterpriseP2Engine.supplierOrdersForBusiness(
      widget.businessId,
      currencyCode: widget.reportingCurrency,
    );
    final packs = EnterpriseP2Engine.generatedPacksForBusiness(
      widget.businessId,
    );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.public, color: TmgColors.primaryNavy),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'EXTERNAL ECOSYSTEM PORTALS & BOARD PACKS (${widget.businessName})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Client Portal'),
                    selected: _tabIndex == 0,
                    onSelected: (_) => setState(() => _tabIndex = 0),
                  ),
                  ChoiceChip(
                    label: const Text('Supplier Portal'),
                    selected: _tabIndex == 1,
                    onSelected: (_) => setState(() => _tabIndex = 1),
                  ),
                  ChoiceChip(
                    label: const Text('Executive Packs'),
                    selected: _tabIndex == 2,
                    onSelected: (_) => setState(() => _tabIndex = 2),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_tabIndex == 0) ...[
                const Text(
                  'CLIENT PORTAL: CONTRACT SIGN-OFF, WATERMARKED DOWNLOADS & PAYMENT REFERENCES',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                ...docs.map(
                  (doc) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.watermarkText,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: TmgColors.statusRed,
                            ),
                          ),
                          Text(
                            '${doc.title} (v${doc.version})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          if (doc.clientSignedBy != null)
                            Text(
                              'Client Signed: ${doc.clientSignedBy}${doc.clientPaymentRef != null ? ' • Payment Ref: ${doc.clientPaymentRef}' : ''}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: TmgColors.statusGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: TmgColors.primaryNavy,
                                ),
                                onPressed: () {
                                  final clientCtrl = TextEditingController(
                                    text: 'Enterprise Client Representative',
                                  );
                                  final refCtrl = TextEditingController(
                                    text:
                                        'TXN-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
                                  );
                                  showDialog(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text(
                                        'Client Digital Approval & Payment Ref',
                                      ),
                                      content: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TextField(
                                            controller: clientCtrl,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'Client Signatory Name',
                                              border: OutlineInputBorder(),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          TextField(
                                            controller: refCtrl,
                                            decoration: const InputDecoration(
                                              labelText: 'Settlement / Payment Reference',
                                              border: OutlineInputBorder(),
                                            ),
                                          ),
                                        ],
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(ctx),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          onPressed: () {
                                            setState(() {
                                              EnterpriseP2Engine.recordExternalClientSignOff(
                                                docId: doc.docId,
                                                clientName:
                                                    clientCtrl.text
                                                        .trim()
                                                        .isEmpty
                                                    ? 'Client Partner'
                                                    : clientCtrl.text.trim(),
                                                paymentReference: refCtrl.text
                                                    .trim(),
                                              );
                                            });
                                            Navigator.pop(ctx);
                                          },
                                          child: const Text('Submit Approval'),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.verified_user, size: 16),
                                label: const Text(
                                  'Client Sign & Pay Ref',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: doc.guestShareToken),
                                  );
                                  TmgMessenger.info(
                                    context,
                                    'Watermarked client portal link copied!',
                                  );
                                },
                                icon: const Icon(Icons.copy, size: 16),
                                label: const Text(
                                  'Copy Portal URL',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ] else if (_tabIndex == 1) ...[
                const Text(
                  'SUPPLIER PORTAL: PURCHASE ORDERS, DELIVERIES & ON-TIME SCORECARDS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                ...orders.map(
                  (po) => Card(
                    child: ListTile(
                      title: Text(
                        '${po.poId} • ${po.supplierName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        '${po.itemSummary}\nValue: ${CurrencyService.format(po.amount, po.currencyCode)} • SLA Score: ${po.onTimeScorePercent.toStringAsFixed(1)}% • Status: ${po.status}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      isThreeLine: true,
                      trailing: po.status == 'VERIFIED'
                          ? const Chip(
                              label: Text(
                                'Verified',
                                style: TextStyle(fontSize: 11),
                              ),
                            )
                          : FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: TmgColors.statusGreen,
                              ),
                              onPressed: () {
                                setState(() {
                                  EnterpriseP2Engine.confirmSupplierDelivery(
                                    poId: po.poId,
                                    supplierName: po.supplierName,
                                  );
                                });
                              },
                              child: const Text(
                                'Confirm Delivery',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                    ),
                  ),
                ),
              ] else ...[
                const Text(
                  'EXECUTIVE PACK GENERATOR: BOARD REPORTS, WORKBOOKS & SCHEDULED DELIVERY',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedPackType,
                        decoration: const InputDecoration(
                          labelText: 'Report Pack',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: EnterpriseP2Engine.executivePackTypes
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(
                                  t,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedPackType = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedCadence,
                        decoration: const InputDecoration(
                          labelText: 'Schedule',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: EnterpriseP2Engine.executivePackCadences
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(
                                  c,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedCadence = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                  ),
                  onPressed: () {
                    final matching = widget.store.businesses
                        .where((b) => b.id == widget.businessId)
                        .toList();
                    final biz = matching.isNotEmpty
                        ? matching.first
                        : widget.store.activeBusiness;
                    setState(() {
                      EnterpriseP2Engine.generateExecutivePack(
                        business: biz,
                        allRecords: widget.store.allRecords,
                        packType: _selectedPackType,
                        scheduleCadence: _selectedCadence,
                        reportingCurrency: widget.reportingCurrency,
                        peerBusinesses: widget.store.businesses,
                      );
                    });
                  },
                  icon: const Icon(Icons.auto_awesome_motion, size: 16),
                  label: const Text('Generate & Schedule Executive Pack'),
                ),
                const SizedBox(height: 8),
                ...packs.map(
                  (p) => Card(
                    child: ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.picture_as_pdf,
                        color: TmgColors.primaryNavy,
                      ),
                      title: Text(
                        '${p.packType} (${p.scheduleCadence})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        p.generatedSummary,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
