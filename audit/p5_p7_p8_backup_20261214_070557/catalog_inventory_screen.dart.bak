import '../../core/utils/product_photo_helper.dart';
import 'package:flutter/material.dart';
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
  String _stockFilter = 'ALL';
  int _expiryMaxDays = 30;

  @override
  Widget build(BuildContext context) {
    if (widget.store.isWorkerRole) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.lock_person, color: TmgColors.statusRed, size: 48),
              SizedBox(height: 12),
              Text('ACCESS DENIED \u2014 INVENTORY RESTRICTED', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TmgColors.statusRed)),
              SizedBox(height: 6),
              Text('Cashiers cannot view or modify stock counts or wholesale costs. Ask your Supervisor or Owner.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Colors.black54)),
            ],
          ),
        ),
      );
    }
    final biz = widget.store.activeBusiness;
    final config = (BusinessTypeConfig.configs[biz.businessType] ?? BusinessTypeConfig.configs[BusinessType.retail]!);
    final branchItems = widget.store.itemsForBranch(_selectedBranchId);
    final categorySet = <String>{'ALL', ...config.defaultCategories, ...branchItems.map((i) => i.category)};
    final activeCategory = categorySet.contains(_selectedCategory) ? _selectedCategory : 'ALL';
    final filteredItems = branchItems.where((item) {
      if (activeCategory != 'ALL' && item.category != activeCategory) return false;
      if (_stockFilter == 'LOW' && !item.isLowStock) return false;
      if (_stockFilter == 'EXPIRING' && ((item.daysUntilExpiry ?? 999) > _expiryMaxDays)) return false;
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
    final pendingRequests = widget.store.pendingStockRequestsForActiveBusiness;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (pendingRequests.isNotEmpty) ...[
          Card(
            color: Colors.amber.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('PENDING WORKER STOCK REQUESTS (${pendingRequests.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: TmgColors.primaryNavy)),
                  const SizedBox(height: 6),
                  ...pendingRequests.map((req) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('${req.itemName}: +${req.requestedQty} requested by ${req.requestedBy} (Current: ${req.currentQty})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                        TextButton(
                          onPressed: () {
                            widget.store.reviewWorkerStockRequest(requestId: req.id, decision: 'CONVERTED_TO_RESTOCK');
                            setState(() {});
                          },
                          child: const Text('Restock Now', style: TextStyle(color: TmgColors.executiveGreen, fontWeight: FontWeight.bold, fontSize: 11.5)),
                        ),
                        TextButton(
                          onPressed: () {
                            widget.store.reviewWorkerStockRequest(requestId: req.id, decision: 'REJECTED');
                            setState(() {});
                          },
                          child: const Text('Reject', style: TextStyle(color: TmgColors.statusRed, fontSize: 11.5)),
                        ),
                      ],
                    ),
                  )),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${config.itemLabel.toUpperCase()} CATALOG & STOCK', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  Text('Sector: ${config.title}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                ],
              ),
            ),
            if (widget.store.canCreateProducts)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
                onPressed: () => _showAddItemDialog(context, biz, config),
                icon: const Icon(Icons.add, size: 18),
                label: Text('+ Add ${config.itemLabel}'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          decoration: InputDecoration(
            hintText: 'Search ${config.itemLabel.toLowerCase()}, category, or scan barcode...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              tooltip: 'Scan Barcode to Search',
              onPressed: () async {
                final scanned = await showModalBottomSheet<String>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const BarcodeScannerSheet(),
                );
                if (scanned != null && scanned.isNotEmpty) {
                  setState(() => _searchQuery = scanned);
                }
              },
            ),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(label: const Text('ALL BRANCHES'), selected: _selectedBranchId == 'ALL', onSelected: (_) => setState(() => _selectedBranchId = 'ALL')),
              const SizedBox(width: 8),
              ...biz.branches.map((b) => Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(b.name), selected: _selectedBranchId == b.id, onSelected: (_) => setState(() => _selectedBranchId = b.id)))),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: categorySet.map((cat) => Padding(padding: const EdgeInsets.only(right: 6), child: FilterChip(label: Text(cat, style: const TextStyle(fontSize: 11)), selected: activeCategory == cat, onSelected: (_) => setState(() => _selectedCategory = cat)))).toList(),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: Card(color: Colors.blue, child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [const Text('CATALOG ITEMS', style: TextStyle(color: Colors.white, fontSize: 11)), Text('${branchItems.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))])))),
            const SizedBox(width: 8),
            Expanded(child: Card(color: Colors.orange, child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [const Text('LOW STOCK', style: TextStyle(color: Colors.white, fontSize: 11)), Text('$lowStockCount', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))])))),
            const SizedBox(width: 8),
            Expanded(child: Card(color: Colors.green, child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [const Text('STOCK VALUE', style: TextStyle(color: Colors.white, fontSize: 11)), Text(widget.store.formatMoney(branchItems.fold<double>(0, (s, i) => s + i.inventoryValueUGX)), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13))])))),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(label: const Text('All', style: TextStyle(fontSize: 11)), selected: _stockFilter == 'ALL', onSelected: (_) => setState(() => _stockFilter = 'ALL')),
                ChoiceChip(label: Text('Low Stock ($lowStockCount)', style: const TextStyle(fontSize: 11)), selected: _stockFilter == 'LOW', onSelected: (_) => setState(() => _stockFilter = 'LOW')),
                ChoiceChip(label: Text('Expiring <=${_expiryMaxDays}d', style: const TextStyle(fontSize: 11)), selected: _stockFilter == 'EXPIRING', onSelected: (_) => setState(() => _stockFilter = 'EXPIRING')),
              ],
            ),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, icon: Icon(Icons.view_list, size: 16)),
                ButtonSegment(value: true, icon: Icon(Icons.grid_view, size: 16)),
              ],
              selected: {widget.store.catalogIsGridView},
              onSelectionChanged: (s) => widget.store.setCatalogGridView(s.first),
            ),
          ],
        ),
        if (_stockFilter == 'EXPIRING')
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              children: [
                for (final d in [0, 7, 30, 60, 90])
                  ChoiceChip(
                    label: Text(d == 0 ? 'Expired' : '<=${d}d', style: const TextStyle(fontSize: 10.5)),
                    selected: _expiryMaxDays == d,
                    onSelected: (_) => setState(() => _expiryMaxDays = d),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        if (filteredItems.isEmpty)
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Text('No matching ${config.itemLabel.toLowerCase()}s found. Tap "+ Add ${config.itemLabel}" to register items with just Name & Price, or scan a barcode.')))
        else if (widget.store.catalogIsGridView)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 260,
              childAspectRatio: 1.25,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: filteredItems.length,
            itemBuilder: (_, idx) {
              final item = filteredItems[idx];
              final statusColor = item.isOutOfStock ? TmgColors.statusRed : item.isLowStock ? Colors.orange : TmgColors.statusGreen;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (ProductPhotoHelper.sanitizeImageSource(item.imageUrl).isNotEmpty)
                        Center(child: ProductPhotoHelper.buildThumbnail(item.imageUrl, size: 54)),
                      Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text(widget.store.formatMoney(item.sellingPriceUGX), style: const TextStyle(fontWeight: FontWeight.w900, color: TmgColors.primaryNavy, fontSize: 13.5)),
                      Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Text(item.trackStock ? '${item.stockQty} left' : 'Service', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor)),
