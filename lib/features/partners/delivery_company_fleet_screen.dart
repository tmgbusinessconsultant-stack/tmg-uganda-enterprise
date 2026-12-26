import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/delivery_company_models.dart';
import '../../models/partners/partner_job.dart';
import '../../services/offline/tmg_store.dart';

class DeliveryCompanyFleetScreen extends StatefulWidget {
  final TmgStore store;

  const DeliveryCompanyFleetScreen({super.key, required this.store});

  @override
  State<DeliveryCompanyFleetScreen> createState() =>
      _DeliveryCompanyFleetScreenState();
}

class _DeliveryCompanyFleetScreenState
    extends State<DeliveryCompanyFleetScreen> {
  String? _activeCompanyId;
  int _tabIndex = 0;

  DeliveryCompanyProfile? get _activeCompany {
    final companies = widget.store.deliveryCompanies.companies;
    if (companies.isEmpty) return null;
    if (_activeCompanyId != null) {
      for (final c in companies) {
        if (c.companyId == _activeCompanyId) return c;
      }
    }
    return companies.first;
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError ? TmgColors.statusRed : TmgColors.primaryNavy,
        content: Text(msg),
      ),
    );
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
                  labelText: 'Commercial Reg / CR Number',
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
                  autoVerify: true,
                );
                if (res.error != null) {
                  _showSnack(res.error!, isError: true);
                  return;
                }
                setState(() => _activeCompanyId = res.company!.companyId);
                Navigator.pop(ctx);
                _showSnack('Registered ${res.company!.companyName}!');
              },
              child: const Text('Register Fleet'),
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
                  vehicleId: selectedVehicleId,
                );
                if (res.error != null) {
                  _showSnack(res.error!, isError: true);
                  return;
                }
                setState(() {});
                Navigator.pop(ctx);
                _showSnack('Onboarded driver ${res.driver!.fullName}');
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
                final err = widget.store.deliveryCompanies
                    .assignOrReassignDriver(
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

  @override
  Widget build(BuildContext context) {
    final company = _activeCompany;
    final openDeliveryJobs = widget.store.allPartnerJobs
        .where((j) => j.status == PartnerJobStatus.open)
        .toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text(
          '3PL Delivery Company Fleet Portal',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Register Delivery Company',
            onPressed: _openRegisterCompanyDialog,
            icon: const Icon(Icons.add_business_outlined),
          ),
        ],
      ),
      body: company == null
          ? Center(
              child: Padding(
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
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Register your delivery company, onboard vehicles & drivers, claim open orders, and automate driver/company commission splits.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                      ),
                      onPressed: _openRegisterCompanyDialog,
                      icon: const Icon(Icons.add_business),
                      label: const Text('Register 3PL Delivery Company'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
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
                              '${company.companyName} (${company.city})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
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
                      ? _buildDispatchTab(company, openDeliveryJobs)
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
    List<PartnerJob> openDeliveryJobs,
  ) {
    final companyJobs = widget.store.allPartnerJobs
        .where((j) => j.assignedPartnerId == company.companyId)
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
                'No active dispatches yet. Claim an open delivery job below to assign a driver.',
                style: TextStyle(fontSize: 12.5, color: Colors.black54),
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
                          : 'Status: Dispatched to Driver ${dispatch!.assignedDriverId}',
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
                          OutlinedButton.icon(
                            onPressed: () =>
                                _openAssignDriverDialog(company, job),
                            icon: const Icon(Icons.person_pin_circle, size: 16),
                            label: Text(
                              dispatch?.assignedDriverId == null
                                  ? 'Assign Driver'
                                  : 'Reassign Driver',
                            ),
                          ),
                          if (dispatch?.assignedDriverId != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: TmgColors.statusGreen,
                              ),
                              onPressed: () {
                                final err = widget.store.deliveryCompanies
                                    .completeDeliveryAndSettle(
                                      companyId: company.companyId,
                                      jobId: job.jobId,
                                      proofPhotoUrl:
                                          'pod_${job.jobId}_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                    );
                                if (err != null) {
                                  _showSnack(err, isError: true);
                                  return;
                                }
                                final jIdx = widget.store.allPartnerJobs
                                    .indexWhere((x) => x.jobId == job.jobId);
                                if (jIdx != -1) {
                                  widget.store.allPartnerJobs[jIdx] = widget
                                      .store
                                      .allPartnerJobs[jIdx]
                                      .copyWith(
                                        status: PartnerJobStatus.delivered,
                                        completedAt: DateTime.now(),
                                      );
                                }
                                setState(() {});
                                _showSnack(
                                  'Delivery completed & commission split settled!',
                                );
                              },
                              icon: const Icon(Icons.check_circle, size: 16),
                              label: const Text('Complete & Settle'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 14),
        const Text(
          'Open Marketplace & Branch Delivery Jobs',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 8),
        if (openDeliveryJobs.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'No open delivery jobs in queue right now.',
                style: TextStyle(fontSize: 12.5, color: Colors.black54),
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
                    final res = widget.store.deliveryCompanies
                        .acceptJobForCompany(
                          companyId: company.companyId,
                          job: job,
                        );
                    if (res.error != null) {
                      _showSnack(res.error!, isError: true);
                      return;
                    }
                    final jIdx = widget.store.allPartnerJobs.indexWhere(
                      (x) => x.jobId == job.jobId,
                    );
                    if (jIdx != -1) {
                      widget.store.allPartnerJobs[jIdx] = widget
                          .store
                          .allPartnerJobs[jIdx]
                          .copyWith(
                            status: PartnerJobStatus.assigned,
                            assignedPartnerId: company.companyId,
                          );
                    }
                    setState(() {});
                    _showSnack(
                      'Claimed ${job.title} for ${company.companyName}!',
                    );
                  },
                  child: const Text('Claim Job'),
                ),
              ),
            ),
          ),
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
                'License: ${d.licenseNumber} \u2022 Active Jobs: ${d.activeDispatches}',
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
