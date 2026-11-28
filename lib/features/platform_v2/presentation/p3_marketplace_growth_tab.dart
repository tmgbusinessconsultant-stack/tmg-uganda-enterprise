import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/config/market_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_service.dart';
import '../../../firebase_options.dart';
import '../../../models/business_model.dart';
import '../../../services/offline/tmg_store.dart';
import '../../ai_center/domain/document_permissions.dart';

class PublicMarketplaceListing {
  final String listingId;
  final String businessId;
  final String productId;
  final String productName;
  final String category;
  final double price;
  final String currency;
  final String imageUrl;
  final bool isAvailable;
  final String businessName;
  final String locationText;
  final String whatsappPhone;
  final String websiteUrl;

    final String updatedAtUtc;

  const PublicMarketplaceListing({
    required this.listingId,
    required this.businessId,
    required this.productId,
    required this.productName,
    required this.category,
    required this.price,
    required this.currency,
    this.imageUrl = '',
    this.isAvailable = true,
    required this.businessName,
    required this.locationText,
    required this.whatsappPhone,
    this.websiteUrl = '',
    this.updatedAtUtc = '',
  });

  static String sanitizeWebsiteUrl(String? raw) {
    final clean = (raw ?? '').trim();
    if (clean.isEmpty) return '';
    final uri = Uri.tryParse(clean);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.contains('.')) {
      return clean;
    }
    if (!clean.contains('://') && clean.contains('.') && !clean.contains(' ')) {
      final withHttps = Uri.tryParse('https://$clean');
      if (withHttps != null && withHttps.host.contains('.')) return 'https://$clean';
    }
    return '';
  }

  /// Hardening 9: Single central whitelist mapper \u2014 zero private business/stock/cost fields allowed
  factory PublicMarketplaceListing.fromBusinessAndProduct({
    required BusinessModel biz,
    required dynamic item,
    String? updatedAtUtc,
  }) {
    final lid = '${biz.id}_${item.id}';
    return PublicMarketplaceListing(
      listingId: lid,
      businessId: biz.id,
      productId: item.id as String,
      productName: (item.name as String).trim(),
      category: (item.category as String).trim(),
      price: (item.sellingPriceUGX as num).toDouble(),
      currency: biz.currencyCode,
      imageUrl: sanitizeWebsiteUrl(item.imageUrl as String?),
      isAvailable: !(item.isOutOfStock as bool),
      businessName: biz.bossName.trim(),
      locationText: (biz.locationText ?? '').trim().isNotEmpty
          ? biz.locationText!.trim()
          : (biz.branches.isNotEmpty ? biz.branches.first.name : ''),
      whatsappPhone: (biz.whatsappPhone ?? '').trim().isNotEmpty ? biz.whatsappPhone!.trim() : biz.phone.trim(),
      websiteUrl: sanitizeWebsiteUrl(biz.publicWebsiteUrl),
      updatedAtUtc: updatedAtUtc ?? DateTime.now().toUtc().toIso8601String(),
    );
  }

  Map<String, dynamic> toPublicMap() => {
        'listingId': listingId,
        'businessId': businessId,
        'productId': productId,
        'productName': productName,
        'category': category,
        'price': price,
        'currency': currency,
        'imageUrl': imageUrl,
        'isAvailable': isAvailable,
        'businessName': businessName,
        'locationText': locationText,
        'whatsappPhone': whatsappPhone,
        'websiteUrl': websiteUrl,
        'updatedAtUtc': updatedAtUtc,
      };

  factory PublicMarketplaceListing.fromMap(String id, Map<String, dynamic> m) {
    return PublicMarketplaceListing(
      listingId: id,
      businessId: (m['businessId'] ?? '').toString(),
      productId: (m['productId'] ?? '').toString(),
      productName: (m['productName'] ?? '').toString(),
      category: (m['category'] ?? 'General').toString(),
      price: (m['price'] as num?)?.toDouble() ?? 0,
      currency: (m['currency'] ?? 'UGX').toString(),
      imageUrl: (m['imageUrl'] ?? '').toString(),
      isAvailable: m['isAvailable'] != false,
      businessName: (m['businessName'] ?? '').toString(),
      locationText: (m['locationText'] ?? '').toString(),
      whatsappPhone: (m['whatsappPhone'] ?? '').toString(),
      websiteUrl: sanitizeWebsiteUrl((m['websiteUrl'] ?? '').toString()),
      updatedAtUtc: (m['updatedAtUtc'] ?? m['publishedAt'] ?? '').toString(),
    );
  }
}

