import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/v4_sectors_model.dart';
import '../../services/offline/tmg_store.dart';

class TradeWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  final String title;
  const TradeWorkspaceScreen({
    super.key,
    required this.store,
    this.title = 'Trade',
  });
  @override
  State<TradeWorkspaceScreen> createState() => _State();
}

class _State extends State<TradeWorkspaceScreen> {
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
        final open = store.quotations.where((q) => q.isOpen).toList();
        final quoteValue = open.fold(0.0, (a, q) => a + q.total);
        final debtors = store.creditCustomers;
        final owed = debtors.fold(0.0, (a, c) => a + c.creditBalance);
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: Text(
              widget.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          floatingActionButton: _tab == 0
              ? FloatingActionButton.extended(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: TmgColors.onBrand,
                  onPressed: _addQuote,
                  icon: const Icon(Icons.add),
                  label: const Text('New Quote'),
                )
              : null,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _kpi('Open quotes', '${open.length}'),
                    _kpi('Quote value', store.formatMoney(quoteValue)),
                    _kpi('Debtors', '${debtors.length}'),
                    _kpi('Credit owed', store.formatMoney(owed)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Quotations')),
                    ButtonSegment(value: 1, label: Text('Credit Book')),
                    ButtonSegment(value: 2, label: Text('Summary')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 0
                    ? _quotes()
                    : _tab == 1
                    ? _credit()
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

  Widget _quotes() {
    final list = store.quotations;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No quotations yet.\nTap New Quote for the first customer quote.',
          textAlign: TextAlign.center,
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final q = list[i];
        return Card(
          child: ListTile(
            leading: Icon(
              Icons.request_quote,
              color: q.status == 'accepted'
                  ? TmgColors.statusGreen
                  : TmgColors.accentGold,
            ),
            title: Text(
              '${q.customerName} (${q.quoteNo})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${q.status.toUpperCase()}'
              '${q.validUntil.isEmpty ? '' : ' - valid ${q.validUntil}'}'
              '${q.itemsText.isEmpty ? '' : '\n${q.itemsText}'}',
            ),
            isThreeLine: true,
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  store.formatMoney(q.total),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  q.balance > 0
                      ? 'bal ${store.formatMoney(q.balance)}'
                      : 'PAID',
                  style: TextStyle(
                    fontSize: 11,
                    color: q.balance > 0
                        ? TmgColors.statusRed
                        : TmgColors.statusGreen,
                  ),
                ),
              ],
            ),
            onTap: () => _quoteDetail(q),
          ),
        );
      },
    );
  }

  Widget _credit() {
    final list = [...store.creditCustomers]
      ..sort((a, b) => b.creditBalance.compareTo(a.creditBalance));
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No credit owed. All customers cleared.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final c = list[i];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.person, color: TmgColors.statusRed),
            title: Text(
              c.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${c.phone}\nSpent ${store.formatMoney(c.totalSpent)}',
            ),
            isThreeLine: true,
            trailing: Text(
              store.formatMoney(c.creditBalance),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: TmgColors.statusRed,
              ),
            ),
            onTap: () => _repay(c.id, c.name, c.creditBalance, c.phone),
          ),
        );
      },
    );
  }

  Widget _summary() {
    final accepted = store.quotations
        .where((q) => q.status == 'accepted')
        .length;
    final deposits = store.quotations.fold(0.0, (a, q) => a + q.depositPaid);
    final rows = <String, String>{
      'Total quotes': '${store.quotations.length}',
      'Accepted': '$accepted',
      'Deposits held': store.formatMoney(deposits),
      'Customers': '${store.customers.length}',
      'Receipts': '${store.receipts.length}',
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
    int lines = 1,
  }) => TextField(
    controller: c,
    maxLines: lines,
    keyboardType: number ? TextInputType.number : TextInputType.text,
    decoration: InputDecoration(labelText: label),
  );

  void _addQuote() {
    final customer = TextEditingController();
    final phone = TextEditingController();
    final items = TextEditingController();
    final total = TextEditingController();
    final deposit = TextEditingController(text: '0');
    final valid = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Quotation'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(customer, 'Customer *'),
              _field(phone, 'Phone'),
              _field(items, 'Items (one per line)', lines: 3),
              _field(total, 'Total *', number: true),
              _field(deposit, 'Deposit', number: true),
              _field(valid, 'Valid until (2026-01-15)'),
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
              final err = store.addQuotation(
                customerName: customer.text,
                customerPhone: phone.text,
                itemsText: items.text,
                total: double.tryParse(total.text) ?? 0,
                depositPaid: double.tryParse(deposit.text) ?? 0,
                validUntil: valid.text,
              );
              Navigator.pop(ctx);
              _msg(err, 'Quotation created');
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<void> _whatsapp(String phone, String msg) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: digits.isEmpty ? '' : '/$digits',
      queryParameters: {'text': msg},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      _msg(null, 'Message prepared');
    }
  }

  void _quoteDetail(QuotationModel q) {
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
                '${q.customerName} (${q.quoteNo})',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${q.status.toUpperCase()}\n${q.itemsText}\n'
                'Total ${store.formatMoney(q.total)} '
                'Deposit ${store.formatMoney(q.depositPaid)} '
                'Balance ${store.formatMoney(q.balance)}',
              ),
              const SizedBox(height: 10),
              _field(pay, 'Add deposit', number: true),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton(
                    onPressed: () {
                      final err = store.updateQuotation(
                        q.id,
                        addDeposit: double.tryParse(pay.text) ?? 0,
                      );
                      Navigator.pop(ctx);
                      _msg(err, 'Deposit recorded');
                    },
                    child: const Text('Save deposit'),
                  ),
                  if (q.status == 'draft')
                    ElevatedButton(
                      onPressed: () {
                        store.updateQuotation(q.id, status: 'sent');
                        Navigator.pop(ctx);
                        _msg(null, 'Marked sent');
                      },
                      child: const Text('Mark sent'),
                    ),
                  if (q.status == 'sent')
                    ElevatedButton(
                      onPressed: () {
                        store.updateQuotation(q.id, status: 'accepted');
                        Navigator.pop(ctx);
                        _msg(null, 'Accepted');
                      },
                      child: const Text('Mark accepted'),
                    ),
                  OutlinedButton(
                    onPressed: () => _whatsapp(
                      q.customerPhone,
                      'Quotation ${q.quoteNo}\n${q.itemsText}\n'
                      'Total: ${store.formatMoney(q.total)}\n'
                      'Balance: ${store.formatMoney(q.balance)}'
                      '${q.validUntil.isEmpty ? '' : '\nValid until ${q.validUntil}'}',
                    ),
                    child: const Text('WhatsApp quote'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _repay(String id, String name, double owed, String phone) {
    final amount = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Owes ${store.formatMoney(owed)}'),
            _field(amount, 'Repayment *', number: true),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Back'),
          ),
          OutlinedButton(
            onPressed: () => _whatsapp(
              phone,
              'Hello $name, friendly reminder: balance '
              '${store.formatMoney(owed)}. Thank you.',
            ),
            child: const Text('WhatsApp'),
          ),
          ElevatedButton(
            onPressed: () {
              final err = store.recordCreditRepayment(
                customerId: id,
                amountUGX: double.tryParse(amount.text) ?? 0,
              );
              Navigator.pop(ctx);
              _msg(err, 'Repayment recorded');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
