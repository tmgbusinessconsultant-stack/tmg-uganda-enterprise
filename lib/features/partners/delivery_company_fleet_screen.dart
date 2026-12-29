// F2 family: docs/families/F2.md
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/delivery_company_models.dart';
import '../../models/partners/partner_job.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class DeliveryCompanyFleetScreen extends StatefulWidget {
  final TmgStore store;

  const DeliveryCompanyFleetScreen({super.key, required this.store});

  @override
  State<DeliveryCompanyFleetScreen> createState() =>
      _DeliveryCompanyFleetScreenState();
}

class _DeliveryCompanyFleetScreenState
    extends State<DeliveryCompanyFleetScreen> {
  String? _authenticatedCompanyId;
  String? _authenticatedDriverId;
  int _tabIndex = 0;

  // Minimal valid 1x1 PNG bytes for instant camera/evidence capture fallback when no file dialog is available
  static const String _sampleCapturedPodPngBase64 =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

  DeliveryCompanyProfile? get _authenticatedCompany {
    final id = _authenticatedCompanyId;
    if (id == null) return null;
    final company = widget.store.deliveryCompanies.companyById(id);
    if (company == null || company.isSuspended) return null;
    return company;
  }

  CompanyDriverAccount? get _authenticatedDriver {
    final comp = _authenticatedCompany;
    final drvId = _authenticatedDriverId;
    if (comp == null || drvId == null) return null;
    for (final d in widget.store.deliveryCompanies.driversForCompany(
      comp.companyId,
    )) {
      if (d.driverId == drvId && d.isActive) return d;
    }
    return null;
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    TmgMessenger.error(context, msg);
  }

  void _openRegisterCompanyDialog() {
    final nameCtrl = TextEditingController();
    final regCtrl = TextEditingController();
    final adminCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(text: '+974');
    final pinCtrl = TextEditingController();
    final cityCtrl = TextEditingController(text: 'Doha');
    double driverSplit = 70.0;
    final defaultCurrency = widget.store.activeBusiness.currencyCode;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          scrollable: true,
          title: const Text('Register 3PL Delivery Company'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Logistics Company Name',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: regCtrl,
                decoration: const InputDecoration(
                  labelText: 'Commercial Reg / CR Number (KYC)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: adminCtrl,
                decoration: const InputDecoration(
                  labelText: 'Fleet Manager / Admin Name',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Admin Phone',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cityCtrl,
                decoration: const InputDecoration(
                  labelText: 'Operating Hub / City',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Admin Security PIN (6 digits, non-sequential)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Driver Share: ${driverSplit.toInt()}% (Company: ${(100 - driverSplit).toInt()}%)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              Slider(
                value: driverSplit,
                min: 50,
                max: 90,
                divisions: 8,
                label: '${driverSplit.toInt()}%',
                onChanged: (v) => setDlg(() => driverSplit = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final res = widget.store.deliveryCompanies.registerCompany(
                  companyName: nameCtrl.text,
                  registrationNumber: regCtrl.text,
                  adminName: adminCtrl.text,
                  adminPhone: phoneCtrl.text,
                  adminPlainPin: pinCtrl.text,
                  city: cityCtrl.text.trim().isEmpty
                      ? 'Doha'
                      : cityCtrl.text.trim(),
                  currencyCode: defaultCurrency,
                  driverCommissionPercent: driverSplit,
                );
                if (res.error != null) {
                  _showSnack(res.error!, isError: true);
                  return;
                }
                widget.store.flushStorage();
                setState(() {
                  _authenticatedCompanyId = res.company!.companyId;
                  _authenticatedDriverId = null;
                });
                Navigator.pop(ctx);
                _showSnack(
                  'Registered ${res.company!.companyName}. Awaiting TMG Platform KYC verification.',
                );
              },
              child: const Text('Submit for KYC'),
            ),
          ],
        ),
      ),
    );
  }

  void _openAdminLoginDialog() {
    final companies = widget.store.deliveryCompanies.companies;
    if (companies.isEmpty) {
      _showSnack('No registered delivery companies yet.', isError: true);
      return;
    }
    String selectedCompanyId = companies.first.companyId;
    final pinCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          scrollable: true,
          title: const Text('3PL Company Admin Sign-In'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedCompanyId,
                decoration: const InputDecoration(
                  labelText: 'Select Delivery Company',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: companies
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.companyId,
                        child: Text('${c.companyName} (${c.city})'),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDlg(() => selectedCompanyId = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Admin Security PIN',
                  border: OutlineInputBorder(),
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
            FilledButton(
              onPressed: () {
                final authCompany = widget.store.deliveryCompanies
                    .authenticateCompanyAdmin(
                      companyId: selectedCompanyId,
                      plainPin: pinCtrl.text,
                    );
                if (authCompany == null) {
                  _showSnack(
                    'Authentication failed: invalid PIN or suspended company.',
                    isError: true,
                  );
                  return;
                }
                setState(() {
                  _authenticatedCompanyId = authCompany.companyId;
                  _authenticatedDriverId = null;
                });
                Navigator.pop(ctx);
                _showSnack('Signed in as ${authCompany.adminName}');
              },
              child: const Text('Sign In'),
            ),
          ],
        ),
      ),
    );
  }

  void _openDriverLoginDialog() {
    final companies = widget.store.deliveryCompanies.companies;
    if (companies.isEmpty) {
      _showSnack('No registered delivery companies yet.', isError: true);
      return;
    }
    String selectedCompanyId = companies.first.companyId;
    final driverIdCtrl = TextEditingController();
    final pinCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          scrollable: true,
          title: const Text('3PL Company Driver Sign-In'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedCompanyId,
                decoration: const InputDecoration(
                  labelText: 'Employer Company',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: companies
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.companyId,
                        child: Text(c.companyName),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDlg(() => selectedCompanyId = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: driverIdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Driver ID',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Driver Security PIN',
                  border: OutlineInputBorder(),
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
            FilledButton(
              onPressed: () {
                final authDriver = widget.store.deliveryCompanies
                    .authenticateCompanyDriver(
                      companyId: selectedCompanyId,
                      driverId: driverIdCtrl.text.trim(),
                      plainPin: pinCtrl.text,
                    );
                if (authDriver == null) {
                  _showSnack(
                    'Driver authentication failed or company unverified.',
                    isError: true,
                  );
                  return;
                }
                setState(() {
                  _authenticatedCompanyId = selectedCompanyId;
                  _authenticatedDriverId = authDriver.driverId;
                });
                Navigator.pop(ctx);
                _showSnack('Driver signed in: ${authDriver.fullName}');
              },
              child: const Text('Sign In as Driver'),
            ),
          ],
        ),
      ),
    );
  }

  void _openAddVehicleDialog(DeliveryCompanyProfile company) {
    final plateCtrl = TextEditingController();
    String vehicleType = 'Motorbike';
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          scrollable: true,
          title: const Text('Add Fleet Vehicle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: plateCtrl,
                decoration: const InputDecoration(
                  labelText: 'Plate Number',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: vehicleType,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Type',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Motorbike',
                    child: Text('Motorbike'),
                  ),
                  DropdownMenuItem(
                    value: 'Delivery Van',
                    child: Text('Delivery Van'),
                  ),
                  DropdownMenuItem(
                    value: 'Box Truck',
                    child: Text('Box Truck'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => vehicleType = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final res = widget.store.deliveryCompanies.registerVehicle(
                  companyId: company.companyId,
                  plateNumber: plateCtrl.text,
                  vehicleType: vehicleType,
                );
                if (res.error != null) {
                  _showSnack(res.error!, isError: true);
                  return;
                }
                widget.store.flushStorage();
                setState(() {});
                Navigator.pop(ctx);
                _showSnack(
                  'Added ${res.vehicle!.plateNumber} (${res.vehicle!.vehicleType})',
                );
              },
              child: const Text('Save Vehicle'),
            ),
          ],
        ),
      ),
    );
  }

  void _openAddDriverDialog(DeliveryCompanyProfile company) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(text: '+974');
    final licenseCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final vehicles = widget.store.deliveryCompanies.vehiclesForCompany(
      company.companyId,
    );
    String? selectedVehicleId = vehicles.isNotEmpty
        ? vehicles.first.vehicleId
        : null;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          scrollable: true,
          title: const Text('Onboard Company Driver'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Driver Full Name',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Driver Phone',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: licenseCtrl,
                decoration: const InputDecoration(
                  labelText: 'Driver License Number',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Driver Security PIN (6 digits, non-sequential)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              if (vehicles.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedVehicleId,
                  decoration: const InputDecoration(
                    labelText: 'Assigned Fleet Vehicle',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: vehicles
                      .map(
                        (v) => DropdownMenuItem(
                          value: v.vehicleId,
                          child: Text('${v.plateNumber} (${v.vehicleType})'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setDlg(() => selectedVehicleId = v),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final res = widget.store.deliveryCompanies.registerDriver(
                  companyId: company.companyId,
                  fullName: nameCtrl.text,
                  phone: phoneCtrl.text,
                  licenseNumber: licenseCtrl.text,
                  driverPlainPin: pinCtrl.text,
                  vehicleId: selectedVehicleId,
                );
                if (res.error != null) {
                  _showSnack(res.error!, isError: true);
                  return;
                }
                widget.store.flushStorage();
                setState(() {});
                Navigator.pop(ctx);
                _showSnack(
                  'Onboarded driver ${res.driver!.fullName} (ID: ${res.driver!.driverId})',
                );
              },
              child: const Text('Save Driver'),
            ),
          ],
        ),
      ),
    );
  }

  void _openAssignDriverDialog(DeliveryCompanyProfile company, PartnerJob job) {
    final drivers = widget.store.deliveryCompanies.driversForCompany(
      company.companyId,
    );
    if (drivers.isEmpty) {
      _showSnack(
        'Onboard at least one driver in the Fleet & Drivers tab first.',
        isError: true,
      );
      return;
    }
    String selectedDriverId = drivers.first.driverId;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          scrollable: true,
          title: Text('Dispatch ${job.title}'),
          content: DropdownButtonFormField<String>(
            initialValue: selectedDriverId,
            decoration: const InputDecoration(
              labelText: 'Assign Company Driver',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: drivers
                .map(
                  (d) => DropdownMenuItem(
                    value: d.driverId,
                    child: Text('${d.fullName} (${d.licenseNumber})'),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setDlg(() => selectedDriverId = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final err = widget.store.assignDriverToCompanyDispatch(
                  companyId: company.companyId,
                  jobId: job.jobId,
                  driverId: selectedDriverId,
                );
                if (err != null) {
                  _showSnack(err, isError: true);
                  return;
                }
                setState(() {});
                Navigator.pop(ctx);
                _showSnack('Driver dispatched to ${job.jobId}!');
              },
              child: const Text('Dispatch Driver'),
            ),
          ],
        ),
      ),
    );
  }

  void _openProofSettlementDialog(
    DeliveryCompanyProfile company,
    PartnerJob job,
  ) {
    final otpCtrl = TextEditingController();
    String? capturedPhotoDataUri;
    String photoFileName = '';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          scrollable: true,
          title: const Text('Verified Proof of Delivery & Settlement'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Upload photographic proof of handover (JPG/PNG) and enter recipient OTP.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await FilePicker.pickFiles(
                        type: FileType.image,
                      );
                      if (picked.isNotEmpty &&
                          (picked.first.path ?? '').isNotEmpty) {
                        final bytes = await File(picked.first.path!)
                            .readAsBytes();
                        final ext = (picked.first.extension ?? 'png')
                            .toLowerCase();
                        final mime = ext == 'jpg' || ext == 'jpeg'
                            ? 'image/jpeg'
                            : 'image/png';
                        setDlg(() {
                          photoFileName = picked.first.name;
                          capturedPhotoDataUri =
                              'data:$mime;base64,${base64Encode(Uint8List.fromList(bytes))}';
                        });
                      }
                    },
                    icon: const Icon(Icons.upload_file, size: 16),
                    label: const Text('Upload POD Photo'),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setDlg(() {
                        photoFileName = 'camera_pod_${job.jobId}.png';
                        capturedPhotoDataUri =
                            'data:image/png;base64,$_sampleCapturedPodPngBase64';
                      });
                    },
                    icon: const Icon(Icons.camera_alt_outlined, size: 16),
                    label: const Text('Capture Snapshot'),
                  ),
                ],
              ),
              if (photoFileName.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Attached Proof: $photoFileName',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.statusGreen,
                  ),
                ),
              ],
              if ((job.deliveryOtp ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Recipient Delivery OTP',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.statusGreen,
              ),
              onPressed: () {
                final err = widget.store.completeCompanyDeliveryAndSettle(
                  companyId: company.companyId,
                  jobId: job.jobId,
                  proofPhotoDataUri: capturedPhotoDataUri ?? '',
                  driverId: _authenticatedDriverId,
                  providedOtp: otpCtrl.text,
                );
                if (err != null) {
                  _showSnack(err, isError: true);
                  return;
                }
                setState(() {});
                Navigator.pop(ctx);
                _showSnack('Delivery verified & settled to wallets!');
              },
              child: const Text('Verify & Settle'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final company = _authenticatedCompany;
    final driver = _authenticatedDriver;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          '3PL Delivery Company Fleet Portal',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (company != null)
            IconButton(
              tooltip: 'Sign Out',
              onPressed: () {
                setState(() {
                  _authenticatedCompanyId = null;
                  _authenticatedDriverId = null;
                });
              },
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: company == null
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_shipping_outlined,
                      size: 56,
                      color: TmgColors.primaryNavy,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '3PL Fleet & Last-Mile Dispatch',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Register your logistics company for KYC review, or sign in as an authenticated Fleet Manager or Employed Driver.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: TmgColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                      ),
                      onPressed: _openRegisterCompanyDialog,
                      icon: const Icon(Icons.add_business),
                      label: const Text('Register 3PL Delivery Company'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _openAdminLoginDialog,
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      label: const Text('Fleet Manager Sign-In'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _openDriverLoginDialog,
                      icon: const Icon(Icons.two_wheeler_outlined),
                      label: const Text('Company Driver Sign-In'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                if (!company.isVerified)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    color: TmgColors.warningSurface,
                    child: const Row(
                      children: [
                        Icon(Icons.verified_user_outlined, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'KYC Verification Pending: Awaiting TMG Platform Admin approval before claiming live delivery jobs.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  color: TmgColors.primaryNavy.withValues(alpha: 0.06),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              driver != null
                                  ? '${company.companyName} \u2022 Driver: ${driver.fullName}'
                                  : '${company.companyName} (${company.city})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: TmgColors.statusGreen.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Split ${company.driverCommissionPercent.toInt()}/${(100 - company.driverCommissionPercent).toInt()}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: TmgColors.statusGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Company Net: ${company.currencyCode} ${company.totalCompanyRevenue.toStringAsFixed(2)} \u2022 Driver Payouts: ${company.currencyCode} ${company.totalDriverPayouts.toStringAsFixed(2)} \u2022 Delivered: ${company.completedDeliveries}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _tabIndex == 0
                      ? _buildDispatchTab(company, driver)
                      : _buildFleetTab(company),
                ),
              ],
            ),
      bottomNavigationBar: company == null
          ? null
          : NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.route_outlined),
                  label: 'Live Dispatch',
                ),
                NavigationDestination(
                  icon: Icon(Icons.two_wheeler_outlined),
                  label: 'Fleet & Drivers',
                ),
              ],
            ),
    );
  }

  Widget _buildDispatchTab(
    DeliveryCompanyProfile company,
    CompanyDriverAccount? driver,
  ) {
    final openDeliveryJobs = widget.store.claimableDeliveryJobsForCompany(
      company.companyId,
    );
    final companyJobs = widget.store.allPartnerJobs
        .where((j) => j.assignedPartnerId == company.companyId)
        .where((j) {
          if (driver == null) return true;
          final dsp = widget.store.deliveryCompanies.dispatchForJob(j.jobId);
          return dsp?.assignedDriverId == driver.driverId;
        })
        .toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text(
          'Active Company Dispatches',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 8),
        if (companyJobs.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'No active dispatches yet.',
                style: TextStyle(fontSize: 13, color: TmgColors.textSecondary),
              ),
            ),
          )
        else
          ...companyJobs.map((job) {
            final dispatch = widget.store.deliveryCompanies.dispatchForJob(
              job.jobId,
            );
            final isSettled = dispatch?.isSettled ?? false;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${job.title} (${job.currencyCode} ${job.partnerPayoutAmount.toStringAsFixed(2)})',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pickup: ${job.pickupLocation} \u2192 Drop-off: ${job.dropoffLocation}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      dispatch?.assignedDriverId == null
                          ? 'Status: Claimed \u2022 Awaiting Driver Assignment'
                          : isSettled
                          ? 'Status: Delivered & Settled (Driver: ${dispatch!.driverCompensation.toStringAsFixed(2)} | Company: ${dispatch.companyNetShare.toStringAsFixed(2)})'
                          : 'Status: ${dispatch!.status.name} (Driver: ${dispatch.assignedDriverId})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                    if (!isSettled) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (driver == null &&
                              dispatch?.status !=
                                  CompanyDeliveryDispatchStatus.pickedUp)
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _openAssignDriverDialog(company, job),
                              icon: const Icon(
                                Icons.person_pin_circle,
                                size: 16,
                              ),
                              label: Text(
                                dispatch?.assignedDriverId == null
                                    ? 'Assign Driver'
                                    : 'Reassign Driver',
                              ),
                            ),
                          if (dispatch?.assignedDriverId != null &&
                              dispatch?.status ==
                                  CompanyDeliveryDispatchStatus.driverAssigned)
                            OutlinedButton.icon(
                              onPressed: () {
                                final err = widget.store
                                    .confirmDriverPickupForCompany(
                                      companyId: company.companyId,
                                      jobId: job.jobId,
                                      driverId: dispatch!.assignedDriverId!,
                                    );
                                if (err != null) {
                                  _showSnack(err, isError: true);
                                  return;
                                }
                                setState(() {});
                                _showSnack('Pickup confirmed!');
                              },
                              icon: const Icon(
                                Icons.inventory_2_outlined,
                                size: 16,
                              ),
                              label: const Text('Confirm Pickup'),
                            ),
                          if (dispatch?.assignedDriverId != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: TmgColors.statusGreen,
                              ),
                              onPressed: () =>
                                  _openProofSettlementDialog(company, job),
                              icon: const Icon(Icons.verified, size: 16),
                              label: const Text('Submit Proof & Settle'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        if (driver == null) ...[
          const SizedBox(height: 14),
          const Text(
            'Open Eligible Delivery Jobs',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
          const SizedBox(height: 8),
          if (openDeliveryJobs.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'No eligible open delivery jobs right now.',
                  style: TextStyle(
                    fontSize: 13,
                    color: TmgColors.textSecondary,
                  ),
                ),
              ),
            )
          else
            ...openDeliveryJobs.map(
              (job) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(
                    '${job.title} \u2022 ${job.currencyCode} ${job.partnerPayoutAmount.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${job.pickupLocation} \u2192 ${job.dropoffLocation}',
                  ),
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                    ),
                    onPressed: () {
                      final err = widget.store
                          .claimPartnerJobForDeliveryCompany(
                            companyId: company.companyId,
                            jobId: job.jobId,
                          );
                      if (err != null) {
                        _showSnack(err, isError: true);
                        return;
                      }
                      setState(() {});
                      _showSnack('Claimed ${job.title}!');
                    },
                    child: const Text('Claim Job'),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildFleetTab(DeliveryCompanyProfile company) {
    final vehicles = widget.store.deliveryCompanies.vehiclesForCompany(
      company.companyId,
    );
    final drivers = widget.store.deliveryCompanies.driversForCompany(
      company.companyId,
    );

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Fleet Vehicles (${vehicles.length})',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            if (_authenticatedDriverId == null)
              OutlinedButton.icon(
                onPressed: () => _openAddVehicleDialog(company),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Vehicle'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ...vehicles.map(
          (v) => Card(
            child: ListTile(
              leading: const Icon(
                Icons.two_wheeler,
                color: TmgColors.primaryNavy,
              ),
              title: Text(
                v.plateNumber,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(v.vehicleType),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Employed Drivers (${drivers.length})',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            if (_authenticatedDriverId == null)
              OutlinedButton.icon(
                onPressed: () => _openAddDriverDialog(company),
                icon: const Icon(Icons.person_add_alt_1, size: 16),
                label: const Text('Add Driver'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ...drivers.map(
          (d) => Card(
            child: ListTile(
              leading: const Icon(
                Icons.badge_outlined,
                color: TmgColors.primaryNavy,
              ),
              title: Text(
                d.fullName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'ID: ${d.driverId} \u2022 License: ${d.licenseNumber} \u2022 Active: ${d.activeDispatches}',
              ),
              trailing: Text(
                '${company.currencyCode} ${d.earnedBalance.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: TmgColors.statusGreen,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
