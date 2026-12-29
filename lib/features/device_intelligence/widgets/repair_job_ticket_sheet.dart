// F6 family: docs/families/F6.md
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/business_types.dart';
import '../../../core/forms/dynamic_industry_form_renderer.dart';
import '../../../core/forms/industry_validation_engine.dart';
import '../../../core/forms/industry_form_metadata.dart';
import '../../../core/forms/responsive_form_framework.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/catalog_item_model.dart';
import '../../../services/exports/receipt_print_service.dart';
import '../../../services/offline/tmg_store.dart';
import '../services/device_intelligence_engine.dart';

import '../../../widgets/tmg_messenger.dart';

class RepairTicketRecord {
  final String ticketId;
  final String branchId;
  final String customerName;
  final String customerPhone;
  final String deviceModel;
  final String serialOrImei;
  final String faultNotes;
  final double laborFee;
  final List<Map<String, dynamic>> spareParts;
  String status;
  final String? certificateId;
  final Map<String, dynamic> industryAttributes;
  final DateTime createdAt;
  RepairTicketRecord({
    required this.ticketId,
    required this.branchId,
    required this.customerName,
    required this.customerPhone,
    required this.deviceModel,
    required this.serialOrImei,
    required this.faultNotes,
    required this.laborFee,
    required this.spareParts,
    this.status = 'Intake',
    this.certificateId,
    this.industryAttributes = const {},
    required this.createdAt,
  });
  double get partsTotal => spareParts.fold<double>(
    0.0,
    (sum, p) =>
        sum +
        ((p['price'] as num?)?.toDouble() ?? 0.0) *
            ((p['qty'] as num?)?.toInt() ?? 1),
  );
  double get grandTotal => laborFee + partsTotal;
}

class RepairJobTicketSheet extends StatefulWidget {
  final TmgStore store;
  final String branchId;
  const RepairJobTicketSheet({
    super.key,
    required this.store,
    required this.branchId,
  });
  @override
  State<RepairJobTicketSheet> createState() => _RepairJobTicketSheetState();
}

class _RepairJobTicketSheetState extends State<RepairJobTicketSheet> {
  static final List<RepairTicketRecord> _tickets = <RepairTicketRecord>[];
  final _custNameCtrl = TextEditingController();
  final _custPhoneCtrl = TextEditingController();
  final _deviceCtrl = TextEditingController();
  final _serialCtrl = TextEditingController();
  final _faultCtrl = TextEditingController();
  final _laborCtrl = TextEditingController(text: '0');
  final List<CatalogItemModel> _selectedParts = <CatalogItemModel>[];
  bool _showIntakeForm = false;
  String? _intakeError;
  late final IndustryFormSchema _sectorSchema;
  final Map<String, TextEditingController> _sectorControllers = {};
  final Map<String, String> _sectorDropdowns = {};
  @override
  void initState() {
    super.initState();
    final bizSector = widget.store.activeBusiness.businessType;
    final effectiveSchemaSector =
        (bizSector == BusinessType.hardware ||
            bizSector == BusinessType.service ||
            bizSector == BusinessType.logistics)
        ? bizSector
        : BusinessType.service;
    _sectorSchema = IndustryFormMetadataRegistry.schemaFor(
      effectiveSchemaSector,
    );
    for (final f in _sectorSchema.fields) {
      if (f.fieldType == SectorFieldType.dropdown && f.options.isNotEmpty) {
        _sectorDropdowns[f.key] = f.options.first;
      }
    }
    final engine = DeviceIntelligenceEngine.instance;
    if (engine.scans.isNotEmpty) {
      final latest = engine.scans.first;
      _deviceCtrl.text = latest.model;
      _serialCtrl.text = latest.imeiOrSerial;
      if (latest.overallHealthScore < 85) {
        _faultCtrl.text =
            'Diagnostic Health ${latest.overallHealthScore}/100 - Hardware service & tune-up';
      }
    }
  }

