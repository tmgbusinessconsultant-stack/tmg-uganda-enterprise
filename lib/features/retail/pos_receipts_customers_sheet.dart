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
  const PosReceiptsAndCustomersSheet({super.key, required this.store, required this.branchId});
  @override
  State<PosReceiptsAndCustomersSheet> createState() => _PosReceiptsAndCustomersSheetState();
}
class _PosReceiptsAndCustomersSheetState extends State<PosReceiptsAndCustomersSheet> {
  int _tab = 0;
  String _search = '';
  String? _selectedCustomerId;
  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');
    final receipts = widget.store.receiptsForBranch(widget.branchId).where((r) { if (_selectedCustomerId != null && r.customerId != _selectedCustomerId) return false; if (_search.trim().isEmpty) return true; final q = _search.toLowerCase(); return r.receiptNumber.toLowerCase().contains(q) || r.customerName.toLowerCase().contains(q) || (r.customerPhone ?? '').toLowerCase().contains(q); }).toList();
    final customers = widget.store.customers.where((c) { if (_search.trim().isEmpty) return true; final q = _search.toLowerCase(); return c.name.toLowerCase().contains(q) || c.phone.toLowerCase().contains(q); }).toList();
    return SizedBox(height: MediaQuery.of(context).size.height * 0.82, child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('RECEIPTS & CUSTOMER HISTORY', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))]),
      SegmentedButton<int>(segments: [ButtonSegment(value: 0, icon: const Icon(Icons.receipt), label: Text('Receipts (${receipts.length})')), ButtonSegment(value: 1, icon: const Icon(Icons.people), label: Text('Customers (${customers.length})'))], selected: {_tab}, onSelectionChanged: (s) => setState(() { _tab = s.first; if (_tab == 1) _selectedCustomerId = null; })),
      const SizedBox(height: 10),
      TextField(decoration: InputDecoration(hintText: _tab == 0 ? 'Search receipt #, customer name or phone...' : 'Search customer name or phone...', prefixIcon: const Icon(Icons.search), border: const OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => _search = v)),
      if (_selectedCustomerId != null) Padding(padding: const EdgeInsets.only(top: 6), child: ActionChip(avatar: const Icon(Icons.filter_alt_off, size: 16), label: const Text('Clear Customer Filter'), onPressed: () => setState(() => _selectedCustomerId = null))),
      const SizedBox(height: 8),
      Expanded(child: _tab == 0 ? (receipts.isEmpty ? const Center(child: Text('No POS receipts recorded yet.')) : ListView.builder(itemCount: receipts.length, itemBuilder: (_, i) { final r = receipts[i]; return Card(child: ListTile(title: Text('${r.receiptNumber} • ${fmt.format(r.finalTotalUGX)} UGX', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), subtitle: Text('${r.customerName} • ${r.paymentMethod.displayName} • ${DateFormat('dd MMM HH:mm').format(r.createdAt)}', style: const TextStyle(fontSize: 11)), trailing: Row(mainAxisSize: MainAxisSize.min, children: [IconButton(icon: const Icon(Icons.print, color: TmgColors.primaryNavy), tooltip: 'Print Receipt', onPressed: () => ReceiptPrintService.printReceiptPdf(business: widget.store.activeBusiness, receipt: r)), IconButton(icon: const Icon(Icons.visibility, color: TmgColors.statusGreen), tooltip: 'View Receipt', onPressed: () => showReceiptPreviewSheet(context, widget.store, r))]), onTap: () => showReceiptPreviewSheet(context, widget.store, r))); })) : (customers.isEmpty ? const Center(child: Text('No saved customers yet. Add customer details at POS checkout!')) : ListView.builder(itemCount: customers.length, itemBuilder: (_, i) { final c = customers[i]; return Card(child: ListTile(leading: CircleAvatar(backgroundColor: c.creditBalanceUGX > 0 ? Colors.orange : TmgColors.primaryNavy, child: Text(c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C', style: const TextStyle(color: Colors.white))), title: Text('${c.name}${c.phone.isNotEmpty ? " (${c.phone})" : ""}', style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Visits: ${c.visitCount} • Total Paid: ${fmt.format(c.totalSpentUGX)} UGX${c.creditBalanceUGX > 0 ? " • CREDIT DUE: ${fmt.format(c.creditBalanceUGX)} UGX" : ""}', style: TextStyle(fontSize: 11, color: c.creditBalanceUGX > 0 ? Colors.deepOrange : Colors.black87, fontWeight: c.creditBalanceUGX > 0 ? FontWeight.bold : FontWeight.normal)), trailing: const Icon(Icons.history), onTap: () => setState(() { _selectedCustomerId = c.id; _tab = 0; }))); }))),
    ])));
  }
}







