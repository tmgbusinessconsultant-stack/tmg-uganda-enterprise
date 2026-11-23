import 'package:material_ui/material_ui.dart';
import '../../core/constants/business_types.dart';
import '../../core/theme/app_theme.dart';
import '../../models/business_model.dart';
import '../../models/catalog_item_model.dart';
import '../../services/offline/tmg_store.dart';
import '../../widgets/barcode_scanner_sheet.dart';
class CatalogInventoryScreen extends StatefulWidget {
  final TmgStore store;
  const CatalogInventoryScreen({super.key, required this.store});
  @override
  State<CatalogInventoryScreen> createState() => _CatalogInventoryScreenState();
}
class _CatalogInventoryScreenState extends State<CatalogInventoryScreen> {
  String _selectedBranchId = 'ALL';
  String _selectedCategory = 'ALL';
  String _searchQuery = '';
  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final config = BusinessTypeConfig.configs[biz.businessType]!;
        final branchItems = widget.store.itemsForBranch(_selectedBranchId);
    final categorySet = <String>{'ALL', ...config.defaultCategories, ...branchItems.map((i) => i.category)};
    final activeCategory = categorySet.contains(_selectedCategory) ? _selectedCategory : 'ALL';
    final filteredItems = branchItems.where((item) {
      if (activeCategory != 'ALL' && item.category != activeCategory) return false;
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final matchName = item.name.toLowerCase().contains(q);
        final matchCode = (item.barcode ?? '').toLowerCase().contains(q);
        final matchCat = item.category.toLowerCase().contains(q);
        if (!matchName && !matchCode && !matchCat) return false;
      }
      return true;
    }).toList();
    final lowStockCount = branchItems.where((i) => i.isLowStock).length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${config.itemLabel.toUpperCase()} CATALOG & STOCK', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)), Text('Sector: ${config.title}', style: const TextStyle(fontSize: 11, color: Colors.black54))])),
            ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white), onPressed: () => _showAddItemDialog(context, biz, config), icon: const Icon(Icons.add, size: 18), label: Text('+ Add ${config.itemLabel}')),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          decoration: InputDecoration(hintText: 'Search ${config.itemLabel.toLowerCase()}, category, or scan barcode...', prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(icon: const Icon(Icons.qr_code_scanner), tooltip: 'Scan Barcode to Search', onPressed: () async { final scanned = await showModalBottomSheet<String>(context: context, isScrollControlled: true, builder: (_) => const BarcodeScannerSheet()); if (scanned != null && scanned.isNotEmpty) { setState(() => _searchQuery = scanned); } }), border: const OutlineInputBorder(), isDense: true),
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [ChoiceChip(label: const Text('ALL BRANCHES'), selected: _selectedBranchId == 'ALL', onSelected: (_) => setState(() => _selectedBranchId = 'ALL')), const SizedBox(width: 8), ...biz.branches.map((b) => Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(b.name), selected: _selectedBranchId == b.id, onSelected: (_) => setState(() => _selectedBranchId = b.id))))])),
        const SizedBox(height: 6),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: categorySet.map((cat) => Padding(padding: const EdgeInsets.only(right: 6), child: FilterChip(label: Text(cat, style: const TextStyle(fontSize: 11)), selected: activeCategory == cat, onSelected: (_) => setState(() => _selectedCategory = cat)))).toList())),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: Card(color: Colors.blue, child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [const Text('CATALOG ITEMS', style: TextStyle(color: Colors.white, fontSize: 11)), Text('${branchItems.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))])))), const SizedBox(width: 8), Expanded(child: Card(color: Colors.orange, child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [const Text('LOW STOCK', style: TextStyle(color: Colors.white, fontSize: 11)), Text('$lowStockCount', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))])))), const SizedBox(width: 8), Expanded(child: Card(color: Colors.green, child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [const Text('STOCK VALUE', style: TextStyle(color: Colors.white, fontSize: 11)), Text(widget.store.formatMoney(branchItems.fold<double>(0, (s, i) => s + i.inventoryValueUGX)), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13))]))))]),
        const SizedBox(height: 10),
        if (filteredItems.isEmpty) Card(child: Padding(padding: const EdgeInsets.all(16), child: Text('No matching ${config.itemLabel.toLowerCase()}s found. Tap "+ Add ${config.itemLabel}" to register items with just Name & Price, or scan a barcode.')))
        else ...filteredItems.map((item) {
          final days = item.daysUntilExpiry;
          final isUrgent = days != null && days <= 7;
          final branchName = biz.branches.firstWhere((b) => b.id == item.branchId, orElse: () => BranchModel(id: item.branchId, name: 'All Branches', openTime: '', closeTime: '', workers: [])).name;
          final statusColor = item.isOutOfStock ? TmgColors.statusRed : (item.isLowStock || isUrgent) ? Colors.orange : TmgColors.statusGreen;
          final stockLabel = item.trackStock ? 'Stock: ${item.stockQty} ${config.unitLabel}' : 'Open / Service Item';
          return Card(color: item.isOutOfStock || isUrgent ? Colors.red.shade50 : null, child: ListTile(leading: Icon(item.isOutOfStock || isUrgent ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: statusColor), title: Text('${item.name} • ${widget.store.formatMoney(item.sellingPriceUGX)}', style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('[$branchName • ${item.category}] $stockLabel • Sold: ${item.unitsSold}${item.costPriceUGX > 0 ? " • Margin: ${widget.store.formatMoney(item.unitProfitUGX)}" : ""}${item.barcode != null && item.barcode!.isNotEmpty ? " • Barcode: ${item.barcode}" : ""}${item.batchNumber != null && item.batchNumber!.isNotEmpty ? " • Batch: ${item.batchNumber}" : ""}${days != null ? " • Expires in $days day(s)" : ""}')));
        }),
      ],
    );
  }
  void _showAddItemDialog(BuildContext context, BusinessModel biz, BusinessTypeConfig config) {
    final nameCtrl = TextEditingController();
    final sellCtrl = TextEditingController();
    final customCatCtrl = TextEditingController();
    final barcodeCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '10');
    final batchCtrl = TextEditingController();
    final expiryDaysCtrl = TextEditingController();
    String targetBranchId = _selectedBranchId == 'ALL' ? biz.branches.first.id : _selectedBranchId;
    String selectedCategory = config.defaultCategories.first;
    bool useCustomCategory = false;
    bool showAdvanced = false;
    bool trackStock = config.defaultTrackStock;
    showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialogState) => AlertDialog(
      title: Text('+ ADD ${config.itemLabel.toUpperCase()}'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('QUICK SETUP (Only Name & Selling Price required)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
        const SizedBox(height: 8),
        DropdownButtonFormField(initialValue: targetBranchId, decoration: const InputDecoration(labelText: 'Branch', border: OutlineInputBorder(), isDense: true), items: [...biz.branches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))), const DropdownMenuItem(value: 'ALL', child: Text('ALL BRANCHES (Shared Catalog)'))], onChanged: (v) { if (v != null) setDialogState(() => targetBranchId = v); }),
        const SizedBox(height: 8),
        TextField(controller: nameCtrl, decoration: InputDecoration(labelText: '${config.itemLabel} Name *', border: const OutlineInputBorder(), isDense: true)),
        const SizedBox(height: 8),
        TextField(controller: sellCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Selling Price (${widget.store.currencyCode}) *', border: const OutlineInputBorder(), isDense: true)),
        const SizedBox(height: 8),
        if (!useCustomCategory) Row(children: [Expanded(child: DropdownButtonFormField(initialValue: selectedCategory, decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder(), isDense: true), items: config.defaultCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(), onChanged: (v) { if (v != null) setDialogState(() => selectedCategory = v); })), const SizedBox(width: 6), TextButton(onPressed: () => setDialogState(() => useCustomCategory = true), child: const Text('+ Custom'))])
        else Row(children: [Expanded(child: TextField(controller: customCatCtrl, decoration: const InputDecoration(labelText: 'Type Custom Category', border: OutlineInputBorder(), isDense: true))), IconButton(icon: const Icon(Icons.list), tooltip: 'Back to Preset Categories', onPressed: () => setDialogState(() => useCustomCategory = false))]),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () => setDialogState(() => showAdvanced = !showAdvanced), icon: Icon(showAdvanced ? Icons.expand_less : Icons.qr_code_scanner, size: 18), label: Text(showAdvanced ? 'Hide Barcode, Stock & Expiry' : '+ Barcode Scanner, Stock, Cost & Expiry (Optional)')),
        if (showAdvanced) ...[
          const SizedBox(height: 8),
          Row(children: [Expanded(child: TextField(controller: barcodeCtrl, decoration: const InputDecoration(labelText: 'Barcode (Optional)', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 6), IconButton.filled(style: IconButton.styleFrom(backgroundColor: TmgColors.primaryNavy), tooltip: 'Scan Barcode with Camera / USB', onPressed: () async { final scanned = await showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const BarcodeScannerSheet()); if (scanned != null && scanned.isNotEmpty) { setDialogState(() => barcodeCtrl.text = scanned); } }, icon: const Icon(Icons.qr_code_scanner, color: Colors.white))]),
          const SizedBox(height: 8),
          TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Buying / Cost Price (${widget.store.currencyCode} - Optional)', border: const OutlineInputBorder(), isDense: true)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Track Stock Quantity Countdown', style: TextStyle(fontSize: 13)), subtitle: const Text('Turn OFF for services or open kiosk items', style: TextStyle(fontSize: 11)), value: trackStock, onChanged: (v) => setDialogState(() => trackStock = v)),
          if (trackStock) TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Opening Stock (${config.unitLabel})', border: const OutlineInputBorder(), isDense: true)),
          if (config.trackBatchNumber) ...[const SizedBox(height: 8), TextField(controller: batchCtrl, decoration: const InputDecoration(labelText: 'Batch Number (Optional)', border: OutlineInputBorder(), isDense: true))],
          if (config.trackExpiry) ...[const SizedBox(height: 8), TextField(controller: expiryDaysCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Days Until Expiry (Leave blank if none)', border: OutlineInputBorder(), isDense: true))],
        ],
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white), onPressed: () { final sell = double.tryParse(sellCtrl.text) ?? 0; if (nameCtrl.text.trim().isEmpty || sell <= 0) return; final cost = double.tryParse(costCtrl.text) ?? 0; final qty = int.tryParse(qtyCtrl.text) ?? 0; final expDays = int.tryParse(expiryDaysCtrl.text); final rawBarcode = barcodeCtrl.text.trim(); final finalCategory = useCustomCategory && customCatCtrl.text.trim().isNotEmpty ? customCatCtrl.text.trim() : selectedCategory; widget.store.addCatalogItem(CatalogItemModel(id: 'itm_${DateTime.now().microsecondsSinceEpoch}', branchId: targetBranchId, name: nameCtrl.text.trim(), category: finalCategory, barcode: rawBarcode.isEmpty ? null : rawBarcode, costPriceUGX: cost, sellingPriceUGX: sell, trackStock: trackStock, stockQty: trackStock ? qty : 0, batchNumber: config.trackBatchNumber && batchCtrl.text.trim().isNotEmpty ? batchCtrl.text.trim() : null, expiryDate: config.trackExpiry && expDays != null ? DateTime.now().add(Duration(days: expDays)) : null)); Navigator.pop(ctx); }, child: const Text('Save Item'))],
    )));
  }
}