class P3MarketplaceGrowthTab extends StatefulWidget {
  final TmgStore store;
  final TmgUserContext user;
  final MarketConfig market;
  final VoidCallback onDocumentCloned;

  const P3MarketplaceGrowthTab({
    super.key,
    required this.store,
    required this.user,
    required this.market,
    required this.onDocumentCloned,
  });

  @override
  State<P3MarketplaceGrowthTab> createState() => _P3MarketplaceGrowthTabState();
}

class _P3MarketplaceGrowthTabState extends State<P3MarketplaceGrowthTab> {
  String _query = '';
  String _selectedCat = 'ALL';
  bool _nearbyOnly = false;
  List<PublicMarketplaceListing> _remoteListings = [];

  bool get _cloudReady => DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadCloudListings();
  }

  Future<void> _loadCloudListings() async {
    if (!_cloudReady) return;
    try {
      final snap = await FirebaseFirestore.instance.collection('marketplace_goods').limit(150).get();
      if (!mounted) return;
      setState(() {
        _remoteListings = snap.docs
            .map((d) => PublicMarketplaceListing.fromMap(d.id, d.data()))
            .where((x) => x.productName.isNotEmpty)
            .toList();
      });
    } catch (_) {}
  }

  Future<void> _syncBusinessListingsToCloud(BusinessModel biz) async {
    if (!_cloudReady) return;
    try {
      final col = FirebaseFirestore.instance.collection('marketplace_goods');
      final bizItems = widget.store.allCatalogItems.where((i) => i.businessId == biz.id).toList();
      for (final item in bizItems) {
        final listingId = '${biz.id}_${item.id}';
        if (biz.isOnMarketplace && item.isPublishedToMarketplace && item.name.trim().isNotEmpty && item.sellingPriceUGX > 0) {
          final listing = PublicMarketplaceListing.fromBusinessAndProduct(biz: biz, item: item); await col.doc(listingId).set(listing.toPublicMap());
        } else {
          await col.doc(listingId).delete().catchError((Object e) {});
        }
      }
      await _loadCloudListings();
    } catch (_) {}
  }

  List<PublicMarketplaceListing> _combinedListings() {
    final map = <String, PublicMarketplaceListing>{};
    for (final r in _remoteListings) {
      map[r.listingId] = r;
    }
    for (final b in widget.store.businesses) {
      final items = widget.store.allCatalogItems.where((i) => i.businessId == b.id);
      for (final it in items) {
        final lid = '${b.id}_${it.id}';
        if (b.isOnMarketplace && it.isPublishedToMarketplace) {
          map[lid] = PublicMarketplaceListing.fromBusinessAndProduct(biz: b, item: it);
        } else if (b.id == widget.store.activeBusiness.id) {
          map.remove(lid);
        }
      }
    }

    final myLoc = (widget.store.activeBusiness.locationText ?? '').trim().toLowerCase();
    final myTokens = myLoc.split(RegExp(r'[,\s]+')).where((t) => t.length >= 3).toSet();
    final q = _query.trim().toLowerCase();

    return map.values.where((item) {
      if (_selectedCat != 'ALL' && item.category.toLowerCase() != _selectedCat.toLowerCase()) {
        return false;
      }
      if (_nearbyOnly && myTokens.isNotEmpty) {
        final itemLoc = item.locationText.toLowerCase();
        final matchesNearby = myTokens.any((tok) => itemLoc.contains(tok));
        if (!matchesNearby) return false;
      }
      if (q.isNotEmpty) {
        final hay = '${item.productName} ${item.businessName} ${item.category} ${item.locationText}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _orderOnWhatsApp(PublicMarketplaceListing item) async {
    final digits = item.whatsappPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(backgroundColor: TmgColors.statusRed, content: Text('Seller has not added a WhatsApp number yet.')),
      );
      return;
    }
    final priceText = CurrencyService.format(item.price, item.currency);
    final rawText = 'Hello ${item.businessName}, I would like to order:\nProduct: ${item.productName}\nPrice: $priceText\nPlease advise availability.';
    final uri = Uri.https('wa.me', '/$digits', {'text': rawText});
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openWebsite(String rawUrl) async {
    final clean = rawUrl.trim();
    if (clean.isEmpty) return;
    final normalized = PublicMarketplaceListing.sanitizeWebsiteUrl(clean); if (normalized.isEmpty) return;
    final uri = Uri.tryParse(normalized);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _openStorefrontModal(PublicMarketplaceListing seller, List<PublicMarketplaceListing> allListings) {
    final sellerProducts = allListings.where((x) => x.businessId == seller.businessId).toList();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.92,
        builder: (sheetCtx, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
backgroundColor: TmgColors.primaryNavy,
child: Text(
seller.businessName.isNotEmpty ? seller.businessName[0].toUpperCase() : 'T',
style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
),
),
const SizedBox(width: 12),
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(seller.businessName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: TmgColors.primaryNavy)),
if (seller.locationText.isNotEmpty)
Row(
children: [
const Icon(Icons.location_on, size: 14, color: Colors.black54),
const SizedBox(width: 3),
Expanded(child: Text(seller.locationText, style: const TextStyle(fontSize: 12, color: Colors.black54))),
],
),
],
),
),
],
),
const SizedBox(height: 12),
Wrap(
spacing: 8,
runSpacing: 8,
children: [
ElevatedButton.icon(
style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white),
onPressed: () => _orderOnWhatsApp(seller),
icon: const Icon(Icons.chat, size: 16),
label: Text('WhatsApp (${seller.whatsappPhone})'),
),
if (seller.websiteUrl.trim().isNotEmpty)
OutlinedButton.icon(
onPressed: () => _openWebsite(seller.websiteUrl),
icon: const Icon(Icons.language, size: 16),
label: const Text('Visit Website'),
),
],
),
const Divider(height: 24),
Text('PUBLISHED PRODUCTS (${sellerProducts.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: TmgColors.primaryNavy)),
const SizedBox(height: 8),
...sellerProducts.map((p) => Card(
child: ListTile(
leading: _productThumb(p.imageUrl, size: 46),
title: Text(p.productName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
subtitle: Text('${CurrencyService.format(p.price, p.currency)} \u2022 ${p.isAvailable ? "Available" : "Out of Stock"}'),
trailing: IconButton(
icon: const Icon(Icons.send, color: TmgColors.statusGreen),
tooltip: 'Order on WhatsApp',
onPressed: () => _orderOnWhatsApp(p),
),
),
)),
],
),
),
);
}
Future _openMyStorefrontDialog() async {
final biz = widget.store.activeBusiness;
bool isPublic = biz.isOnMarketplace;
final locCtrl = TextEditingController(text: biz.locationText ?? '');
final waCtrl = TextEditingController(text: (biz.whatsappPhone ?? '').isNotEmpty ? biz.whatsappPhone! : biz.phone);
final webCtrl = TextEditingController(text: biz.publicWebsiteUrl ?? '');
await showDialog(
context: context,
builder: (ctx) => StatefulBuilder(
builder: (ctx, setD) {
final myItems = widget.store.allCatalogItems.where((i) => i.businessId == biz.id).toList();
return AlertDialog(
insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
title: const Text('My Storefront & Privacy Settings', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TmgColors.primaryNavy)),
content: SizedBox(
width: 460,
child: SingleChildScrollView(
child: Column(
mainAxisSize: MainAxisSize.min,
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
Container(
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(color: Colors.blueGrey.shade50, borderRadius: BorderRadius.circular(8)),
child: const Text(
'Privacy Guarantee: Your daily sales, stock quantities, cost prices, staff PINs, and customer ledgers remain 100% PRIVATE. Only selected products and your storefront card become public.',
style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: TmgColors.primaryNavy),
),
),
const SizedBox(height: 8),
SwitchListTile(
contentPadding: EdgeInsets.zero,
title: const Text('Publish Storefront to Marketplace', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
subtitle: Text(isPublic ? 'PUBLIC \u2014 Buyers can discover your published items' : 'PRIVATE \u2014 Completely hidden from Marketplace'),
value: isPublic,
onChanged: (v) => setD(() => isPublic = v),
),
TextField(
controller: locCtrl,
decoration: const InputDecoration(
labelText: 'Business Location (City, Country) *',
hintText: 'e.g. Kawempe, Kampala or Doha, Qatar',
prefixIcon: Icon(Icons.location_on_outlined),
border: OutlineInputBorder(),
isDense: true,
),
),
const SizedBox(height: 8),
TextField(
controller: waCtrl,
keyboardType: TextInputType.phone,
decoration: const InputDecoration(
labelText: 'WhatsApp Order Number *',
hintText: 'e.g. +256772123456 or +97455123456',
prefixIcon: Icon(Icons.chat_outlined),
border: OutlineInputBorder(),
isDense: true,
),
),
const SizedBox(height: 8),
TextField(
controller: webCtrl,
keyboardType: TextInputType.url,
decoration: const InputDecoration(
labelText: 'Public Website Link (Optional)',
hintText: 'e.g. https://myshop.com',
prefixIcon: Icon(Icons.language),
border: OutlineInputBorder(),
isDense: true,
),
),
const Divider(height: 20),
const Text('SELECT PRODUCTS TO PUBLISH (OPT-IN):', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, color: TmgColors.primaryNavy)),
const SizedBox(height: 6),
if (myItems.isEmpty)
const Text('No catalog products yet. Add items in Stock/Inventory first.', style: TextStyle(fontSize: 12, color: Colors.black54))
else
...myItems.map((it) => CheckboxListTile(
dense: true,
contentPadding: EdgeInsets.zero,
value: it.isPublishedToMarketplace,
title: Text(it.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
subtitle: Text('${CurrencyService.format(it.sellingPriceUGX, biz.currencyCode)} \u2022 ${it.category}'),
onChanged: (val) {
widget.store.toggleProductMarketplace(itemId: it.id, publish: val == true);
setD(() {});
},
)),
],
),
),
),
actions: [
TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
onPressed: () async {
if (isPublic && (locCtrl.text.trim().isEmpty || waCtrl.text.trim().isEmpty)) {
ScaffoldMessenger.of(ctx).showSnackBar(
const SnackBar(backgroundColor: TmgColors.statusRed, content: Text('Enter Location and WhatsApp number before publishing.')),
);
return;
}
widget.store.updateMarketplaceStorefront(
isOnMarketplace: isPublic,
locationText: locCtrl.text,
whatsappPhone: waCtrl.text,
publicWebsiteUrl: webCtrl.text,
);
await _syncBusinessListingsToCloud(widget.store.activeBusiness);
if (ctx.mounted) Navigator.pop(ctx);
if (mounted) setState(() {});
},
icon: const Icon(Icons.check_circle, size: 16),
label: const Text('Save & Sync'),
),
],
);
},
),
);
}
Widget _productThumb(String url, {double size = 64}) {
final clean = url.trim();
if (clean.startsWith('http://') || clean.startsWith('https://')) {
return ClipRRect(
borderRadius: BorderRadius.circular(8),
child: Image.network(
clean,
width: size,
height: size,
fit: BoxFit.cover,
errorBuilder: (imgCtx, err, stack) => _placeholderThumb(size),
),
);
}
return _placeholderThumb(size);
}
Widget _placeholderThumb(double size) {
return Container(
width: size,
height: size,
decoration: BoxDecoration(
color: TmgColors.primaryNavy.withValues(alpha: 0.08),
borderRadius: BorderRadius.circular(8),
),
child: const Icon(Icons.storefront, color: TmgColors.primaryNavy),
);
}
@override
Widget build(BuildContext context) {
final listings = _combinedListings();
final biz = widget.store.activeBusiness;
final categories = {'ALL', 'Food', 'Fashion', 'Electronics', 'Pharmacy', 'Services', 'General', ...listings.map((l) => l.category)};
return Column(
children: [
Container(
color: Colors.white,
padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
child: Column(
children: [
Row(
children: [
Expanded(
child: TextField(
decoration: const InputDecoration(
hintText: 'Search rice, pharmacy, kampala, electronics...',
prefixIcon: Icon(Icons.search),
border: OutlineInputBorder(),
isDense: true,
),
onChanged: (v) => setState(() => _query = v),
),
),
const SizedBox(width: 8),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
onPressed: _openMyStorefrontDialog,
icon: Icon(biz.isOnMarketplace ? Icons.public : Icons.lock_outline, size: 16),
label: const Text('My Storefront', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
),
],
),
const SizedBox(height: 8),
Row(
children: [
SegmentedButton(
segments: const [
ButtonSegment(value: false, icon: Icon(Icons.public, size: 15), label: Text('Global', style: TextStyle(fontSize: 11.5))),
ButtonSegment(value: true, icon: Icon(Icons.near_me, size: 15), label: Text('Nearby', style: TextStyle(fontSize: 11.5))),
],
selected: {_nearbyOnly},
onSelectionChanged: (s) => setState(() => _nearbyOnly = s.first),
),
const SizedBox(width: 8),
Expanded(
child: Text(
biz.isOnMarketplace
? 'Storefront: PUBLIC (${biz.locationText ?? "Location set"})'
: 'Storefront: PRIVATE (Only you see your business)',
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: TextStyle(
fontSize: 11,
fontWeight: FontWeight.bold,
color: biz.isOnMarketplace ? TmgColors.statusGreen : Colors.black54,
),
),
),
],
),
const SizedBox(height: 6),
SingleChildScrollView(
scrollDirection: Axis.horizontal,
child: Row(
children: categories
.map((catItem) => Padding(
padding: const EdgeInsets.only(right: 6),
child: ChoiceChip(
label: Text(catItem, style: const TextStyle(fontSize: 11)),
selected: _selectedCat == catItem,
onSelected: (isSel) => setState(() => _selectedCat = catItem),
),
))
.toList(),
),
),
],
),
),
Expanded(
child: listings.isEmpty
? Center(
child: Padding(
padding: const EdgeInsets.all(24),
child: Column(
mainAxisSize: MainAxisSize.min,
children: [
const Icon(Icons.store_mall_directory_outlined, size: 48, color: Colors.black38),
const SizedBox(height: 10),
const Text('No public marketplace listings match your filter.', style: TextStyle(fontWeight: FontWeight.bold)),
const SizedBox(height: 4),
const Text('Businesses stay private by default. Tap "My Storefront" to publish selected items.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54)),
],
),
),
)
: ListView.builder(
padding: const EdgeInsets.all(12),
itemCount: listings.length,
itemBuilder: (listCtx, idx) {
final item = listings[idx];
return Card(
margin: const EdgeInsets.only(bottom: 10),
child: InkWell(
onTap: () => _openStorefrontModal(item, listings),
borderRadius: BorderRadius.circular(12),
child: Padding(
padding: const EdgeInsets.all(12),
child: Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
_productThumb(item.imageUrl, size: 74),
const SizedBox(width: 12),
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
Expanded(
child: Text(item.productName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
),
Container(
padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
decoration: BoxDecoration(
color: item.isAvailable ? Colors.green.shade50 : Colors.red.shade50,
borderRadius: BorderRadius.circular(6),
),
child: Text(
item.isAvailable ? 'Available' : 'Out of Stock',
style: TextStyle(
fontSize: 10.5,
fontWeight: FontWeight.bold,
color: item.isAvailable ? TmgColors.statusGreen : TmgColors.statusRed,
),
),
),
],
),
const SizedBox(height: 3),
Text(
CurrencyService.format(item.price, item.currency),
style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: TmgColors.primaryNavy),
),
const SizedBox(height: 4),
Text(
'${item.businessName}${item.locationText.isNotEmpty ? " \u2022 ${item.locationText}" : ""}',
style: const TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.w600),
),
const SizedBox(height: 8),
Wrap(
spacing: 8,
runSpacing: 6,
children: [
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: TmgColors.statusGreen,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
minimumSize: Size.zero,
tapTargetSize: MaterialTapTargetSize.shrinkWrap,
),
onPressed: () => _orderOnWhatsApp(item),
icon: const Icon(Icons.chat, size: 14),
label: const Text('Order on WhatsApp', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
),
if (item.websiteUrl.trim().isNotEmpty)
OutlinedButton.icon(
style: OutlinedButton.styleFrom(
padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
minimumSize: Size.zero,
tapTargetSize: MaterialTapTargetSize.shrinkWrap,
),
onPressed: () => _openWebsite(item.websiteUrl),
icon: const Icon(Icons.language, size: 14),
label: const Text('Website', style: TextStyle(fontSize: 11.5)),
),
],
),
],
),
),
],
),
),
),
);
},
),
),
],
);
}
}


