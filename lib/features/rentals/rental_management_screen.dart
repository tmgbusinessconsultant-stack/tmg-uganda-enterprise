// F2 family: docs/families/F2.md
import 'package:intl/intl.dart';

import '../../core/localization/language_governance_engine.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/bos_architecture.dart';
import '../../widgets/country_phone_field.dart';

import 'package:flutter/material.dart';

import '../../services/exports/voucher_print_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/rental_model.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class RentalManagementScreen extends StatefulWidget {
  final TmgStore store;
  const RentalManagementScreen({super.key, required this.store});
  @override
  State<RentalManagementScreen> createState() => _RentalManagementScreenState();
}

class _RentalManagementScreenState extends State<RentalManagementScreen> {
  int _tab = 0;
  String _q = '';
  Future<void> _notifyTenantWhatsApp(dynamic u) async {
    final digits = u.tenantPhone.toString().replaceAll(RegExp(r'[^0-9]'), '');
    final msg =
        'TMG Property & Rentals Statement\n'
        'Property: ${u.propertyName} | Unit: ${u.unitNumber}\n'
        'Tenant: ${u.tenantName}\n'
        'Monthly Rent: ${widget.store.formatMoney(u.monthlyRentUGX)}\n'
        'Balance / Arrears Due: ${widget.store.formatMoney(u.arrearsUGX)}';
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: digits.isEmpty ? '' : '/$digits',
      queryParameters: {'text': msg},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      TmgMessenger.info(
        context,
        'Prepared rent notice for ${u.tenantName} (${u.unitNumber})',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!BosGovernanceGuard.isModuleAllowed(
      widget.store.activeBusiness.businessType,
      'rentals',
    )) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: TmgColors.primaryNavy,
          foregroundColor: TmgColors.onBrand,
          title: const Text('Sector Module Restricted'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Property & Rental Management is only active for registered Real Estate & Rental businesses.',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ),
      );
    }
    final units = widget.store.rentalUnits
        .where(
          (u) =>
              _q.isEmpty ||
              '${u.propertyName} ${u.unitNumber} ${u.tenantName} ${u.tenantPhone}'
                  .toLowerCase()
                  .contains(_q),
        )
        .toList();
    final payments = widget.store.rentPayments
        .where(
          (p) =>
              _q.isEmpty ||
              '${p.tenantName} ${p.unitLabel}'.toLowerCase().contains(_q),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Rental Property & Tenant Management',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: TmgColors.onBrand,
            padding: const EdgeInsets.all(10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    icon: const Icon(Icons.apartment, size: 16),
                    label: Text('Units & Arrears (${units.length})'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: const Icon(Icons.receipt_long, size: 16),
                    label: Text('Rent Receipts (${payments.length})'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                TextField(
                  onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search property, unit, tenant',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                if (_tab == 0) ...[
                  Card(
                    color: TmgColors.infoSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'RENT COLLECTED / ARREARS DUE',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: TmgColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Paid: ${widget.store.formatMoney(widget.store.totalRentCollectedUGX)} \u2022 Due: ${widget.store.formatMoney(widget.store.totalRentalArrearsUGX)}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.primaryNavy,
                              foregroundColor: TmgColors.onBrand,
                            ),
                            onPressed: () => _showAddUnitDialog(context),
                            icon: const Icon(Icons.add_home, size: 20),
                            label: const Text('Add Unit'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (units.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          _q.isNotEmpty ? 'No units match your search.' : 'No rental units added yet. Tap "+ Add Unit" to register shops, apartments, or houses and track tenant rent arrears.',
                        ),
                      ),
                    )
                  else
                    ...units.map(
                      (u) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: u.isOccupied
                                        ? TmgColors.statusGreen
                                        : TmgColors.textMuted,
                                    child: Icon(
                                      u.isOccupied
                                          ? Icons.person
                                          : Icons.door_front_door,
                                      color: TmgColors.onBrand,
                                      size: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${u.propertyName} \u2022 ${u.unitNumber}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tenant: ${u.isOccupied ? "${u.tenantName} (${u.tenantPhone})" : "VACANT"}\n'
                                'Monthly Rent: ${widget.store.formatMoney(u.monthlyRentUGX)} \u2022 Arrears: ${widget.store.formatMoney(u.arrearsUGX)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: u.arrearsUGX > 0
                                      ? TmgColors.statusRed
                                      : TmgColors.textPrimary,
                                  fontWeight: u.arrearsUGX > 0
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TmgColors.primaryNavy,
                                      foregroundColor: TmgColors.onBrand,
                                    ),
                                    onPressed: () =>
                                        _showCollectRentDialog(context, u),
                                    icon: const Icon(Icons.payments, size: 16),
                                    label: const Text(
                                      'Collect / Bill Rent',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  if (u.isOccupied)
                                    OutlinedButton.icon(
                                      onPressed: () => _notifyTenantWhatsApp(u),
                                      icon: const Icon(
                                        Icons.chat,
                                        size: 16,
                                        color: TmgColors.statusGreen,
                                      ),
                                      label: const Text(
                                        'Notify Tenant',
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
                if (_tab == 1) ...[
                  if (payments.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No rent receipts recorded yet.'),
                      ),
                    )
                  else
                    ...payments.map(
                      (p) => Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.verified,
                            color: TmgColors.statusGreen,
                          ),
                          title: Text(
                            '${p.unitLabel} \u2022 ${p.tenantName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            '${p.periodLabel} \u2022 ${p.paymentMethod} \u2022 ${DateFormat('dd MMM yyyy').format(p.paidAt)}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '+${widget.store.formatMoney(p.amountUGX)}',
                                style: const TextStyle(
                                  color: TmgColors.statusGreen,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Share Rent Receipt PDF (WhatsApp)',
                                icon: const Icon(
                                  Icons.picture_as_pdf,
                                  color: TmgColors.primaryNavy,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    VoucherPrintService.showVoucherPreviewSheet(
                                      initialLanguage:
                                          SupportedLanguage.fromCode(
                                            widget.store.preferredLanguageCode,
                                          ),
                                      context: context,
                                      business: widget.store.activeBusiness,
                                      voucherTitle: 'Official Rent Receipt',
                                      referenceCode:
                                          'RENT-${p.unitLabel.replaceAll(" ", "")}',
                                      partyLabel: 'Tenant',
                                      partyName:
                                          '${p.tenantName} (${p.unitLabel})',
                                      lineItems: {
                                        'Rent Period': p.periodLabel,
                                        'Payment Method': p.paymentMethod,
                                        'Date Paid': DateFormat('dd MMM yyyy')
                                            .format(p.paidAt),
                                      },
                                      totalLabel: 'RENT RECEIVED:',
                                      totalAmountUGX: p.amountUGX,
                                      footerNote: 'Thank you for your timely rent payment!',
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAddUnitDialog(BuildContext context) {
    final propCtrl = TextEditingController();
    final unitCtrl = TextEditingController();
    final rentCtrl = TextEditingController();
    final tenantCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final paidCtrl = TextEditingController(text: '0');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: const Text('+ Add Rental Property / Unit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: propCtrl,
              decoration: const InputDecoration(
                labelText: 'Property / Building Name *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: unitCtrl,
              decoration: const InputDecoration(
                labelText: 'Unit / Shop Number *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: rentCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Monthly Rent () *',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: tenantCtrl,
              decoration: const InputDecoration(
                labelText: 'Tenant Name (Leave blank if vacant)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            CountryPhoneField(
              controller: phoneCtrl,
              marketConfig: widget.store.marketConfig,
              initialDialCode: widget.store.activeBusiness.dialCode,
              labelText: 'Tenant Phone (Optional)',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: paidCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Initial Rent Paid ()',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () {
              final rent = double.tryParse(rentCtrl.text) ?? 0;
              if (propCtrl.text.trim().isEmpty ||
                  unitCtrl.text.trim().isEmpty ||
                  rent <= 0) {
                TmgMessenger.error(
                  context,
                  'Enter property, unit and rent above 0.',
                );
                return;
              }
              widget.store.addRentalUnit(
                propertyName: propCtrl.text,
                unitNumber: unitCtrl.text,
                monthlyRentUGX: rent,
                tenantName: tenantCtrl.text,
                tenantPhone: phoneCtrl.text,
                initialPaidUGX: double.tryParse(paidCtrl.text) ?? 0,
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Save Unit'),
          ),
        ],
      ),
    );
  }

  void _showCollectRentDialog(BuildContext context, RentalUnitModel unit) {
    final periodCtrl = TextEditingController(
      text: DateFormat('MMMM yyyy').format(DateTime.now()),
    );
    final amtCtrl = TextEditingController(
      text: unit.monthlyRentUGX.toStringAsFixed(0),
    );
    String method = 'MTN MoMo';
    bool addNewMonthBill = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          scrollable: true,
          title: Text('Rent: ${unit.propertyName} (${unit.unitNumber})'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: periodCtrl,
                decoration: const InputDecoration(
                  labelText: 'Rent Month / Period',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Amount Collected ()',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField(
                isExpanded: true,
                initialValue: method,
                decoration: const InputDecoration(
                  labelText: 'Payment Method',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const ['MTN MoMo', 'Airtel Money', 'Cash', 'Bank']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) method = v;
                },
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Also add new monthly rent invoice',
                  style: TextStyle(fontSize: 12),
                ),
                value: addNewMonthBill,
                onChanged: (v) =>
                    setDlgState(() => addNewMonthBill = v ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.statusGreen,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: () {
                final err = widget.store.recordRentPayment(
                  unitId: unit.id,
                  periodLabel: periodCtrl.text,
                  amountUGX: double.tryParse(amtCtrl.text) ?? 0,
                  paymentMethod: method,
                  addNewMonthBill: addNewMonthBill,
                );
                if (err != null) {
                  TmgMessenger.error(context, err);
                  return;
                }
                setState(() {});
                Navigator.pop(ctx);
              },
              child: const Text('Record Rent'),
            ),
          ],
        ),
      ),
    );
  }
}