if (item.trackStock)
TextButton(
onPressed: () => _showQuickRestockDialog(context, item, config),
child: const Text('+ Restock', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
),
],
),
],
),
),
);
},
)
else
...filteredItems.map((item) {
final days = item.daysUntilExpiry;
final isUrgent = days != null && days <= 7;
final branchName = biz.branches.firstWhere((b) => b.id == item.branchId, orElse: () => BranchModel(id: item.branchId, name: 'All Branches', openTime: '', closeTime: '', workers: [])).name;
final statusColor = item.isOutOfStock ? TmgColors.statusRed : (item.isLowStock || isUrgent) ? Colors.orange : TmgColors.statusGreen;
final stockLabel = item.trackStock ? 'Stock: ${item.stockQty} ${config.unitLabel}' : 'Open / Service Item';
return Card(
  color: item.isOutOfStock || isUrgent ? Colors.red.shade50 : null,
  child: Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProductPhotoHelper.sanitizeImageSource(item.imageUrl).isNotEmpty
                ? ProductPhotoHelper.buildThumbnail(item.imageUrl, size: 46)
                : Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(item.isOutOfStock || isUrgent ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: statusColor),
                  ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${item.name} \u2022 ${widget.store.formatMoney(item.sellingPriceUGX)}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(
                    '[$branchName \u2022 ${item.category}] $stockLabel \u2022 Sold: ${item.unitsSold}${widget.store.canViewWholesaleCosts && item.costPriceUGX > 0 ? " \u2022 Cost: ${widget.store.formatMoney(item.costPriceUGX)} \u2022 Margin: ${widget.store.formatMoney(item.unitProfitUGX)}" : ""}${item.barcode != null && item.barcode!.isNotEmpty ? " \u2022 Barcode: ${item.barcode}" : ""}${item.batchNumber != null && item.batchNumber!.isNotEmpty ? " \u2022 Batch: ${item.batchNumber}" : ""}${days != null ? " \u2022 Expires in $days day(s)" : ""}',
                    style: const TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.end,
          children: [
            OutlinedButton.icon(
              onPressed: () => _showMarketplacePublishDialog(context, item),
              icon: Icon(
                item.isPublishedToMarketplace ? Icons.storefront : Icons.storefront_outlined,
                color: item.isPublishedToMarketplace ? TmgColors.statusGreen : Colors.black54,
                size: 16,
              ),
              label: Text(item.isPublishedToMarketplace ? 'Published' : 'Marketplace', style: const TextStyle(fontSize: 11.5)),
            ),
            if (item.trackStock)
              OutlinedButton.icon(
                onPressed: () => _showQuickRestockDialog(context, item, config),
                icon: const Icon(Icons.add_box_outlined, size: 15),
                label: const Text('Restock', style: TextStyle(fontSize: 11.5)),
              ),
          ],
        ),
      ],
    ),
  ),
);
}),
],
);
}
void _showMarketplacePublishDialog(BuildContext context, CatalogItemModel item) {
  bool publish = item.isPublishedToMarketplace;
  final imgCtrl = TextEditingController(text: item.imageUrl ?? '');
  final descCtrl = TextEditingController(text: item.description ?? '');
  showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: Text('Marketplace Listing \u2022 ${item.name}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TmgColors.primaryNavy)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Private by default: Stock counts, wholesale costs, and daily sales are NEVER shown publicly.',
                style: TextStyle(fontSize: 11.5, color: Colors.black54),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('List on Public Marketplace', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: Text(publish ? 'VISIBLE to buyers (if Storefront is ON)' : 'PRIVATE \u2014 Hidden from Marketplace'),
                value: publish,
                onChanged: (v) => setD(() => publish = v),
              ),
              Row(children: [ProductPhotoHelper.buildThumbnail(imgCtrl.text, size: 52), const SizedBox(width: 8), Expanded(child: OutlinedButton.icon(onPressed: () async { final d = await ProductPhotoHelper.pickCompressedPhoto(); if (d != null) { imgCtrl.text = d; setD(() {}); } }, icon: const Icon(Icons.add_a_photo_outlined, size: 16), label: const Text('Upload Product Photo', style: TextStyle(fontSize: 12))))]),
              const SizedBox(height: 8),
              TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Product Description (Specs, size, delivery)', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(
                controller: imgCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Product Photo URL (Optional)',
                  hintText: 'https://...',
                  prefixIcon: Icon(Icons.image_outlined),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
            onPressed: () {
              widget.store.toggleProductMarketplace(
                itemId: item.id,
                publish: publish,
                imageUrl: imgCtrl.text,
                description: descCtrl.text,
              );
              Navigator.pop(ctx);
              setState(() {});
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

void _showQuickRestockDialog(BuildContext context, CatalogItemModel item, BusinessTypeConfig config) {
  final deltaQtyCtrl = TextEditingController(text: '10');
  final noteCtrl = TextEditingController();
  String selectedReason = TmgStore.stockAdjustmentReasons.first;
  String? dialogErr;
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: Text('Adjust / Restock \u2022 ${item.name}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Current Stock: ${item.stockQty} ${config.unitLabel}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              if (dialogErr != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(dialogErr!, style: const TextStyle(color: TmgColors.statusRed, fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              TextField(
                controller: deltaQtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(signed: true),
                decoration: InputDecoration(
                  labelText: 'Quantity Change (+ to Restock, - to Deduct) *',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField(
                isExpanded: true,
                initialValue: selectedReason,
                decoration: const InputDecoration(labelText: 'Adjustment Reason (Required) *', border: OutlineInputBorder(), isDense: true),
                items: TmgStore.stockAdjustmentReasons.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                onChanged: (v) { if (v != null) setD(() => selectedReason = v); },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Audit Note / Reference (Optional)', border: OutlineInputBorder(), isDense: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: TmgColors.executiveGreen, foregroundColor: Colors.white),
            onPressed: () {
              final delta = int.tryParse(deltaQtyCtrl.text.trim()) ?? 0;
              final err = widget.store.adjustStockWithAudit(
                itemId: item.id,
                deltaQty: delta,
                reason: selectedReason,
                note: noteCtrl.text.trim(),
              );
              if (err != null) {
                setD(() => dialogErr = err);
                return;
              }
              setState(() {});
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(backgroundColor: TmgColors.executiveGreen, content: Text('Updated ${item.name} (${delta > 0 ? "+$delta" : "$delta"}) \u2022 Reason: $selectedReason')),
              );
            },
            child: const Text('Save Stock Audit'),
          ),
        ],
      ),
    ),
  );
}void _showAddItemDialog(BuildContext context, BusinessModel biz, BusinessTypeConfig config) {
final nameCtrl = TextEditingController();
final sellCtrl = TextEditingController();
final customCatCtrl = TextEditingController();
final barcodeCtrl = TextEditingController();
final costCtrl = TextEditingController();
final qtyCtrl = TextEditingController(text: '10');
final batchCtrl = TextEditingController();
final expiryDaysCtrl = TextEditingController();
final addDescCtrl = TextEditingController();
final addPhotoCtrl = TextEditingController();
bool publishOnCreate = false;
String targetBranchId = _selectedBranchId == 'ALL' ? biz.branches.first.id : _selectedBranchId;
String selectedCategory = config.defaultCategories.first;
bool useCustomCategory = false;
bool showAdvanced = false;
bool trackStock = config.defaultTrackStock;
showDialog(
context: context,
builder: (ctx) => StatefulBuilder(
builder: (ctx, setDialogState) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
title: Text('+ ADD ${config.itemLabel.toUpperCase()}'),
content: SingleChildScrollView(
child: Column(
mainAxisSize: MainAxisSize.min,
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Text('QUICK SETUP (Only Name & Selling Price required � Photo Optional)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
const SizedBox(height: 8),
Row(children: [
  ProductPhotoHelper.buildThumbnail(addPhotoCtrl.text, size: 48),
  const SizedBox(width: 8),
  Expanded(
    child: OutlinedButton.icon(
      onPressed: () async {
        final d = await ProductPhotoHelper.pickCompressedPhoto();
        if (d != null) {
          addPhotoCtrl.text = d;
          setDialogState(() {});
        }
      },
      icon: const Icon(Icons.add_a_photo_outlined, size: 16),
      label: Text(
        addPhotoCtrl.text.isEmpty ? 'Add Photo (Optional � Not Needed for Services)' : 'Change Product Photo',
        style: const TextStyle(fontSize: 11.5),
      ),
    ),
  ),
]),
const SizedBox(height: 8),
DropdownButtonFormField(
      isExpanded: true,
initialValue: targetBranchId,
decoration: const InputDecoration(labelText: 'Branch', border: OutlineInputBorder(), isDense: true),
items: [
...biz.branches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))),
const DropdownMenuItem(value: 'ALL', child: Text('ALL BRANCHES (Shared Catalog)')),
],
onChanged: (v) {
if (v != null) setDialogState(() => targetBranchId = v);
},
),
const SizedBox(height: 8),
TextField(controller: nameCtrl, decoration: InputDecoration(labelText: '${config.itemLabel} Name *', border: const OutlineInputBorder(), isDense: true)),
const SizedBox(height: 8),
TextField(controller: sellCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Selling Price (${widget.store.currencyCode}) *', border: const OutlineInputBorder(), isDense: true)),
const SizedBox(height: 8),
if (!useCustomCategory)
Row(
children: [
Expanded(
child: DropdownButtonFormField(
      isExpanded: true,
initialValue: selectedCategory,
decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder(), isDense: true),
items: config.defaultCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
onChanged: (v) {
if (v != null) setDialogState(() => selectedCategory = v);
},
),
),
const SizedBox(width: 6),
TextButton(onPressed: () => setDialogState(() => useCustomCategory = true), child: const Text('+ Custom')),
],
)
else
Row(
children: [
Expanded(child: TextField(controller: customCatCtrl, decoration: const InputDecoration(labelText: 'Type Custom Category', border: OutlineInputBorder(), isDense: true))),
IconButton(icon: const Icon(Icons.list), tooltip: 'Back to Preset Categories', onPressed: () => setDialogState(() => useCustomCategory = false)),
],
),
const SizedBox(height: 8),
OutlinedButton.icon(
onPressed: () => setDialogState(() => showAdvanced = !showAdvanced),
icon: Icon(showAdvanced ? Icons.expand_less : Icons.qr_code_scanner, size: 18),
label: Text(showAdvanced ? 'Hide Barcode, Stock & Expiry' : '+ Barcode Scanner, Stock, Cost & Expiry (Optional)'),
),
if (showAdvanced) ...[
const SizedBox(height: 8),
Row(
children: [
Expanded(child: TextField(controller: barcodeCtrl, decoration: const InputDecoration(labelText: 'Barcode (Optional)', border: OutlineInputBorder(), isDense: true))),
const SizedBox(width: 6),
IconButton.filled(
style: IconButton.styleFrom(backgroundColor: TmgColors.primaryNavy),
tooltip: 'Scan Barcode with Camera / USB',
onPressed: () async {
final scanned = await showModalBottomSheet(
context: context,
isScrollControlled: true,
builder: (_) => const BarcodeScannerSheet(),
);
if (scanned != null && scanned.isNotEmpty) {
setDialogState(() => barcodeCtrl.text = scanned);
}
},
icon: const Icon(Icons.qr_code_scanner, color: Colors.white),
),
],
),
const SizedBox(height: 8),
TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Buying / Cost Price (${widget.store.currencyCode} - Optional)', border: const OutlineInputBorder(), isDense: true)),
SwitchListTile(
contentPadding: EdgeInsets.zero,
title: Text(trackStock ? 'Physical Stock (Deducts Qty on Sale)' : 'Service / Non-Stock Item (Unlimited)', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
subtitle: const Text('Turn OFF for services, consultations, delivery fees or open kitchen items', style: TextStyle(fontSize: 11)),
value: trackStock,
onChanged: (v) => setDialogState(() => trackStock = v),
),
if (trackStock) TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Opening Stock (${config.unitLabel})', border: const OutlineInputBorder(), isDense: true)),
if (config.trackBatchNumber) ...[
const SizedBox(height: 8),
TextField(controller: batchCtrl, decoration: const InputDecoration(labelText: 'Batch Number (Optional)', border: OutlineInputBorder(), isDense: true)),
],
if (config.trackExpiry) ...[
const SizedBox(height: 8),
TextField(controller: expiryDaysCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Days Until Expiry (Leave blank if none)', border: const OutlineInputBorder(), isDense: true)),
],
],
],
),
),
actions: [
TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
ElevatedButton(
style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white),
onPressed: () {
final sell = double.tryParse(sellCtrl.text) ?? 0;
if (nameCtrl.text.trim().isEmpty || sell <= 0) return;
final cost = double.tryParse(costCtrl.text) ?? 0;
final qty = int.tryParse(qtyCtrl.text) ?? 0;
final expDays = int.tryParse(expiryDaysCtrl.text);
final rawBarcode = barcodeCtrl.text.trim();
final cleanName = nameCtrl.text.trim();
final isDuplicate = widget.store.allCatalogItems.any(
  (i) =>
      i.businessId == widget.store.activeBusinessId &&
      i.branchId == targetBranchId &&
      ((rawBarcode.isNotEmpty && i.barcode == rawBarcode) ||
          i.name.trim().toLowerCase() == cleanName.toLowerCase()),
);
if (isDuplicate) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('An item with this name or barcode already exists in the selected branch.'),
      backgroundColor: Colors.orange,
    ),
  );
  return;
}
final finalCategory = useCustomCategory && customCatCtrl.text.trim().isNotEmpty ? customCatCtrl.text.trim() : selectedCategory;
widget.store.addCatalogItem(
CatalogItemModel(
id: 'itm${DateTime.now().microsecondsSinceEpoch}',
businessId: widget.store.activeBusinessId,
branchId: targetBranchId,
name: cleanName,
category: finalCategory,
barcode: rawBarcode.isEmpty ? null : rawBarcode,
costPriceUGX: cost,
sellingPriceUGX: sell,
currencyCode: widget.store.currencyCode,
trackStock: trackStock,
stockQty: trackStock ? qty : 0,
batchNumber: config.trackBatchNumber && batchCtrl.text.trim().isNotEmpty ? batchCtrl.text.trim() : null,
expiryDate: config.trackExpiry && expDays != null ? DateTime.now().add(Duration(days: expDays)) : null,
description: addDescCtrl.text.trim().isEmpty ? null : addDescCtrl.text.trim(),
imageUrl: addPhotoCtrl.text.trim().isEmpty ? null : addPhotoCtrl.text.trim(),
isPublishedToMarketplace: publishOnCreate,
),
);
Navigator.pop(ctx);
},
child: const Text('Save Item'),
),
],
),
),
);
}
}




