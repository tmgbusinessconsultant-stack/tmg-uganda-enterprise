import '../../services/customers/customer_service_hub_engine.dart';
import '../../widgets/receipt_preview_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../models/pos_receipt_model.dart';
import '../../services/exports/receipt_print_service.dart';
import '../../services/offline/tmg_store.dart';

class PosReceiptsAndCustomersSheet extends StatefulWidget {
  final TmgStore store;
  final String branchId;
  final int initialTab;
  final String initialSegment;
  const PosReceiptsAndCustomersSheet({
    super.key,
    required this.store,
    required this.branchId,
    this.initialTab = 0,
    this.initialSegment = 'ALL',
  });

  @override
  State<PosReceiptsAndCustomersSheet> createState() => _PosReceiptsAndCustomersSheetState();
}

class _PosReceiptsAndCustomersSheetState extends State<PosReceiptsAndCustomersSheet> {
  late int _tab = widget.initialTab;
  late String _segment = widget.initialSegment;
  String _search = '';
  String? _selectedCustomerId;

  int _daysOutstanding(CustomerModel c) {
    if (c.creditBalanceUGX <= 0) return 0;
    final days = DateTime.now().difference(c.lastVisitAt).inDays;
    return days < 0 ? 0 : days;
  }

  void _showBrandInteractionPolicyDialog() {
  final biz = widget.store.activeBusiness; final policy = CustomerServiceHubEngine.policyForBusiness(biz);
  final brandCtrl = TextEditingController(text: policy.brandDisplayName); final greetingCtrl = TextEditingController(text: policy.greetingTemplate); final footerCtrl = TextEditingController(text: policy.receiptFooter); final reminderCtrl = TextEditingController(text: policy.paymentReminderTemplate);
  showDialog(context: context, builder: (ctx) => AlertDialog(title: const Text('Customize Brand & Customer Wording'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: brandCtrl, decoration: const InputDecoration(labelText: 'Brand Display Name (shown on receipts & WhatsApp)', border: OutlineInputBorder(), isDense: true)), const SizedBox(height: 8), TextField(controller: greetingCtrl, decoration: const InputDecoration(labelText: 'Customer Greeting ({customer}, {brand})', border: OutlineInputBorder(), isDense: true)), const SizedBox(height: 8), TextField(controller: footerCtrl, decoration: const InputDecoration(labelText: 'Receipt Thank-You Footer', border: OutlineInputBorder(), isDense: true)), const SizedBox(height: 8), TextField(controller: reminderCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Payment Reminder Template ({amount}, {ref})', border: OutlineInputBorder(), isDense: true))])), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(style: FilledButton.styleFrom(backgroundColor: TmgColors.primaryNavy), onPressed: () { CustomerServiceHubEngine.updatePolicyForBusiness(biz: biz, brandDisplayName: brandCtrl.text, greetingTemplate: greetingCtrl.text, receiptFooter: footerCtrl.text, paymentReminderTemplate: reminderCtrl.text); Navigator.pop(ctx); setState(() {}); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Brand & customer message templates updated!'))); }, child: const Text('Save Wording'))]));
}

  String _riskLabel(CustomerModel c) {
    if (c.creditBalanceUGX <= 0) return 'Settled';
    final d = _daysOutstanding(c);
    if (d > 90) return 'High Risk (>90d)';
    if (d > 30) return 'Medium Risk (>30d)';
    return 'Low Risk';
  }

  void _showCollectCreditDialog(CustomerModel cust) {
    final amountCtrl = TextEditingController(text: cust.creditBalanceUGX.toStringAsFixed(0));
    String? inlineError;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          title: Text('Collect Credit \u2022 ${cust.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Outstanding Credit Balance: ${widget.store.formatMoney(cust.creditBalanceUGX)}',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.deepOrange),
              ),
              const SizedBox(height: 4),
              Text(
                'Days Outstanding: ${_daysOutstanding(cust)}d \u2022 Risk: ${_riskLabel(cust)}',
                style: const TextStyle(fontSize: 11.5, color: Colors.black54),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount Paid Now (${widget.store.currencyCode})',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              if (inlineError != null) ...[
                const SizedBox(height: 8),
                Text(inlineError!, style: const TextStyle(color: TmgColors.statusRed, fontWeight: FontWeight.bold, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.executiveGreen, foregroundColor: Colors.white),
              onPressed: () {
                final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                final err = widget.store.recordCreditRepayment(
                  customerId: cust.id,
                  amountUGX: amt,
                  branchId: widget.branchId,
                  collectedBy: widget.store.loggedInUserName,
                );
                if (err != null) {
                  setDialogState(() => inlineError = err);
                  return;
                }
                final receipt = widget.store.lastCreditCollectionReceipt;
                Navigator.pop(ctx);
                setState(() {});
                if (receipt != null) {
                  showReceiptPreviewSheet(context, widget.store, receipt);
                }
              },
              child: const Text('Confirm & Issue Receipt'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final receipts = widget.store.receiptsForBranch(widget.branchId).where((r) {
      if (_selectedCustomerId != null && r.customerId != _selectedCustomerId) return false;
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return r.receiptNumber.toLowerCase().contains(q) ||
          r.customerName.toLowerCase().contains(q) ||
          (r.customerPhone ?? '').toLowerCase().contains(q);
    }).toList();

    final baseCustomers = widget.branchId == 'ALL'
        ? widget.store.customers
        : widget.store.customers.where((c) {
            final branchCustIds = widget.store
                .receiptsForBranch(widget.branchId)
                .map((r) => r.customerId)
                .whereType<String>()
                .toSet();
            return branchCustIds.contains(c.id) || widget.store.receiptsForCustomer(c.id).isEmpty;
          }).toList();

    final customers = baseCustomers.where((c) {
      if (_segment == 'DUE' && c.creditBalanceUGX <= 0) return false;
      if (_segment == 'HIGH_RISK' && (c.creditBalanceUGX <= 0 || _daysOutstanding(c) <= 30)) return false;
      if (_segment == 'OVERDUE_90' && (c.creditBalanceUGX <= 0 || _daysOutstanding(c) <= 90)) return false;
      if (_segment == 'VIP' && c.visitCount < 5) return false;
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return c.name.toLowerCase().contains(q) || c.phone.toLowerCase().contains(q);
    }).toList();

    final debtorCount = baseCustomers.where((c) => c.creditBalanceUGX > 0).length;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(child: Text('RECEIPTS & CUSTOMER CREDIT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
                if (widget.store.currentUserRole != 'WORKER')
                  TextButton.icon(onPressed: _showBrandInteractionPolicyDialog, icon: const Icon(Icons.edit_note, size: 17), label: const Text('Brand Wording', style: TextStyle(fontSize: 11.5))),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, icon: const Icon(Icons.receipt), label: Text('Receipts (${receipts.length})')),
                ButtonSegment(value: 1, icon: const Icon(Icons.people), label: Text('Customers & Credit ($debtorCount due)')),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() {
                _tab = s.first;
                if (_tab == 1) _selectedCustomerId = null;
              }),
            ),
            const SizedBox(height: 10),
            TextField(
              decoration: InputDecoration(
                hintText: _tab == 0 ? 'Search receipt #, customer or phone...' : 'Search customer name or phone...',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
            if (_tab == 1) ...[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final seg in [
                      ['ALL', 'All Customers'],
                      ['DUE', 'Credit Due ($debtorCount)'],
                      ['HIGH_RISK', 'High Risk (>30d)'],
                      ['OVERDUE_90', 'Overdue (>90d)'],
                      ['VIP', 'VIP Customers'],
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          selected: _segment == seg[0],
                          label: Text(seg[1], style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          onSelected: (_) => setState(() => _segment = seg[0]),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (_selectedCustomerId != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: ActionChip(
                  avatar: const Icon(Icons.filter_alt_off, size: 16),
                  label: const Text('Clear Customer Filter'),
                  onPressed: () => setState(() => _selectedCustomerId = null),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
child: _tab == 0
? (receipts.isEmpty
? const Center(child: Text('No POS receipts recorded yet.'))
: ListView.builder(
itemCount: receipts.length,
itemBuilder: (context, i) {
final r = receipts[i];
return Card(
child: ListTile(
title: Text('${r.receiptNumber} \u2022 ${widget.store.formatMoney(r.finalTotalUGX)}',
style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
subtitle: Text(
'${r.customerName} \u2022 ${r.paymentMethod.displayName} \u2022 ${DateFormat('dd MMM HH:mm').format(r.createdAt)}',
style: const TextStyle(fontSize: 11)),
trailing: Row(
mainAxisSize: MainAxisSize.min,
children: [
IconButton(
icon: const Icon(Icons.print, color: TmgColors.primaryNavy),
tooltip: 'Print Receipt',
onPressed: () => ReceiptPrintService.printReceiptPdf(
business: widget.store.activeBusiness, receipt: r),
),
IconButton(
icon: const Icon(Icons.visibility, color: TmgColors.statusGreen),
tooltip: 'View Receipt',
onPressed: () => showReceiptPreviewSheet(context, widget.store, r),
),
],
),
onTap: () => showReceiptPreviewSheet(context, widget.store, r),
),
);
},
))
: (customers.isEmpty
? const Center(child: Text('No matching customers in this filter.'))
: ListView.builder(
itemCount: customers.length,
itemBuilder: (_, i) {
final c = customers[i];
final daysOut = _daysOutstanding(c);
final risk = _riskLabel(c);
return Card(
color: c.creditBalanceUGX > 0 ? const Color(0xFFFFF8E1) : null,
child: ListTile(
leading: CircleAvatar(
backgroundColor: c.creditBalanceUGX > 0 ? Colors.deepOrange : TmgColors.primaryNavy,
child: Text(c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C',
style: const TextStyle(color: Colors.white)),
),
title: Text('${c.name}${c.phone.isNotEmpty ? " (${c.phone})" : ""}',
style: const TextStyle(fontWeight: FontWeight.bold)),
subtitle: Text(
c.creditBalanceUGX > 0
? 'Balance: ${widget.store.formatMoney(c.creditBalanceUGX)} \u2022 Outstanding: ${daysOut}d \u2022 Risk: $risk\nLast Visit: ${DateFormat('dd MMM yyyy').format(c.lastVisitAt)} \u2022 Total Paid: ${widget.store.formatMoney(c.totalSpentUGX)}'
: 'Visits: ${c.visitCount} \u2022 Total Paid: ${widget.store.formatMoney(c.totalSpentUGX)} \u2022 Status: Settled',
style: TextStyle(
fontSize: 11.5,
color: c.creditBalanceUGX > 0 ? Colors.deepOrange.shade900 : Colors.black87,
fontWeight: c.creditBalanceUGX > 0 ? FontWeight.bold : FontWeight.normal,
),
),
isThreeLine: c.creditBalanceUGX > 0,
trailing: c.creditBalanceUGX > 0
? ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: TmgColors.executiveGreen,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
),
onPressed: () => _showCollectCreditDialog(c),
icon: const Icon(Icons.payments, size: 15),
label: const Text('Collect', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
)
: const Icon(Icons.history),
onTap: () => setState(() {
_selectedCustomerId = c.id;
_tab = 0;
}),
),
);
},
)),
),
],
),
),
);
}
}