  @override
  void dispose() {
    _custNameCtrl.dispose();
    _custPhoneCtrl.dispose();
    _deviceCtrl.dispose();
    _serialCtrl.dispose();
    _faultCtrl.dispose();
    _laborCtrl.dispose();
    for (final c in _sectorControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _syncTicketOnline(RepairTicketRecord t) async {
    try {
      await http
          .post(
            Uri.parse(
              'https://tmg-render-backend.onrender.com/api/device-intel/repair-tickets',
            ),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'ticketId': t.ticketId,
              'businessId': widget.store.activeBusiness.id,
              'branchId': t.branchId,
              'customerName': t.customerName,
              'customerPhone': t.customerPhone,
              'deviceModel': t.deviceModel,
              'serialOrImei': t.serialOrImei,
              'faultNotes': t.faultNotes,
              'laborFee': t.laborFee,
              'partsTotal': t.partsTotal,
              'grandTotal': t.grandTotal,
              'status': t.status,
              'certificateId': t.certificateId ?? '',
              'industryAttributes': t.industryAttributes,
              'createdAt': t.createdAt.toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 6));
    } catch (_) {}
  }

  void _createTicket() {
    final cust = _custNameCtrl.text.trim();
    final dev = _deviceCtrl.text.trim();
    if (cust.isEmpty || dev.isEmpty) {
      setState(() => _intakeError = 'Enter Customer Name and Device Model.');
      return;
    }
    final schemaErr = DynamicIndustryFormRenderer.validateRequired(
      schema: _sectorSchema,
      controllers: _sectorControllers,
      dropdownValues: _sectorDropdowns,
    );
    if (schemaErr != null) {
      setState(() => _intakeError = schemaErr);
      return;
    }
    setState(() => _intakeError = null);

    final engine = DeviceIntelligenceEngine.instance;
    final matchingCert = engine.certificates.where(
      (c) =>
          c.imeiOrSerial.toLowerCase() == _serialCtrl.text.trim().toLowerCase(),
    );
    final ticketId =
        'REP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final partsList = _selectedParts
        .map(
          (p) => {
            'id': p.id,
            'name': p.name,
            'price': p.sellingPriceUGX,
            'qty': 1,
          },
        )
        .toList();
    final parsedLabor = double.tryParse(_laborCtrl.text.trim()) ?? 0.0;
    final valResult = IndustryValidationEngine.validateCatalogEntry(
      sector: _sectorSchema.sector,
      itemName: dev,
      sellingPrice: parsedLabor > 0 ? parsedLabor : 1.0,
      costPrice: 0,
      trackStock: false,
      openingQty: 0,
      controllers: _sectorControllers,
      dropdownValues: _sectorDropdowns,
    );
    if (!valResult.isValid) {
      setState(() => _intakeError = valResult.firstError);
      return;
    }
    final attrMap = DynamicIndustryFormRenderer.extractAttributeMap(
      schema: _sectorSchema,
      controllers: _sectorControllers,
      dropdownValues: _sectorDropdowns,
    );
    final rec = RepairTicketRecord(
      ticketId: ticketId,
      branchId: widget.branchId,
      customerName: cust,
      customerPhone: _custPhoneCtrl.text.trim(),
      deviceModel: dev,
      serialOrImei: _serialCtrl.text.trim().isEmpty
          ? 'N/A'
          : _serialCtrl.text.trim(),
      faultNotes: DynamicIndustryFormRenderer.serializeAttributes(
        schema: _sectorSchema,
        controllers: _sectorControllers,
        dropdownValues: _sectorDropdowns,
        baseNotes: _faultCtrl.text.trim().isEmpty
            ? 'General Inspection & Service'
            : _faultCtrl.text.trim(),
      ),
      laborFee: parsedLabor,
      spareParts: partsList,
      status: engine.scans.isNotEmpty ? 'Diagnosed' : 'Intake',
      certificateId: matchingCert.isNotEmpty
          ? matchingCert.first.certificateId
          : null,
      industryAttributes: attrMap,
      createdAt: DateTime.now(),
    );
    setState(() {
      _tickets.insert(0, rec);
      _showIntakeForm = false;
      _selectedParts.clear();
    });
    _syncTicketOnline(rec);
  }

  void _sendWhatsAppStatus(RepairTicketRecord t) {
    final biz = widget.store.activeBusiness;
    final wa = ReceiptPrintService.normalizeUgandaWhatsAppDigits(
      t.customerPhone,
      currencyCode: biz.currencyCode,
    );
    if (wa == null) {
      TmgMessenger.info(
        context,
        'Add a valid customer phone number for WhatsApp.',
      );
      return;
    }
    final certLine = t.certificateId != null
        ? '\nVerified Health Certificate: https://tmg-render-backend.onrender.com/verify/${Uri.encodeComponent(t.certificateId!)}'
        : '';
    final msg =
        '*${biz.businessName.toUpperCase()} - REPAIR UPDATE*\nTicket ID: *${t.ticketId}*\nDevice: ${t.deviceModel} (${t.serialOrImei})\nStatus: *${t.status.toUpperCase()}*\nEstimated / Final Total: *${widget.store.formatMoney(t.grandTotal)}*$certLine\nThank you for choosing ${biz.businessName}!';
    final uri = Uri.https('wa.me', '/$wa', {'text': msg});
    launchUrl(
      uri,
      mode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }

  void _sendTicketToPosCart(RepairTicketRecord t) {
    final messenger = ScaffoldMessenger.of(context);
    final branchItems = widget.store.itemsForBranch(widget.branchId);
    int addedCount = 0;
    for (final sp in t.spareParts) {
      final match = branchItems.where((c) => c.id == sp['id']);
      if (match.isNotEmpty && !match.first.isOutOfStock) {
        widget.store.addToCart(match.first, (sp['qty'] as num?)?.toInt() ?? 1);
        addedCount++;
      }
    }
    if (t.laborFee > 0) {
      final laborItem = CatalogItemModel(
        id: 'repair_labor_${t.ticketId}',
        businessId: widget.store.activeBusiness.id,
        branchId: widget.branchId,
        name: 'Repair Service (${t.ticketId} - ${t.deviceModel})',
        category: 'Repair & IT Services',
        costPriceUGX: 0,
        sellingPriceUGX: t.laborFee,
        currencyCode: widget.store.activeBusiness.currencyCode,
        trackStock: false,
        stockQty: 999,
        description: t.faultNotes,
      );
      widget.store.addToCart(laborItem, 1);
      addedCount++;
    }
    setState(() => t.status = 'Ready for Pickup');
    _syncTicketOnline(t);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Added $addedCount repair line(s) for ${t.customerName} (${t.ticketId}) to POS Cart!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final branchParts = widget.store
        .itemsForBranch(widget.branchId)
        .where((c) => !c.isOutOfStock)
        .take(25)
        .toList();
    final visibleTickets = _tickets
        .where((t) => t.branchId == widget.branchId)
        .toList();
    return DraggableScrollableSheet(
      initialChildSize: 0.84,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollCtrl) => Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: TmgColors.onBrand,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(
          controller: scrollCtrl,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.build_circle,
                  color: TmgColors.primaryNavy,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Repair Job Tickets & Spare Parts',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: () =>
                      setState(() => _showIntakeForm = !_showIntakeForm),
                  icon: Icon(
                    _showIntakeForm ? Icons.close : Icons.add,
                    size: 16,
                  ),
                  label: Text(_showIntakeForm ? 'Cancel' : 'New Ticket'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Auto-links Device Studio diagnostics, deducts branch spare parts, sends WhatsApp updates, and bills to POS.',
              style: TextStyle(fontSize: 12, color: TmgColors.textSecondary),
            ),
            if (_showIntakeForm) ...[
              const SizedBox(height: 12),
              Card(
                color: TmgColors.background,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_intakeError != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: TmgColors.negativeSurface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: TmgColors.statusRed),
                          ),
                          child: Text(
                            _intakeError!,
                            style: const TextStyle(
                              color: TmgColors.statusRed,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ResponsiveFormSection(
                        title: 'New Repair Intake Ticket',
                        subtitle: 'Responsive 1-col mobile / 2-col tablet & desktop intake',
                        icon: Icons.build_outlined,
                        child: ResponsiveFormGrid(
                          maxColumns: 2,
                          children: [
                            TextField(
                              controller: _custNameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Customer Name *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            TextField(
                              controller: _custPhoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'WhatsApp Phone',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            TextField(
                              controller: _deviceCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Device Model *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            TextField(
                              controller: _serialCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Serial / IMEI',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            TextField(
                              controller: _faultCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Fault / Service Scope',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            TextField(
                              controller: _laborCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText:
                                    'Labor Fee (${widget.store.activeBusiness.currencyCode})',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DynamicIndustryFormRenderer(
                        schema: _sectorSchema,
                        controllers: _sectorControllers,
                        dropdownValues: _sectorDropdowns,
                        onDropdownChanged: (key, val) {
                          setState(() => _sectorDropdowns[key] = val);
                        },
                      ),
                      if (branchParts.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Attach Spare Parts from Branch Catalog:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: branchParts.map((part) {
                            final picked = _selectedParts.any(
                              (p) => p.id == part.id,
                            );
                            return FilterChip(
                              label: Text(
                                '${part.name} (${widget.store.formatMoney(part.sellingPriceUGX)})',
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: picked,
                              onSelected: (v) {
                                setState(() {
                                  if (v) {
                                    _selectedParts.add(part);
                                  } else {
                                    _selectedParts.removeWhere(
                                      (p) => p.id == part.id,
                                    );
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.statusGreen,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: _createTicket,
                          icon: const Icon(
                            Icons.check_circle_outline,
                            size: 20,
                          ),
                          label: const Text('Save Repair Ticket & Sync'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const Divider(height: 22),
            if (visibleTickets.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    'No active repair tickets yet. Tap "New Ticket" to log a device intake.',
                    style: TextStyle(color: TmgColors.textSecondary),
                  ),
                ),
              )
            else
              ...visibleTickets.map(
                (t) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${t.ticketId} - ${t.deviceModel} (${t.serialOrImei})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            DropdownButton(
                              value: t.status,
                              underline: const SizedBox.shrink(),
                              items:
                                  const [
                                        'Intake',
                                        'Diagnosed',
                                        'Awaiting Parts',
                                        'Ready for Pickup',
                                        'Paid',
                                      ]
                                      .map(
                                        (s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(
                                            s,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (val) {
                                if (val == null) return;
                                setState(() => t.status = val);
                                _syncTicketOnline(t);
                              },
                            ),
                          ],
                        ),
                        Text(
                          'Customer: ${t.customerName}${t.customerPhone.isNotEmpty ? " (${t.customerPhone})" : ""} - ${DateFormat('dd MMM HH:mm').format(t.createdAt)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Scope: ${t.faultNotes} - Parts: ${t.spareParts.length} - Total: ${widget.store.formatMoney(t.grandTotal)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _sendWhatsAppStatus(t),
                              icon: const Icon(
                                Icons.chat,
                                size: 16,
                                color: Color(0xFF16A34A),
                              ),
                              label: const Text(
                                'WhatsApp Update',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TmgColors.primaryNavy,
                                foregroundColor: TmgColors.onBrand,
                              ),
                              onPressed: () => _sendTicketToPosCart(t),
                              icon: const Icon(Icons.point_of_sale, size: 16),
                              label: const Text(
                                'Bill to POS Cart',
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
          ],
        ),
      ),
    );
  }
}
