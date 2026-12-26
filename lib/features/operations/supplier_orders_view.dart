import 'supplier_audit_export_sheet.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/exports/voucher_print_service.dart';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_service.dart';
import '../../models/supplier_order.dart';
import '../../services/offline/tmg_store.dart';

class SupplierOrdersViewStateHelper {
  static double haversineKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLng = (lng2 - lng1) * math.pi / 180.0;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}

class SupplierOrdersView extends StatefulWidget {
  final TmgStore store;
  final String defaultBranchId;
  final String? initialItemName;

  const SupplierOrdersView({
    super.key,
    required this.store,
    required this.defaultBranchId,
    this.initialItemName,
  });

  @override
  State<SupplierOrdersView> createState() => _SupplierOrdersViewState();
}

class _SupplierOrdersViewState extends State<SupplierOrdersView> {
  bool _fetchingGps = false;

  String _formatDistanceLabel(SupplierOrder order) {
    if (order.lastLat == null || order.lastLng == null) {
      return 'Distance unavailable';
    }
    final branches = widget.store.activeBusiness.branches
        .where((b) => b.id == order.branchId)
        .toList();
    if (branches.isEmpty ||
        branches.first.latitude == null ||
        branches.first.longitude == null) {
      return 'Distance unavailable';
    }
    final km = SupplierOrdersViewStateHelper.haversineKm(
      order.lastLat!,
      order.lastLng!,
      branches.first.latitude!,
      branches.first.longitude!,
    );
    return 'Approx. ${km.toStringAsFixed(1)} km to ${order.branchName}';
  }

