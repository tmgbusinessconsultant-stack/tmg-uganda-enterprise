import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/config/market_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/water_customer_model.dart';
import '../../services/offline/tmg_store.dart';
import '../../widgets/country_phone_field.dart';

class WaterCustomerRegistrationScreen extends StatefulWidget {
  final TmgStore store;
  final String? defaultBranchId;
  const WaterCustomerRegistrationScreen({
    super.key,
    required this.store,
    this.defaultBranchId,
  });
  @override
  State<WaterCustomerRegistrationScreen> createState() =>
      _WaterCustomerRegistrationScreenState();
}

class _WaterCustomerRegistrationScreenState
    extends State<WaterCustomerRegistrationScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _meterCtrl = TextEditingController();
  final _readingCtrl = TextEditingController(text: '0');
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  late String _selectedBranchId;
  String? _selectedZoneId;
  WaterCustomerStatus _status = WaterCustomerStatus.active;
  bool _fetchingGps = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final branches = widget.store.activeBusiness.branches;
    _selectedBranchId =
        (widget.defaultBranchId != null &&
            widget.defaultBranchId != 'ALL' &&
            branches.any((b) => b.id == widget.defaultBranchId))
        ? widget.defaultBranchId!
        : (branches.isNotEmpty ? branches.first.id : '');
    final zones = widget.store.waterZonesForActiveCompany();
    if (zones.isNotEmpty) {
      _selectedZoneId = zones.first.id;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _meterCtrl.dispose();
    _readingCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _captureGps() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _fetchingGps = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        messenger.showSnackBar(
          const SnackBar(
            backgroundColor: TmgColors.statusRed,
            content: Text(
              'GPS permission denied - enter coordinates manually if needed.',
            ),
          ),
        );
      } else {
        final pos = await Geolocator.getCurrentPosition();
        _latCtrl.text = pos.latitude.toStringAsFixed(5);
        _lngCtrl.text = pos.longitude.toStringAsFixed(5);
        messenger.showSnackBar(
          const SnackBar(content: Text('Customer GPS coordinates captured!')),
        );
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'GPS unavailable - enter coordinates manually if needed.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _fetchingGps = false);
      }
    }
  }

  Future<void> _promptAddZone() async {
    final zoneCtrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: const Text('Add Service Zone'),
        content: TextField(
          controller: zoneCtrl,
          decoration: const InputDecoration(
            labelText: 'Zone Name (e.g. Zone D - Wakiso)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, zoneCtrl.text.trim()),
            child: const Text('Save Zone'),
          ),
        ],
      ),
    );
    if (created != null && created.isNotEmpty) {
      final err = widget.store.addWaterZone(
        branchId: _selectedBranchId,
        name: created,
      );
      if (!mounted) {
        return;
      }
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: TmgColors.statusRed, content: Text(err)),
        );
        return;
      }
      final updatedZones = widget.store.waterZonesForActiveCompany();
      setState(() => _selectedZoneId = updatedZones.last.id);
    }
  }

  void _submit() {
    if (_isSubmitting) {
      return;
    }
    setState(() => _isSubmitting = true);
    final zones = widget.store.waterZonesForActiveCompany();
    final zoneMatch = zones.where((z) => z.id == _selectedZoneId).toList();
    final zoneName = zoneMatch.isNotEmpty
        ? zoneMatch.first.name
        : 'General Zone';
    final err = widget.store.registerWaterCustomer(
      branchId: _selectedBranchId,
      zoneId: _selectedZoneId ?? '',
      zoneName: zoneName,
      fullName: _nameCtrl.text,
      phone: _phoneCtrl.text,
      address: _addressCtrl.text,
      meterNumber: _meterCtrl.text,
      initialReading: double.tryParse(_readingCtrl.text.trim()) ?? 0.0,
      latitude: double.tryParse(_latCtrl.text.trim()),
      longitude: double.tryParse(_lngCtrl.text.trim()),
      status: _status,
    );
    if (err != null) {
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: TmgColors.statusRed, content: Text(err)),
      );
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final zones = widget.store.waterZonesForActiveCompany();
    final marketCfg = MarketConfig.forMarket(
      biz.currencyCode == 'UGX' ? TmgMarket.uganda : TmgMarket.global,
    );
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'Register Water Customer',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _selectedBranchId.isEmpty ? null : _selectedBranchId,
            decoration: const InputDecoration(
              labelText: 'Assigned Branch *',
              border: OutlineInputBorder(),
            ),
            items: biz.branches
                .map((b) => DropdownMenuItem(value: b.id, child: Text(b.name)))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() => _selectedBranchId = v);
              }
            },
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final isCompact = constraints.maxWidth < 380 || textScale > 1.25;
              final zoneDropdown = DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: zones.any((z) => z.id == _selectedZoneId)
                    ? _selectedZoneId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Service Area Zone *',
                  border: OutlineInputBorder(),
                ),
                items: zones
                    .map(
                      (z) => DropdownMenuItem(value: z.id, child: Text(z.name)),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedZoneId = v),
              );
              final addZoneBtn = SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _promptAddZone,
                  icon: const Icon(Icons.add_location_alt, size: 17),
                  label: const Text('+ Zone'),
                ),
              );
              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    zoneDropdown,
                    const SizedBox(height: 8),
                    addZoneBtn,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: zoneDropdown),
                  const SizedBox(width: 8),
                  addZoneBtn,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Customer Full Name *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          CountryPhoneField(
            controller: _phoneCtrl,
            marketConfig: marketCfg,
            externalDialCode: biz.dialCode,
            labelText: 'Customer Phone Number *',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _addressCtrl,
            decoration: const InputDecoration(
              labelText: 'Plot / Village / Street Address',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final isCompact = constraints.maxWidth < 380 || textScale > 1.25;
              final meterField = TextField(
                controller: _meterCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Unique Meter Number *',
                  hintText: 'e.g. MTR-2026-001',
                  border: OutlineInputBorder(),
                ),
              );
              final initReadingField = TextField(
                controller: _readingCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Initial Reading',
                  border: OutlineInputBorder(),
                ),
              );
              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    meterField,
                    const SizedBox(height: 8),
                    initReadingField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 3, child: meterField),
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: initReadingField),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<WaterCustomerStatus>(
            isExpanded: true,
            initialValue: _status,
            decoration: const InputDecoration(
              labelText: 'Connection Status',
              border: OutlineInputBorder(),
            ),
            items: WaterCustomerStatus.values
                .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() => _status = v);
              }
            },
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blueGrey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.blueGrey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'METER GPS LOCATION (OPTIONAL)',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 11.5,
                    color: TmgColors.primaryNavy,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.executiveGreen,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _fetchingGps ? null : _captureGps,
                  icon: const Icon(Icons.my_location, size: 17),
                  label: Text(
                    _fetchingGps
                        ? 'Capturing GPS...'
                        : 'Capture Current GPS Coordinates',
                  ),
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final textScale = MediaQuery.textScalerOf(context)
                        .scale(1.0);
                    final isCompact =
                        constraints.maxWidth < 380 || textScale > 1.25;
                    final latField = TextField(
                      controller: _latCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Latitude',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    );
                    final lngField = TextField(
                      controller: _lngCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Longitude',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    );
                    if (isCompact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          latField,
                          const SizedBox(height: 8),
                          lngField,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: latField),
                        const SizedBox(width: 8),
                        Expanded(child: lngField),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
            onPressed: _isSubmitting ? null : _submit,
            icon: const Icon(Icons.person_add),
            label: const Text(
              'REGISTER WATER CUSTOMER',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
