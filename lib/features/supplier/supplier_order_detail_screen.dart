// F3 family: docs/families/F3.md
import 'dart:math' as math;

import '../../core/localization/language_governance_engine.dart';

import 'package:file_picker/file_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_service.dart';
import '../../models/supplier_order.dart';
import '../../services/exports/voucher_print_service.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class SupplierOrderDetailScreen extends StatefulWidget {
  final TmgStore store;
  final String orderId;

  const SupplierOrderDetailScreen({
    super.key,
    required this.store,
    required this.orderId,
  });

  @override
  State<SupplierOrderDetailScreen> createState() =>
      _SupplierOrderDetailScreenState();
}

class _SupplierOrderDetailScreenState extends State<SupplierOrderDetailScreen> {
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  final _declineCtrl = TextEditingController();
  final List<String> _deliveryPhotos = [];
  bool _fetchingGps = false;

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _declineCtrl.dispose();
    super.dispose();
  }

  static double _haversineKm(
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

  String _distanceLabel(SupplierOrder order) {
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
    final km = _haversineKm(
      order.lastLat!,
      order.lastLng!,
      branches.first.latitude!,
      branches.first.longitude!,
    );
    return 'Approx. ${km.toStringAsFixed(1)} km to ${order.branchName}';
  }

  Future<void> _pickDeliveryPhoto() async {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return;
    final file = files.first;
    final err = SupplierOrderPhotoValidator.validateFileNameAndSize(
      fileName: file.name,
      existingCount: _deliveryPhotos.length,
    );
    if (err != null) {
      if (mounted) {
        TmgMessenger.error(context, err);
      }
      return;
    }
    setState(() => _deliveryPhotos.add(file.name));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final myOrders = widget.store.supplierOrdersForCurrentSupplier();
        final matches = myOrders.where((o) => o.id == widget.orderId).toList();
        if (matches.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Order Not Found')),
            body: const Center(
              child: Text(
                'Order unavailable or not assigned to your supplier account.',
              ),
            ),
          );
        }
        final order = matches.first;
        final neededStr = DateFormat('dd MMM yyyy').format(order.neededBy);

        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: Text(
              'Order ${order.id}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            actions: [
              IconButton(
                tooltip: 'Download / Share PO PDF',
                icon: const Icon(Icons.picture_as_pdf),
                onPressed: () => VoucherPrintService.sharePurchaseOrderPdf(
                  business: widget.store.activeBusiness,
                  order: order,
                  supplierPhone: widget.store.currentSupplier?.phone ?? '',
                  language: SupportedLanguage.fromCode(
                    widget.store.preferredLanguageCode,
                  ),
                ),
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Chip(
                            backgroundColor: TmgColors.primaryNavy,
                            label: Text(
                              SupplierOrderStatus.label(order.status),
                              style: const TextStyle(
                                color: TmgColors.onBrand,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Text(
                            CurrencyService.format(
                              order.totalAmount,
                              order.currencyCode,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Deliver To: ${order.branchName}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Needed By: $neededStr  \u2022  Payment: ${order.paymentMethod}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                      if (order.note.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Owner Note: ${order.note}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ORDER ITEMS',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      const Divider(),
                      ...order.items.map(
                        (it) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${it.name} (${it.qty} ${it.unit})',
                                ),
                              ),
                              Text(
                                CurrencyService.format(
                                  it.lineTotal,
                                  order.currencyCode,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (order.dropOffLat != null && order.dropOffLng != null) ...[
                const SizedBox(height: 10),
                Card(
                  color: const Color(0xFFE3F2FD),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'DESTINATION SHOP DROP-OFF PIN',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${order.branchName} (${order.dropOffLat!.toStringAsFixed(4)}, ${order.dropOffLng!.toStringAsFixed(4)})',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: () => launchUrl(
                            Uri.parse(
                              'https://google.com{order.dropOffLat},${order.dropOffLng}',
                            ),
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(Icons.navigation, size: 16),
                          label: const Text('Navigate to Shop Drop-Off'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (order.status == SupplierOrderStatus.onTheWay) ...[
                const SizedBox(height: 10),
                Card(
                  color: TmgColors.activeSurface,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'DELIVERY LOCATION SHARE (MANUAL TAP ONLY \u2022 ON_THE_WAY)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: TmgColors.executiveGreen,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          order.lastLat != null && order.lastLng != null
                              ? 'Pin: ${order.lastLat!.toStringAsFixed(4)}, ${order.lastLng!.toStringAsFixed(4)} (${_distanceLabel(order)})'
                              : 'Tap below to share your current delivery location with Owner.',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (order.lastLat != null && order.lastLng != null)
                          TextButton.icon(
                            onPressed: () => launchUrl(
                              Uri.parse(
                                'https://maps.google.com/?q=${order.lastLat},${order.lastLng}',
                              ),
                              mode: LaunchMode.externalApplication,
                            ),
                            icon: const Icon(Icons.map, size: 16),
                            label: Text(
                              'Open Map Pin \u2022 ${_distanceLabel(order)}',
                            ),
                          ),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.executiveGreen,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: _fetchingGps
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  setState(() => _fetchingGps = true);
                                  try {
                                    var perm =
                                        await Geolocator.checkPermission();
                                    if (perm == LocationPermission.denied) {
                                      perm =
                                          await Geolocator.requestPermission();
                                    }
                                    if (perm == LocationPermission.denied ||
                                        perm ==
                                            LocationPermission.deniedForever) {
                                      messenger.showSnackBar(
                                        const SnackBar(
                                          backgroundColor: TmgColors.statusRed,
                                          content: Text(
                                            'GPS permission denied \u2014 enter coordinates manually below.',
                                          ),
                                        ),
                                      );
                                    } else {
                                      final pos =
                                          await Geolocator.getCurrentPosition();
                                      _latCtrl.text = pos.latitude
                                          .toStringAsFixed(5);
                                      _lngCtrl.text = pos.longitude
                                          .toStringAsFixed(5);
                                      widget.store.shareSupplierOrderLocation(
                                        orderId: order.id,
                                        lat: pos.latitude,
                                        lng: pos.longitude,
                                      );
                                      messenger.showSnackBar(
                                        const SnackBar(
                                          content: Text('Location shared!'),
                                        ),
                                      );
                                    }
                                  } catch (_) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'GPS unavailable \u2014 enter coordinates manually below.',
                                        ),
                                      ),
                                    );
                                  } finally {
                                    if (mounted) {
                                      setState(() => _fetchingGps = false);
                                    }
                                  }
                                },
                          icon: const Icon(Icons.my_location, size: 16),
                          label: Text(
                            order.lastLat == null
                                ? 'Share Current Location (GPS)'
                                : 'Update Location (GPS)',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _latCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Manual Lat',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _lngCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Manual Lng',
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
                                double.tryParse(_latCtrl.text.trim()) ?? 0.3476;
                            final lng =
                                double.tryParse(_lngCtrl.text.trim()) ??
                                32.5825;
                            widget.store.shareSupplierOrderLocation(
                              orderId: order.id,
                              lat: lat,
                              lng: lng,
                            );
                          },
                          icon: const Icon(Icons.pin_drop, size: 16),
                          label: const Text('Save Manual Pin'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (order.status == SupplierOrderStatus.pending) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.executiveGreen,
                    foregroundColor: TmgColors.onBrand,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () => widget.store.updateSupplierOrderStatus(
                    orderId: order.id,
                    newStatus: SupplierOrderStatus.accepted,
                    actorSupplierId: widget.store.currentSupplierId,
                  ),
                  icon: const Icon(Icons.check_circle),
                  label: const Text('ACCEPT ORDER'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _declineCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Decline Reason (required to decline)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TmgColors.statusRed,
                  ),
                  onPressed: () {
                    final err = widget.store.updateSupplierOrderStatus(
                      orderId: order.id,
                      newStatus: SupplierOrderStatus.declined,
                      declineReason: _declineCtrl.text,
                      actorSupplierId: widget.store.currentSupplierId,
                    );
                    if (err != null && mounted) {
                      TmgMessenger.error(context, err);
                    }
                  },
                  icon: const Icon(Icons.cancel),
                  label: const Text('DECLINE ORDER'),
                ),
              ],
              if (order.status == SupplierOrderStatus.accepted)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () => widget.store.updateSupplierOrderStatus(
                    orderId: order.id,
                    newStatus: SupplierOrderStatus.preparing,
                    actorSupplierId: widget.store.currentSupplierId,
                  ),
                  icon: const Icon(Icons.inventory),
                  label: const Text('MARK PREPARING'),
                ),
              if (order.status == SupplierOrderStatus.preparing)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () => widget.store.updateSupplierOrderStatus(
                    orderId: order.id,
                    newStatus: SupplierOrderStatus.onTheWay,
                    actorSupplierId: widget.store.currentSupplierId,
                  ),
                  icon: const Icon(Icons.local_shipping),
                  label: const Text('START DELIVERY (ON THE WAY)'),
                ),
              if (order.status == SupplierOrderStatus.onTheWay) ...[
                OutlinedButton.icon(
                  onPressed: _pickDeliveryPhoto,
                  icon: const Icon(Icons.add_a_photo),
                  label: Text(
                    'Attach Delivery Photo (JPG/PNG only \u2022 ${_deliveryPhotos.length}/5)',
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.statusGreen,
                    foregroundColor: TmgColors.onBrand,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () => widget.store.updateSupplierOrderStatus(
                    orderId: order.id,
                    newStatus: SupplierOrderStatus.delivered,
                    newSupplierPhotos: _deliveryPhotos,
                    actorSupplierId: widget.store.currentSupplierId,
                  ),
                  icon: const Icon(Icons.done_all),
                  label: const Text('MARK DELIVERED'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
