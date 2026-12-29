// F9 family: docs/families/F9.md
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/offline/tmg_store.dart';
import '../services/subscription_billing_center_engine.dart';
import 'subscription_upgrade_dialog.dart';

class BillingCenterScreen extends StatefulWidget {
  final TmgStore store;
  const BillingCenterScreen({super.key, required this.store});

  @override
  State<BillingCenterScreen> createState() => _BillingCenterScreenState();
}

class _BillingCenterScreenState extends State<BillingCenterScreen> {
  String _filter = 'ALL';
  List<BillingLedgerDocument> _docs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final items =
        await SubscriptionBillingCenterEngine.listDocumentsForBusiness(
          widget.store.activeBusiness,
        );
    if (!mounted) return;
    setState(() {
      _docs = items;
      _loading = false;
    });
  }

  Future<void> _issueDocument(BillingDocumentType type) async {
    final biz = widget.store.activeBusiness;
    final amount = biz.monthlyFeeUGX > 0 ? biz.monthlyFeeUGX : 29.0;
    await SubscriptionBillingCenterEngine.createDocument(
      biz: biz,
      type: type,
      grossAmount: amount,
      customCurrency: biz.currencyCode,
    );
    await _load();
  }

  Future<void> _previewPdf(BillingLedgerDocument doc) async {
    final bytes = await SubscriptionBillingCenterEngine.buildPdfBytes(doc);
    await Printing.layoutPdf(
      name: '${doc.documentNumber}.pdf',
      onLayout: (format) async => bytes,
    );
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final filtered = _filter == 'ALL'
        ? _docs
        : _docs.where((d) => d.type.code == _filter).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'TMG Enterprise - Billing & Tax Invoices',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
            tooltip: 'Refresh Ledger',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.receipt_long,
                        color: TmgColors.primaryNavy,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${biz.businessName.trim().isNotEmpty ? biz.businessName.trim() : biz.bossName} - ${biz.planName}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.accentGold,
                          foregroundColor: TmgColors.textPrimary,
                        ),
                        onPressed: () => showSubscriptionUpgradeDialog(
                          context: context,
                          currencyCode: biz.currencyCode,
                        ),
                        child: const Text(
                          'Upgrade Plan',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Monthly Rate: ${widget.store.formatMoney(biz.monthlyFeeUGX)} | Paid: ${widget.store.formatMoney(biz.amountPaidUGX)} | Balance: ${widget.store.formatMoney(biz.balanceRemainingUGX)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: TmgColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () =>
                            _issueDocument(BillingDocumentType.taxInvoice),
                        icon: const Icon(Icons.description_outlined, size: 16),
                        label: const Text(
                          'Generate Tax Invoice',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _issueDocument(BillingDocumentType.receipt),
                        icon: const Icon(Icons.verified_outlined, size: 16),
                        label: const Text(
                          'Issue Receipt',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _issueDocument(BillingDocumentType.payoutStatement),
                        icon: const Icon(Icons.account_balance, size: 16),
                        label: const Text(
                          'Payout Statement',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: [
              for (final entry in const [
                ('ALL', 'All Records'),
                ('TAX_INVOICE', 'Tax Invoices'),
                ('RECEIPT', 'Receipts'),
                ('CREDIT_NOTE', 'Credit Notes'),
                ('PAYOUT_STATEMENT', 'Payout Statements'),
              ])
                ChoiceChip(
                  label: Text(entry.$2, style: const TextStyle(fontSize: 11)),
                  selected: _filter == entry.$1,
                  onSelected: (selected) => setState(() => _filter = entry.$1),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (filtered.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No billing records in this category yet. Click "Generate Tax Invoice" or "Issue Receipt" above to create an official PDF record.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: TmgColors.textSecondary,
                  ),
                ),
              ),
            )
          else
            ...filtered.map((doc) {
              final fmt = NumberFormat('#,##0.00');
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(
                    Icons.picture_as_pdf,
                    color: TmgColors.primaryNavy,
                  ),
                  title: Text(
                    '${doc.documentNumber} - ${doc.type.label}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    '${DateFormat('yyyy-MM-dd').format(doc.issuedAtUtc)} | ${doc.currencyCode} ${fmt.format(doc.totalAmount)} (Tax: ${fmt.format(doc.taxAmount)}) | ${doc.status}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: ElevatedButton.icon(
                    onPressed: () => _previewPdf(doc),
                    icon: const Icon(Icons.download, size: 16),
                    label: const Text('PDF', style: TextStyle(fontSize: 12)),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