  Future<void> _openGoogleMapPin(double lat, double lng) async {
    final uri = Uri.parse('https://google.com$lat,$lng');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  bool _supplierPortalMode = false;
  bool _isSubmittingOrder = false;
  String _searchQuery = '';
  String _statusFilter = 'ALL'; // ALL | PENDING | ON_THE_WAY | DELIVERED

  @override
  void initState() {
    super.initState();
    if (widget.initialItemName != null &&
        widget.initialItemName!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openCreateOrderDialog(prefillItem: widget.initialItemName);
        }
      });
    }
  }

  List<SupplierOrder> get _filteredOrders {
    final all = widget.store.supplierOrders;
    return all.where((o) {
      if (_statusFilter == 'PENDING' &&
          o.status != SupplierOrderStatus.pending) {
        return false;
      }
      if (_statusFilter == 'ON_THE_WAY' &&
          o.status != SupplierOrderStatus.onTheWay) {
        return false;
      }
      if (_statusFilter == 'DELIVERED' &&
          o.status != SupplierOrderStatus.delivered) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        if (!o.id.toLowerCase().contains(q) &&
            !o.supplierName.toLowerCase().contains(q) &&
            !o.branchName.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> _pickPhotoOnly(
    List<String> targetPhotos,
    StateSetter setModalState,
  ) async {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) {
      return;
    }
    final file = files.first;
    Uint8List? rawBytes;
    if (!kIsWeb && file.path != null && file.path!.isNotEmpty) {
      try {
        rawBytes = await File(file.path!).readAsBytes();
      } catch (_) {}
    }
    final err = SupplierOrderPhotoValidator.validateFileNameAndSize(
      fileName: file.name,
      sizeBytes: rawBytes?.length,
      existingCount: targetPhotos.length,
    );
    if (err != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: TmgColors.statusRed, content: Text(err)),
      );
      return;
    }
    final lowerName = file.name.trim().toLowerCase();
    final mime = lowerName.endsWith('.png') ? 'image/png' : 'image/jpeg';
    final resolvedPhotoRef = (rawBytes != null && rawBytes.isNotEmpty)
        ? 'data:$mime;base64,${base64Encode(rawBytes)}'
        : (file.path != null && file.path!.isNotEmpty ? file.path! : file.name);
    setModalState(() {
      targetPhotos.add(resolvedPhotoRef);
    });
  }

  void _openCreateOrderDialog({String? prefillItem}) {
    final suppliers = widget.store.suppliers;
    if (suppliers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add a Supplier first in the Suppliers tab.'),
        ),
      );
      return;
    }
    String selectedSupplierId = suppliers.first.id;
    final branches = widget.store.activeBusiness.branches;
    String selectedBranchId =
        branches.any((b) => b.id == widget.defaultBranchId)
        ? widget.defaultBranchId
        : branches.first.id;
    String paymentMethod = 'COD';
    final initBr = branches.firstWhere(
      (b) => b.id == selectedBranchId,
      orElse: () => branches.first,
    );
    double? dropOffLat = initBr.latitude;
    double? dropOffLng = initBr.longitude;
    bool capturingDropPin = false;
    final dropLabelCtrl = TextEditingController(text: initBr.name);
    final dropLatCtrl = TextEditingController(
      text: initBr.latitude?.toStringAsFixed(5) ?? '',
    );
    final dropLngCtrl = TextEditingController(
      text: initBr.longitude?.toStringAsFixed(5) ?? '',
    );
    DateTime neededBy = DateTime.now().add(const Duration(days: 1));
    final noteCtrl = TextEditingController();
    final itemNameCtrl = TextEditingController(text: prefillItem ?? '');
    final qtyCtrl = TextEditingController(text: '10');
    final unitCtrl = TextEditingController(text: 'pcs');
    final priceCtrl = TextEditingController(text: '0');
    final List<OrderItem> draftItems = [];
    final List<String> bossPhotos = [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          void addLineItem() {
            final name = itemNameCtrl.text.trim();
            final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
            final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
            if (name.isEmpty || qty <= 0) return;
            final matchedCatalog = widget.store
                .itemsForBranch(selectedBranchId)
                .where((c) => c.name.trim().toLowerCase() == name.toLowerCase())
                .toList();
            final snap = matchedCatalog.isNotEmpty
                ? matchedCatalog.first
                : null;
            final snapSku = snap != null
                ? ((snap.barcode != null && snap.barcode!.trim().isNotEmpty)
                      ? snap.barcode!.trim()
                      : snap.id)
                : null;
            final snapBrand = snap?.industryAttributes['brand']?.toString();
            final snapSize = snap?.industryAttributes['size']?.toString();
            setModalState(() {
              draftItems.add(
                OrderItem(
                  name: name,
                  sku: snapSku,
                  brand: snapBrand,
                  size: snapSize,
                  imageUrl: snap?.imageUrl,
                  qty: qty,
                  unit: unitCtrl.text.trim().isEmpty
                      ? 'pcs'
                      : unitCtrl.text.trim(),
                  expectedPrice: price > 0 ? price : (snap?.costPriceUGX ?? 0),
                ),
              );
              itemNameCtrl.clear();
              qtyCtrl.text = '10';
              priceCtrl.text = '0';
            });
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'New Supplier Order (${widget.store.currencyCode})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selectedSupplierId,
                    decoration: const InputDecoration(
                      labelText: 'Select Supplier',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: suppliers
                        .map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text('${s.name} (${s.category})'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setModalState(() => selectedSupplierId = v);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selectedBranchId,
                    decoration: const InputDecoration(
                      labelText: 'Deliver To (Shop / Branch)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: branches
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(b.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => selectedBranchId = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on,
                              color: TmgColors.primaryNavy,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Delivery Drop-Off Location (Shared with Supplier)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: capturingDropPin
                                  ? null
                                  : () async {
                                      setModalState(
                                        () => capturingDropPin = true,
                                      );
                                      try {
                                        var perm =
                                            await Geolocator.checkPermission();
                                        if (perm == LocationPermission.denied) {
                                          perm =
                                              await Geolocator.requestPermission();
                                        }
                                        if (perm != LocationPermission.denied &&
                                            perm !=
                                                LocationPermission
                                                    .deniedForever) {
                                          final pos =
                                              await Geolocator.getCurrentPosition();
                                          dropLatCtrl.text = pos.latitude
                                              .toStringAsFixed(5);
                                          dropLngCtrl.text = pos.longitude
                                              .toStringAsFixed(5);
                                          setModalState(() {
                                            dropOffLat = pos.latitude;
                                            dropOffLng = pos.longitude;
                                          });
                                        }
                                      } catch (_) {}
                                      setModalState(
                                        () => capturingDropPin = false,
                                      );
                                    },
                              icon: const Icon(Icons.my_location, size: 15),
                              label: Text(
                                capturingDropPin ? 'Pinning...' : 'Auto GPS',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: dropLabelCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Shop / Warehouse Street or Landmark (e.g. West Bay Gate 3)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: dropLatCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: true,
                                    ),
                                onChanged: (v) =>
                                    dropOffLat = double.tryParse(v.trim()),
                                decoration: const InputDecoration(
                                  labelText: 'Drop-Off Latitude (e.g. 25.2854)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                controller: dropLngCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: true,
                                    ),
                                onChanged: (v) =>
                                    dropOffLng = double.tryParse(v.trim()),
                                decoration: const InputDecoration(
                                  labelText:
                                      'Drop-Off Longitude (e.g. 51.5310)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Order Items',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: itemNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Item Name',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Qty',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Price (${widget.store.currencyCode})',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: addLineItem,
                      icon: const Icon(Icons.add_circle_outline, size: 17),
                      label: const Text('+ Add Item Line'),
                    ),
                  ),
                  if (draftItems.isNotEmpty) ...[
                    ...draftItems.asMap().entries.map((entry) {
                      final i = entry.key;
                      final it = entry.value;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${it.name} \u2022 ${it.qty} ${it.unit}'),
                        subtitle: Text(
                          'Unit: ${CurrencyService.format(it.expectedPrice, widget.store.currencyCode)}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              CurrencyService.format(
                                it.lineTotal,
                                widget.store.currencyCode,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit Item',
                              icon: const Icon(
                                Icons.edit,
                                size: 17,
                                color: TmgColors.primaryNavy,
                              ),
                              onPressed: () => setModalState(() {
                                itemNameCtrl.text = it.name;
                                qtyCtrl.text = it.qty.toString();
                                priceCtrl.text = it.expectedPrice.toString();
                                draftItems.removeAt(i);
                              }),
                            ),
                            IconButton(
                              tooltip: 'Delete Item',
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 17,
                                color: TmgColors.statusRed,
                              ),
                              onPressed: () =>
                                  setModalState(() => draftItems.removeAt(i)),
                            ),
                          ],
                        ),
                      );
                    }),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        'Total Order Value: ${CurrencyService.format(draftItems.fold<double>(0, (s, x) => s + x.lineTotal), widget.store.currencyCode)}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _pickPhotoOnly(bossPhotos, setModalState),
                          icon: const Icon(Icons.photo_camera, size: 17),
                          label: Text(
                            'Attach Photo (${bossPhotos.length}/5 \u2022 JPG/PNG)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (bossPhotos.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      children: bossPhotos
                          .map(
                            (p) => Chip(
                              label: Text(
                                p,
                                style: const TextStyle(fontSize: 11),
                              ),
                              onDeleted: () =>
                                  setModalState(() => bossPhotos.remove(p)),
                            ),
                          )
                          .toList(),
                    ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField(
                    isExpanded: true,
                    initialValue: paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const ['COD', 'Credit', 'Paid', 'Mobile Money']
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => paymentMethod = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Delivery Note / Instructions',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.executiveGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: _isSubmittingOrder
                        ? null
                        : () {
                            setModalState(() => _isSubmittingOrder = true);
                            if (itemNameCtrl.text.trim().isNotEmpty) {
                              addLineItem();
                            }
                            final err = widget.store.createSupplierOrder(
                              supplierId: selectedSupplierId,
                              branchId: selectedBranchId,
                              items: draftItems,
                              bossPhotoUrls: bossPhotos,
                              note: noteCtrl.text,
                              neededBy: neededBy,
                              paymentMethod: paymentMethod,
                              dropOffLat:
                                  double.tryParse(dropLatCtrl.text.trim()) ??
                                  dropOffLat,
                              dropOffLng:
                                  double.tryParse(dropLngCtrl.text.trim()) ??
                                  dropOffLng,
                              dropOffLabel: dropLabelCtrl.text.trim(),
                            );
                            if (err != null) {
                              setModalState(() => _isSubmittingOrder = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: TmgColors.statusRed,
                                  content: Text(err),
                                ),
                              );
                              return;
                            }
                            _isSubmittingOrder = false;
                            Navigator.pop(ctx);
                            setState(() {});
                          },
                    icon: const Icon(Icons.send, size: 17),
                    label: const Text(
                      'SEND ORDER TO SUPPLIER',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openOrderDetail(SupplierOrder order) {
    final noteCtrl = TextEditingController();
    final latCtrl = TextEditingController(
      text: (order.lastLat ?? 0.3476).toStringAsFixed(4),
    );
    final lngCtrl = TextEditingController(
      text: (order.lastLng ?? 32.5825).toStringAsFixed(4),
    );
    final List<String> extraPhotos = [];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final current = widget.store.supplierOrders.firstWhere(
            (o) => o.id == order.id,
            orElse: () => order,
          );
          final statusColor = SupplierOrderStatus.color(current.status);
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${current.id} \u2022 ${current.supplierName}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          SupplierOrderStatus.label(current.status),
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Deliver To: ${current.branchName} \u2022 Total: ${CurrencyService.format(current.totalAmount, current.currencyCode)} (${current.paymentMethod})',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Divider(height: 18),
                  const Text(
                    'Items Ordered',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  ...current.items.map((it) {
                    final metaParts = <String>[
                      if (it.sku != null && it.sku!.trim().isNotEmpty)
                        'SKU: ${it.sku!.trim()}',
                      if (it.brand != null && it.brand!.trim().isNotEmpty)
                        it.brand!.trim(),
                      if (it.size != null && it.size!.trim().isNotEmpty)
                        it.size!.trim(),
                    ];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          if (it.imageUrl != null &&
                              it.imageUrl!.trim().isNotEmpty) ...[
                            _buildOrderPhotoThumb(
                              context,
                              photoRef: it.imageUrl!.trim(),
                              title: it.name,
                              size: 38,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${it.name} (${it.qty} ${it.unit})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                if (metaParts.isNotEmpty)
                                  Text(
                                    metaParts.join(' \u2022 '),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.black54,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            CurrencyService.format(
                              it.lineTotal,
                              current.currencyCode,
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  if (current.bossPhotoUrls.isNotEmpty) ...[
                    Text(
                      'Owner Reference Photos (${current.bossPhotoUrls.length})',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (int i = 0; i < current.bossPhotoUrls.length; i++)
                          _buildOrderPhotoThumb(
                            context,
                            photoRef: current.bossPhotoUrls[i],
                            title: 'Owner Photo #${i + 1}',
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (current.supplierPhotoUrls.isNotEmpty) ...[
                    Text(
                      'Supplier Delivery Photos (${current.supplierPhotoUrls.length})',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (
                          int i = 0;
                          i < current.supplierPhotoUrls.length;
                          i++
                        )
                          _buildOrderPhotoThumb(
                            context,
                            photoRef: current.supplierPhotoUrls[i],
                            title: 'Supplier Delivery Photo #${i + 1}',
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  // Phase 2 Manual Location Tracking Box (Active ONLY when ON_THE_WAY)
                  if (current.isTrackingAllowed) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5EE),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: TmgColors.executiveGreen),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'DELIVERY LOCATION TRACKING (ACTIVE ON_THE_WAY ONLY)',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 11.5,
                              color: TmgColors.executiveGreen,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            current.lastLat != null && current.lastLng != null
                                ? 'Last Pin: ${current.lastLat!.toStringAsFixed(4)}, ${current.lastLng!.toStringAsFixed(4)} \u2022 Updated ${DateFormat('HH:mm').format(current.lastLocationAt!)} \u2022 ${_formatDistanceLabel(current)}'
                                : 'Awaiting Supplier location pin share...',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (current.lastLat != null &&
                              current.lastLng != null)
                            TextButton.icon(
                              onPressed: () => _openGoogleMapPin(
                                current.lastLat!,
                                current.lastLng!,
                              ),
                              icon: const Icon(Icons.map, size: 17),
                              label: Text(
                                'Open Map Pin \u2022 ${_formatDistanceLabel(current)}',
                              ),
                            ),
                          if (_supplierPortalMode) ...[
                            const SizedBox(height: 8),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TmgColors.executiveGreen,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _fetchingGps
                                  ? null
                                  : () async {
                                      setModalState(() => _fetchingGps = true);
                                      try {
                                        var perm =
                                            await Geolocator.checkPermission();
                                        if (perm == LocationPermission.denied) {
                                          perm =
                                              await Geolocator.requestPermission();
                                        }
                                        if (perm == LocationPermission.denied ||
                                            perm ==
                                                LocationPermission
                                                    .deniedForever) {
                                          if (!mounted) return;
                                          if (mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                                  const SnackBar(
                                                    backgroundColor:
                                                        TmgColors.statusRed,
                                                    content: Text(
                                                      'GPS permission denied \u2014 enter coordinates manually below.',
                                                    ),
                                                  ),
                                                );
                                          }
                                        } else {
                                          final pos =
                                              await Geolocator.getCurrentPosition();
                                          latCtrl.text = pos.latitude
                                              .toStringAsFixed(5);
                                          lngCtrl.text = pos.longitude
                                              .toStringAsFixed(5);
                                          widget.store
                                              .shareSupplierOrderLocation(
                                                orderId: current.id,
                                                lat: pos.latitude,
                                                lng: pos.longitude,
                                              );
                                          if (!mounted) return;
                                          if (mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Location shared via GPS!',
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      } catch (_) {
                                        if (!mounted) return;
                                        if (mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'GPS unavailable \u2014 use manual coordinates below.',
                                                  ),
                                                ),
                                              );
                                        }
                                      } finally {
                                        setModalState(
                                          () => _fetchingGps = false,
                                        );
                                        setState(() {});
                                      }
                                    },
                              icon: const Icon(Icons.my_location, size: 17),
                              label: Text(
                                current.lastLat == null
                                    ? 'Share Current Location (GPS)'
                                    : 'Update Location (GPS)',
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: latCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Manual Latitude',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: lngCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Manual Longitude',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            OutlinedButton.icon(
                              onPressed: () {
                                final lat =
                                    double.tryParse(latCtrl.text.trim()) ??
                                    0.3476;
                                final lng =
                                    double.tryParse(lngCtrl.text.trim()) ??
                                    32.5825;
                                widget.store.shareSupplierOrderLocation(
                                  orderId: current.id,
                                  lat: lat,
                                  lng: lng,
                                );
                                setModalState(() {});
                                setState(() {});
                              },
                              icon: const Icon(Icons.pin_drop, size: 16),
                              label: const Text('Save Manual Pin'),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  // Timeline
                  const Text(
                    'Order Timeline',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  ...current.timeline.map(
                    (step) => Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        ' $step',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Note / Decline Reason / Receipt Note',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _pickPhotoOnly(extraPhotos, setModalState),
                    icon: const Icon(Icons.photo_camera, size: 17),
                    label: Text(
                      'Add Photo Proof (${extraPhotos.length} \u2022 JPG/PNG only)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Role-specific Actions
                  if (_supplierPortalMode) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (current.status == SupplierOrderStatus.pending) ...[
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.executiveGreen,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              widget.store.updateSupplierOrderStatus(
                                orderId: current.id,
                                newStatus: SupplierOrderStatus.accepted,
                              );
                              setModalState(() {});
                              setState(() {});
                            },
                            child: const Text('ACCEPT ORDER'),
                          ),
                          OutlinedButton(
                            onPressed: () {
                              widget.store.updateSupplierOrderStatus(
                                orderId: current.id,
                                newStatus: SupplierOrderStatus.declined,
                                declineReason: noteCtrl.text.trim().isEmpty
                                    ? 'Out of stock'
                                    : noteCtrl.text.trim(),
                              );
                              setModalState(() {});
                              setState(() {});
                            },
                            child: const Text(
                              'DECLINE',
                              style: TextStyle(color: TmgColors.statusRed),
                            ),
                          ),
                        ],
                        if (current.status == SupplierOrderStatus.accepted)
                          ElevatedButton(
                            onPressed: () {
                              widget.store.updateSupplierOrderStatus(
                                orderId: current.id,
                                newStatus: SupplierOrderStatus.preparing,
                              );
                              setModalState(() {});
                              setState(() {});
                            },
                            child: const Text('MARK PREPARING'),
                          ),
                        if (current.status == SupplierOrderStatus.accepted ||
                            current.status == SupplierOrderStatus.preparing)
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.executiveGreen,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              widget.store.updateSupplierOrderStatus(
                                orderId: current.id,
                                newStatus: SupplierOrderStatus.onTheWay,
                              );
                              widget.store.shareSupplierOrderLocation(
                                orderId: current.id,
                                lat:
                                    double.tryParse(latCtrl.text.trim()) ??
                                    0.3476,
                                lng:
                                    double.tryParse(lngCtrl.text.trim()) ??
                                    32.5825,
                              );
                              setModalState(() {});
                              setState(() {});
                            },
                            icon: const Icon(Icons.local_shipping, size: 16),
                            label: const Text('START DELIVERY'),
                          ),
                        if (current.status == SupplierOrderStatus.onTheWay)
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.primaryNavy,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              widget.store.updateSupplierOrderStatus(
                                orderId: current.id,
                                newStatus: SupplierOrderStatus.delivered,
                                deliveryNote: noteCtrl.text,
                                newSupplierPhotos: extraPhotos,
                              );
                              setModalState(() {});
                              setState(() {});
                            },
                            icon: const Icon(Icons.check_circle, size: 16),
                            label: const Text('MARK DELIVERED'),
                          ),
                      ],
                    ),
                  ] else ...[
                    // Boss Actions: Confirm Received (Auto Inventory + Expense + Balance) / Dispute / Cancel
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (!current.inventorySynced &&
                            current.status != SupplierOrderStatus.cancelled &&
                            current.status != SupplierOrderStatus.declined)
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.executiveGreen,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              final err = widget.store
                                  .confirmSupplierOrderReceived(
                                    orderId: current.id,
                                    receiptNote: noteCtrl.text,
                                    confirmationPhotos: extraPhotos,
                                  );
                              if (err != null) {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(SnackBar(content: Text(err)));
                                return;
                              }
                              Navigator.pop(ctx);
                              setState(() {});
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: TmgColors.executiveGreen,
                                  content: Text(
                                    'Order ${current.id} confirmed! Inventory increased, Expense & Supplier Balance updated.',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.verified, size: 17),
                            label: const Text(
                              'Confirm Received (Sync Stock & Expense)',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        if (current.status == SupplierOrderStatus.pending)
                          OutlinedButton(
                            onPressed: () {
                              widget.store.updateSupplierOrderStatus(
                                orderId: current.id,
                                newStatus: SupplierOrderStatus.cancelled,
                              );
                              setModalState(() {});
                              setState(() {});
                            },
                            child: const Text(
                              'Cancel Order',
                              style: TextStyle(color: TmgColors.statusRed),
                            ),
                          ),
                        if (current.status == SupplierOrderStatus.delivered &&
                            !current.inventorySynced)
                          OutlinedButton(
                            onPressed: () {
                              widget.store.updateSupplierOrderStatus(
                                orderId: current.id,
                                newStatus: SupplierOrderStatus.disputed,
                                deliveryNote: noteCtrl.text.trim().isEmpty
                                    ? 'Damaged / Short delivery'
                                    : noteCtrl.text.trim(),
                              );
                              setModalState(() {});
                              setState(() {});
                            },
                            child: const Text(
                              'Dispute',
                              style: TextStyle(color: TmgColors.statusRed),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orders = _filteredOrders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Role Switch Banner (Same App: Owner View vs Supplier Portal View) & + New Order
        Card(
          color: const Color(0xFF132238),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _supplierPortalMode
                            ? 'SUPPLIER PORTAL VIEW (SAME APP)'
                            : 'OWNER SUPPLIER ORDERS (${widget.store.currencyCode})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (!_supplierPortalMode)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.executiveGreen,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _openCreateOrderDialog(),
                        icon: const Icon(Icons.add_shopping_cart, size: 17),
                        label: const Text(
                          '+ New Order',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      selected: !_supplierPortalMode,
                      selectedColor: TmgColors.executiveGold,
                      label: const Text(
                        'Owner View',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      onSelected: (_) =>
                          setState(() => _supplierPortalMode = false),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.history, size: 15),
                      label: Text(
                        'Audit Log (${widget.store.supplierAuditLogs.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) =>
                            SupplierAuditExportSheet(store: widget.store),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Search & Filter Bar
        TextField(
          onChanged: (v) => setState(() => _searchQuery = v),
          decoration: InputDecoration(
            hintText: 'Search by Order #, Supplier, or Branch...',
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final f in [
              ['ALL', 'All'],
              ['PENDING', 'Pending'],
              ['ON_THE_WAY', 'On The Way'],
              ['DELIVERED', 'Delivered'],
            ])
              ChoiceChip(
                selected: _statusFilter == f[0],
                selectedColor: TmgColors.executiveGreen,
                label: Text(
                  f[1],
                  style: TextStyle(
                    color: _statusFilter == f[0]
                        ? Colors.white
                        : Colors.black87,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                onSelected: (_) => setState(() => _statusFilter = f[0]),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Builder(
          builder: (context) {
            final kpi = widget.store.deliveryKpisForActiveCompany();
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.indigo.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.indigo.shade200),
              ),
              child: Text(
                'DELIVERY KPIs: On-Time ${kpi.onTimePercent.toStringAsFixed(0)}% \u2022 Delivered ${kpi.deliveredOrders}/${kpi.totalOrders} \u2022 In Transit: ${kpi.inTransit} \u2022 SLA Delayed: ${kpi.slaDelayed}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: TmgColors.primaryNavy,
                ),
              ),
            );
          },
        ),
        if (orders.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 42,
                    color: Colors.black45,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'No supplier orders yet.',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tap + New Order to send a stock order with photos to any supplier.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.executiveGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _openCreateOrderDialog(),
                    icon: const Icon(Icons.add, size: 17),
                    label: const Text('Create First Supplier Order'),
                  ),
                ],
              ),
            ),
          )
        else
          ...orders.map((order) {
            final statusColor = SupplierOrderStatus.color(order.status);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                onTap: () => _openOrderDetail(order),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${order.id} \u2022 ${order.supplierName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        SupplierOrderStatus.label(order.status),
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      'Deliver To: ${order.branchName} \u2022 ${order.items.length} item(s) \u2022 ${CurrencyService.format(order.totalAmount, order.currencyCode)}',
                    ),
                    if (order.isTrackingAllowed && order.lastLat != null)
                      Text(
                        'Pin: ${order.lastLat!.toStringAsFixed(4)}, ${order.lastLng!.toStringAsFixed(4)} (${DateFormat('HH:mm').format(order.lastLocationAt!)})',
                        style: const TextStyle(
                          color: TmgColors.executiveGreen,
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                        ),
                      ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final sup = widget.store.suppliers
                            .where((s) => s.id == order.supplierId)
                            .toList();
                        final phone = sup.isNotEmpty ? sup.first.phone : '';
                        final launched =
                            await VoucherPrintService.sendPurchaseOrderViaWhatsapp(
                              order: order,
                              supplierPhone: phone,
                            );
                        if (!launched && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                phone.trim().isEmpty
                                    ? 'No phone for this supplier \u2014 sharing PO PDF instead.'
                                    : 'WhatsApp unavailable \u2014 sharing PO PDF instead.',
                              ),
                            ),
                          );
                          await VoucherPrintService.sharePurchaseOrderPdf(
                            business: widget.store.activeBusiness,
                            order: order,
                            supplierPhone: phone,
                          );
                        }
                      },
                      icon: const Icon(Icons.share, size: 15),
                      label: const Text(
                        'Send PO (WhatsApp / PDF)',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildOrderPhotoThumb(
    BuildContext context, {
    required String photoRef,
    required String title,
    double size = 64,
  }) {
    final clean = photoRef.trim();
    Widget imageWidget;
    if (clean.startsWith('data:image/')) {
      final commaIdx = clean.indexOf(',');
      Uint8List? decoded;
      if (commaIdx != -1) {
        try {
          decoded = base64Decode(clean.substring(commaIdx + 1));
        } catch (_) {}
      }
      imageWidget = (decoded != null && decoded.isNotEmpty)
          ? Image.memory(
              decoded,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _photoFallbackTile(title, size),
            )
          : _photoFallbackTile(title, size);
    } else if (clean.startsWith('http://') || clean.startsWith('https://')) {
      imageWidget = Image.network(
        clean,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _photoFallbackTile(title, size),
      );
    } else if (!kIsWeb &&
        (clean.contains('/') || clean.contains(r'\')) &&
        File(clean).existsSync()) {
      imageWidget = Image.file(
        File(clean),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _photoFallbackTile(title, size),
      );
    } else {
      imageWidget = _photoFallbackTile(clean, size);
    }

    return InkWell(
      onTap: () {
        showDialog<void>(
          context: context,
          builder: (dCtx) => AlertDialog(
            title: Text(title, style: const TextStyle(fontSize: 15)),
            content: SizedBox(
              width: 300,
              height: 300,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: FittedBox(fit: BoxFit.contain, child: imageWidget),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dCtx),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFCBD5E1)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: imageWidget,
        ),
      ),
    );
  }

  Widget _photoFallbackTile(String label, double size) {
    return Container(
      width: size,
      height: size,
      color: const Color(0xFFF1F5F9),
      padding: const EdgeInsets.all(4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.image_outlined, size: 20, color: Color(0xFF475569)),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 8.5, color: Color(0xFF334155)),
          ),
        ],
      ),
    );
  }
}
