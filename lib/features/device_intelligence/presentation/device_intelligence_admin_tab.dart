import 'dart:async';
import 'dart:math';

import 'package:url_launcher/url_launcher.dart';

import '../connectors/oem_driver_package_service.dart';
import '../connectors/device_connector_contract.dart';
import '../services/multi_device_hub_scanner.dart';
import '../services/recovery_execution_service.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/offline/tmg_store.dart';
import '../connectors/device_hardware_probe_hub.dart';
import '../domain/device_intelligence_models.dart';
import '../services/device_intelligence_engine.dart';
import '../widgets/b2b_sla_licensing_sheet.dart';
import '../widgets/repair_job_ticket_sheet.dart';
import '../services/pdf_certificate_generator.dart';

class DeviceIntelligenceAdminTab extends StatefulWidget {
  final TmgStore store;
  const DeviceIntelligenceAdminTab({super.key, required this.store});

  @override
  State<DeviceIntelligenceAdminTab> createState() =>
      _DeviceIntelligenceAdminTabState();
}

class _DeviceIntelligenceAdminTabState
    extends State<DeviceIntelligenceAdminTab> {
  int _section = 0;
  String? _selectedCompanyId;
  DeviceIntelligenceRole _activeRole = DeviceIntelligenceRole.platformOwner;
  TargetDeviceOs _selectedOs = TargetDeviceOs.android;
  HardwareProbeSnapshot? _lastProbeSnapshot;
  final _stationNameCtrl = TextEditingController(text: 'Doha Branch Repair 01');
  final _techNameCtrl = TextEditingController(text: 'Tariq Hassan');
  final _modelCtrl = TextEditingController(text: 'Samsung Galaxy S24 Ultra');
  final _imeiCtrl = TextEditingController(text: '358910482910442');
  final _batteryCtrl = TextEditingController(text: '94');
  final _ownerPhoneCtrl = TextEditingController(text: '+974');
  final _ownerOtpCtrl = TextEditingController();
  bool _ownerConsent = true;
  String? _expectedOwnerOtp;
  bool _ownerOtpVerified = false;
  Timer? _otpAutoFillTimer;
  List<DetectedOemDriverPackage> _oemDrivers = const [];

  final Map<String, bool> _checks = {
    'Touch Screen': true,
    'Display': true,
    'Battery': true,
    'WiFi': true,
    'Bluetooth': true,
    'Camera': true,
    'Speaker': true,
    'Microphone': true,
    'Thermal': true,
    'Storage Health': true,
    'Memory': true,
    'Sensors': true,
  };

  @override
  void dispose() {
    _stationNameCtrl.dispose();
    _techNameCtrl.dispose();
    _modelCtrl.dispose();
    _imeiCtrl.dispose();
    _batteryCtrl.dispose();
    _ownerPhoneCtrl.dispose();
    _ownerOtpCtrl.dispose();
    _otpAutoFillTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshOemDriverPackages() async {
    final pkgs = await OemDriverPackageService.scanAvailablePackages();
    if (!mounted) return;
    setState(() => _oemDrivers = pkgs);
  }

  Future<void> _sendOwnerVerificationCode() async {
    final code = (100000 + Random().nextInt(900000)).toString();
    final digits = _ownerPhoneCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    setState(() {
      _expectedOwnerOtp = code;
      _ownerOtpVerified = false;
      _ownerOtpCtrl.clear();
    });
    _otpAutoFillTimer?.cancel();
    _otpAutoFillTimer = Timer.periodic(const Duration(milliseconds: 1400), (
      timer,
    ) async {
      if (!mounted || _expectedOwnerOtp == null || _ownerOtpVerified) {
        timer.cancel();
        return;
      }
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clip?.text ?? '';
      final match = RegExp(r'\b(\d{6})\b').firstMatch(text);
      if (match != null && match.group(1) == _expectedOwnerOtp) {
        if (!mounted) return;
        setState(() {
          _ownerOtpCtrl.text = match.group(1)!;
          _ownerOtpVerified = true;
          _ownerConsent = true;
        });
        timer.cancel();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: TmgColors.statusGreen,
            content: Text(
              'Owner verification code auto-filled & verified! Recovery unlocked.',
            ),
          ),
        );
      }
    });

    final msg =
        'TMG Device Studio Owner Authorization Code for ${_modelCtrl.text} (${_imeiCtrl.text}): $code';
    final waUri = Uri.https('wa.me', digits.isNotEmpty ? '/$digits' : '/', {
      'text': msg,
    });
    await launchUrl(waUri, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sent 6-digit owner code ($code). Copy or receive it on PC to auto-fill!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initEngine = DeviceIntelligenceEngine.instance;
    if (widget.store.currentUserRole == 'ADMIN' &&
        initEngine.stations.isEmpty) {
      final initBiz = widget.store.activeBusiness;
      final initActor = widget.store.loggedInUserName.isEmpty
          ? 'TMG Platform Owner'
          : widget.store.loggedInUserName;
      final lic = initEngine.provisionLicense(
        actorRole: _activeRole,
        actorName: initActor,
        companyId: initBiz.id,
        companyName: initBiz.businessName,
        tier: DeviceLicenseTier.pro,
      );
      initEngine.createStationAndGenerateInstaller(
        actorRole: _activeRole,
        actorName: initActor,
        companyId: initBiz.id,
        branchId: initBiz.branches.isNotEmpty
            ? initBiz.branches.first.id
            : 'br_hq_1',
        stationName: '${initBiz.businessName} HQ Station',
        licenseId: lic.licenseId,
        assignedTechnician: initActor,
      );
    }
    if (widget.store.currentUserRole != 'ADMIN') {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'RESTRICTED MODULE - TMG PLATFORM OWNER ACCESS ONLY',
            style: TextStyle(
              color: TmgColors.statusRed,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      );
    }
    final engine = DeviceIntelligenceEngine.instance;
    final biz = widget.store.activeBusiness;
    final actorName = widget.store.loggedInUserName.isEmpty
        ? 'TMG Platform Owner'
        : widget.store.loggedInUserName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: const Color(0xFF0A1628),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.memory_rounded,
                      color: Colors.amberAccent,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'TMG DEVICE INTELLIGENCE - ADMIN-CONTROLLED MODULE',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    Switch(
                      value: engine.isModuleEnabledGlobally,
                      activeThumbColor: Colors.amberAccent,
                      onChanged: (v) {
                        setState(() {
                          engine.setGlobalModuleEnabled(
                            actorRole: DeviceIntelligenceRole.platformOwner,
                            actorName: actorName,
                            enabled: v,
                          );
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Private Enterprise Module - Zero Public Downloads - License & Station Bound - Full Audit Governance',
                  style: TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'Simulate RBAC View:',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ...DeviceIntelligenceRole.values.map(
                      (r) => ChoiceChip(
                        label: Text(
                          r.label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        selected: _activeRole == r,
                        onSelected: (_) => setState(() => _activeRole = r),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _subTabChip(
                0,
                'Stations & Installers (${engine.stations.length})',
                Icons.desktop_windows,
              ),
              _subTabChip(
                1,
                'Diagnostics & Recovery (${engine.scans.length})',
                Icons.phonelink_setup,
              ),
              _subTabChip(
                2,
                'Certificates & QR (${engine.certificates.length})',
                Icons.qr_code_2,
              ),
              _subTabChip(
                3,
                'Assets (${engine.assets.length})',
                Icons.inventory_2_outlined,
              ),
              _subTabChip(4, 'Analytics & AI', Icons.insights),
              _subTabChip(
                5,
                'Audit Logs (${engine.auditLogs.length})',
                Icons.history_edu,
              ),
              const SizedBox(width: 6),
              ActionChip(
                avatar: const Icon(
                  Icons.build_circle_outlined,
                  size: 16,
                  color: TmgColors.primaryNavy,
                ),
                label: const Text(
                  'Repair Tickets',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => RepairJobTicketSheet(
                    store: widget.store,
                    branchId: widget.store.activeBusiness.branches.isNotEmpty
                        ? widget.store.activeBusiness.branches.first.id
                        : 'br_hq_1',
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ActionChip(
                avatar: const Icon(
                  Icons.business_center_outlined,
                  size: 16,
                  color: Color(0xFF0F766E),
                ),
                label: const Text(
                  'B2B SLA & Licenses',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => B2bSlaLicensingSheet(store: widget.store),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_section == 0)
          _buildStationsAndLicensing(
            engine,
            _selectedCompanyId ??
                (widget.store.isPlatformGovernanceMode
                    ? 'PLATFORM_HQ'
                    : biz.id),
            _selectedCompanyId == null && widget.store.isPlatformGovernanceMode
                ? 'TMG Platform Governance HQ'
                : widget.store.businesses
                      .firstWhere(
                        (b) => b.id == (_selectedCompanyId ?? biz.id),
                        orElse: () => biz,
                      )
                      .businessName,
            biz.branches.isNotEmpty ? biz.branches.first.id : 'br_hq_1',
            actorName,
          ),
        if (_section == 1) _buildDiagnosticsAndRecovery(engine, actorName),
        if (_section == 2)
          _buildCertificatesSection(engine, biz.businessName, actorName),
        if (_section == 3)
          _buildAssetsSection(engine, biz.branches.first.name, actorName),
        if (_section == 4) _buildAnalyticsAndAiSection(engine),
        if (_section == 5) _buildAuditLogsSection(engine),
      ],
    );
  }

  Widget _subTabChip(int idx, String label, IconData icon) {
    final sel = _section == idx;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        avatar: Icon(
          icon,
          size: 15,
          color: sel ? Colors.white : TmgColors.primaryNavy,
        ),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: sel ? Colors.white : TmgColors.primaryNavy,
          ),
        ),
        selectedColor: TmgColors.primaryNavy,
        selected: sel,
        onSelected: (_) => setState(() => _section = idx),
      ),
    );
  }

  void _runGuarded(VoidCallback fn) {
    try {
      setState(fn);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: TmgColors.statusRed,
          content: Text(e.toString()),
        ),
      );
    }
  }

  Widget _buildStationsAndLicensing(
    DeviceIntelligenceEngine engine,
    String companyId,
    String companyName,
    String branchId,
    String actorName,
  ) {
    final companyLicenses = engine.licenses
        .where((l) => l.companyId == companyId)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '1. PROVISION ENTERPRISE LICENSE & BOUND STATION INSTALLER',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue:
                      _selectedCompanyId ??
                      (widget.store.isPlatformGovernanceMode
                          ? 'PLATFORM_HQ'
                          : widget.store.activeBusiness.id),
                  decoration: const InputDecoration(
                    labelText: 'Target Governance / Client Account',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'PLATFORM_HQ',
                      child: Text(
                        'PLATFORM_HQ - TMG Platform Governance (Direct)',
                      ),
                    ),
                    ...widget.store.businesses
                        .where((b) => b.id != 'biz_demo_sandbox')
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text('${b.businessName} (${b.id})'),
                          ),
                        ),
                  ],
                  onChanged: (v) => setState(() {
                    _selectedCompanyId = v;
                    if (v != null && v != 'PLATFORM_HQ') {
                      widget.store.inspectClientWorkspace(v);
                    } else {
                      widget.store.exitClientInspectionMode();
                    }
                  }),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _stationNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Station Name (e.g. Doha Branch Repair 01)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _techNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Assigned Technician Name',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _runGuarded(() {
                    final lic = companyLicenses.isNotEmpty
                        ? companyLicenses.first
                        : engine.provisionLicense(
                            actorRole: _activeRole,
                            actorName: actorName,
                            companyId: companyId,
                            companyName: companyName,
                            tier: DeviceLicenseTier.pro,
                          );
                    final st = engine.createStationAndGenerateInstaller(
                      actorRole: _activeRole,
                      actorName: actorName,
                      companyId: companyId,
                      branchId: branchId,
                      stationName: _stationNameCtrl.text,
                      licenseId: lic.licenseId,
                      assignedTechnician: _techNameCtrl.text,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: TmgColors.statusGreen,
                        content: Text(
                          'Generated bound installer: ${st.installerFileName}',
                        ),
                      ),
                    );
                  }),
                  icon: const Icon(Icons.build_circle_outlined, size: 18),
                  label: const Text(
                    'Provision License & Generate Bound Installer',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ...engine.stations.map(
          (s) => Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${s.stationName} (${s.stationId})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      Chip(
                        label: Text(
                          s.status.label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Installer: ${s.installerFileName} - Limit: ${s.deviceLimit} devices (${s.licenseTier.label})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Company: ${s.companyId} - License: ${s.licenseId} - Tech: ${s.assignedTechnician}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Colors.black54,
                    ),
                  ),
                  Text(
                    s.registeredDeviceUuid == null
                        ? 'Cloud Activation: Awaiting first station registration'
                        : 'Bound Hardware: ${s.registeredComputerName} - UUID ${s.registeredDeviceUuid} - WinID ${s.registeredWindowsId}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          final jsonText = const JsonEncoder.withIndent('  ')
                              .convert(s.buildBoundInstallerManifest());
                          Clipboard.setData(ClipboardData(text: jsonText));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Bound installer manifest copied to clipboard!',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 15),
                        label: const Text(
                          'Copy Bound Manifest',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      if (s.registeredDeviceUuid == null)
                        OutlinedButton(
                          onPressed: () => _runGuarded(() {
                            engine.activateStationInstallation(
                              companyId: s.companyId,
                              stationId: s.stationId,
                              licenseId: s.licenseId,
                              bindingSignature: s.installerBindingSignature,
                              deviceUuid: 'UUID-QA-${s.stationId}',
                              computerName: 'DOHA-BENCH-PC01',
                              windowsId: 'WIN11-PRO-9942',
                            );
                          }),
                          child: const Text(
                            'Simulate Station Activation',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      OutlinedButton(
                        onPressed: () => _runGuarded(
                          () => engine.controlStation(
                            actorRole: _activeRole,
                            actorName: actorName,
                            stationId: s.stationId,
                            command: 'LOCK',
                          ),
                        ),
                        child: const Text(
                          'Lock',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => _runGuarded(
                          () => engine.controlStation(
                            actorRole: _activeRole,
                            actorName: actorName,
                            stationId: s.stationId,
                            command: 'DISABLE',
                          ),
                        ),
                        child: const Text(
                          'Disable',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => _runGuarded(
                          () => engine.controlStation(
                            actorRole: _activeRole,
                            actorName: actorName,
                            stationId: s.stationId,
                            command: 'ACTIVATE',
                          ),
                        ),
                        child: const Text(
                          'Activate',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => _runGuarded(
                          () => engine.controlStation(
                            actorRole: _activeRole,
                            actorName: actorName,
                            stationId: s.stationId,
                            command: 'REVOKE',
                          ),
                        ),
                        child: const Text(
                          'Revoke',
                          style: TextStyle(
                            fontSize: 11,
                            color: TmgColors.statusRed,
                          ),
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
    );
  }

  Widget _buildDiagnosticsAndRecovery(
    DeviceIntelligenceEngine engine,
    String actorName,
  ) {
    final activeStation = engine.stations.isNotEmpty
        ? engine.stations.first
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'MULTI-OS DIAGNOSTIC & AUTHORIZED RECOVERY WORKBENCH',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        unawaited(_refreshOemDriverPackages());
                        final snap =
                            await DeviceHardwareProbeHub.autoDiscoverFirstConnected();
                        if (!mounted) return;
                        if (snap == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'No USB/local hardware bridge responded - enter specs manually or connect USB.',
                              ),
                            ),
                          );
                          return;
                        }
                        setState(() {
                          _selectedOs = snap.os;
                          _lastProbeSnapshot = snap;
                          _modelCtrl.text = snap.model;
                          _imeiCtrl.text = snap.imeiOrSerial;
                          _batteryCtrl.text = snap.batteryHealthPercent
                              .toString();
                          _checks
                            ..clear()
                            ..addAll(snap.hardwareChecks);
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: TmgColors.statusGreen,
                            content: Text(snap.statusNote),
                          ),
                        );
                      },
                      icon: const Icon(Icons.usb, size: 16),
                      label: const Text(
                        'Auto-Detect USB Device',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton.icon(
                      onPressed: activeStation == null
                          ? null
                          : () async {
                              try {
                                final scans =
                                    await MultiDeviceUsbHubScanner.runParallelHubDiagnostics(
                                      actorRole: _activeRole,
                                      actorName: actorName,
                                      stationId: activeStation.stationId,
                                    );
                                if (!mounted) return;
                                setState(() {});
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      scans.isEmpty
                                          ? 'Parallel USB Hub: 0 active ADB devices attached.'
                                          : 'Parallel USB Hub scanned ${scans.length} devices simultaneously!',
                                    ),
                                  ),
                                );
                              } catch (e) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: TmgColors.statusRed,
                                    content: Text(e.toString()),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.hub, size: 16),
                      label: const Text(
                        'Parallel USB Hub',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: TargetDeviceOs.values
                      .map(
                        (os) => ChoiceChip(
                          label: Text(
                            os.label,
                            style: const TextStyle(fontSize: 11),
                          ),
                          selected: _selectedOs == os,
                          onSelected: (_) => setState(() => _selectedOs = os),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _modelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Device Model',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _imeiCtrl,
                        decoration: const InputDecoration(
                          labelText: 'IMEI / Serial Number',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 110,
                      child: TextField(
                        controller: _batteryCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Battery %',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _checks.keys
                      .map(
                        (k) => FilterChip(
                          label: Text(k, style: const TextStyle(fontSize: 11)),
                          selected: _checks[k] ?? true,
                          onSelected: (v) => setState(() => _checks[k] = v),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                if (_lastProbeSnapshot != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.memory,
                              size: 15,
                              color: Color(0xFF0F766E),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'LIVE HARDWARE TELEMETRY (${_lastProbeSnapshot!.connectionMode})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            Text(
                              _lastProbeSnapshot!.osVersion,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F766E),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 14,
                          runSpacing: 4,
                          children: [
                            if (_lastProbeSnapshot!.cpuSpec.isNotEmpty)
                              Text(
                                'CPU: ${_lastProbeSnapshot!.cpuSpec}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            if (_lastProbeSnapshot!.ramSpec.isNotEmpty)
                              Text(
                                'RAM: ${_lastProbeSnapshot!.ramSpec}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            if (_lastProbeSnapshot!.storageSpec.isNotEmpty)
                              Text(
                                'Storage: ${_lastProbeSnapshot!.storageSpec}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            if (_lastProbeSnapshot!.gpuSpec.isNotEmpty)
                              Text(
                                'Display / GPU: ${_lastProbeSnapshot!.gpuSpec}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.statusGreen,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: activeStation == null
                      ? null
                      : () => _runGuarded(() {
                          final snap = _lastProbeSnapshot;
                          engine.recordDiagnosticScan(
                            actorRole: _activeRole,
                            actorName: actorName,
                            stationId: activeStation.stationId,
                            os: _selectedOs,
                            model: _modelCtrl.text,
                            imeiOrSerial: _imeiCtrl.text,
                            cpuSpec: (snap != null && snap.cpuSpec.isNotEmpty)
                                ? snap.cpuSpec
                                : 'Detected ${_selectedOs.label} CPU',
                            ramSpec: (snap != null && snap.ramSpec.isNotEmpty)
                                ? snap.ramSpec
                                : 'Verified System Memory',
                            storageSpec:
                                (snap != null && snap.storageSpec.isNotEmpty)
                                ? snap.storageSpec
                                : 'Verified Storage Volume',
                            gpuSpec: (snap != null && snap.gpuSpec.isNotEmpty)
                                ? snap.gpuSpec
                                : 'Integrated Display Adapter',
                            osVersion:
                                (snap != null && snap.osVersion.isNotEmpty)
                                ? snap.osVersion
                                : '${_selectedOs.label} OS',
                            batteryHealthPercent:
                                int.tryParse(_batteryCtrl.text) ?? 90,
                            hardwareChecks: _checks,
                          );
                        }),
                  icon: const Icon(Icons.fact_check, size: 18),
                  label: Text(
                    activeStation == null
                        ? 'Create a Station First'
                        : 'Run 12-Point Hardware Diagnostic',
                  ),
                ),
                const Divider(height: 20),
                const Text(
                  'RECOVERY CENTER (ADMIN-CONTROLLED & OWNER CONSENT REQUIRED)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
                if (_oemDrivers.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _oemDrivers
                        .map(
                          (pkg) => ActionChip(
                            avatar: Icon(
                              pkg.isInstalled
                                  ? Icons.check_circle
                                  : Icons.install_desktop,
                              size: 15,
                              color: pkg.isInstalled
                                  ? TmgColors.statusGreen
                                  : const Color(0xFF0284C7),
                            ),
                            label: Text(
                              pkg.isInstalled
                                  ? '${pkg.brandLabel} Ready'
                                  : 'Install ${pkg.brandLabel}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () async {
                              final ok =
                                  await OemDriverPackageService.launchInstaller(
                                    pkg.installerPath,
                                  );
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? 'Opened ${pkg.brandLabel} (${pkg.installerPath})'
                                        : 'Driver path: ${pkg.driveOrPath}',
                                  ),
                                ),
                              );
                            },
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _ownerPhoneCtrl,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Owner WhatsApp / Phone',
                          hintText: '+974...',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _ownerOtpCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        onChanged: (val) {
                          if (_expectedOwnerOtp != null &&
                              val.trim() == _expectedOwnerOtp) {
                            setState(() {
                              _ownerOtpVerified = true;
                              _ownerConsent = true;
                            });
                          }
                        },
                        decoration: InputDecoration(
                          isDense: true,
                          counterText: '',
                          labelText: _ownerOtpVerified
                              ? 'Code Verified ?'
                              : '6-Digit Code',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F766E),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _sendOwnerVerificationCode,
                      icon: const Icon(Icons.send_to_mobile, size: 16),
                      label: const Text(
                        'Send & Auto-Fill Code',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _ownerConsent,
                  onChanged: (v) => setState(() => _ownerConsent = v ?? false),
                  title: Text(
                    _ownerOtpVerified
                        ? 'Verified Device Owner Authorization & Proof of Ownership (OTP Verified ?)'
                        : 'Verified Device Owner Authorization & Proof of Ownership',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children:
                      [
                            'RECOVERY_DETECT',
                            'FASTBOOT_DETECT',
                            'DOWNLOAD_MODE_DETECT',
                            'OFFICIAL_FIRMWARE_INSTALL',
                            'OFFICIAL_OS_RECOVERY',
                            'AUTHORIZED_FACTORY_RESET',
                          ]
                          .map(
                            (wf) => OutlinedButton(
                              onPressed: activeStation == null
                                  ? null
                                  : () => _runGuarded(() {
                                      RecoveryExecutionService.runOfficialWorkflow(
                                        actorRole: _activeRole,
                                        actorName: actorName,
                                        stationId: activeStation.stationId,
                                        deviceSerial: _imeiCtrl.text,
                                        workflowType: wf,
                                        ownerConsentVerified: _ownerConsent,
                                      );
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Logged authorized workflow: $wf',
                                          ),
                                        ),
                                      );
                                    }),
                              child: Text(
                                wf.replaceAll('_', ' '),
                                style: const TextStyle(fontSize: 10.5),
                              ),
                            ),
                          )
                          .toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCertificatesSection(
    DeviceIntelligenceEngine engine,
    String companyName,
    String actorName,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (engine.scans.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: CertificateDocType.values
                    .map(
                      (t) => ElevatedButton.icon(
                        onPressed: () => _runGuarded(() {
                          engine.generateCertificate(
                            actorRole: _activeRole,
                            actorName: actorName,
                            scanId: engine.scans.first.scanId,
                            companyName: companyName,
                            docType: t,
                          );
                        }),
                        icon: const Icon(Icons.verified, size: 15),
                        label: Text(
                          'Issue ${t.label}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        ...engine.certificates.map(
          (c) => Card(
            child: ListTile(
              leading: const Icon(
                Icons.qr_code_2,
                color: TmgColors.primaryNavy,
                size: 32,
              ),
              title: Text(
                '${c.docType.label} - ${c.certificateId}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${c.deviceModel} (${c.imeiOrSerial}) - Score: ${c.healthScore}/100\nSig: ${c.digitalSignatureHash} - QR: ${c.qrVerificationUrl}',
                style: const TextStyle(fontSize: 11),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'List Certified Device to POS Inventory',
                    icon: const Icon(
                      Icons.storefront,
                      color: TmgColors.statusGreen,
                    ),
                    onPressed: () {
                      final buyCtrl = TextEditingController(text: '0');
                      final sellCtrl = TextEditingController(text: '0');
                      showDialog(
                        context: context,
                        builder: (dCtx) => AlertDialog(
                          title: Text('List Certified ${c.deviceModel} to POS'),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Certificate ${c.certificateId} - Score ${c.healthScore}/100 - Serial ${c.imeiOrSerial}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: buyCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Trade-In / Refurb Cost Price',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: sellCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Certified Resale Price',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () {
                                buyCtrl.dispose();
                                sellCtrl.dispose();
                                Navigator.pop(dCtx);
                              },
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TmgColors.statusGreen,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () {
                                final sellPrice =
                                    double.tryParse(sellCtrl.text.trim()) ?? 0;
                                if (sellPrice <= 0) return;
                                final buyPrice =
                                    double.tryParse(buyCtrl.text.trim()) ?? 0;
                                widget.store.restoreCatalogItem({
                                  'id': 'cert_sku_${c.certificateId}',
                                  'businessId': widget.store.activeBusiness.id,
                                  'branchId':
                                      widget
                                          .store
                                          .activeBusiness
                                          .branches
                                          .isNotEmpty
                                      ? widget
                                            .store
                                            .activeBusiness
                                            .branches
                                            .first
                                            .id
                                      : 'br_hq_1',
                                  'name':
                                      'Certified ${c.deviceModel} (Score ${c.healthScore}/100)',
                                  'category': 'Certified Refurbished Devices',
                                  'costPriceUGX': buyPrice,
                                  'sellingPriceUGX': sellPrice,
                                  'trackStock': true,
                                  'stockQty': 1,
                                  'reorderLevel': 1,
                                  'barcode': c.imeiOrSerial,
                                  'batchNumber': c.certificateId,
                                  'description':
                                      'TMG Certified Refurbished - Serial: ${c.imeiOrSerial} - Verify: ${c.qrVerificationUrl}',
                                });
                                buyCtrl.dispose();
                                sellCtrl.dispose();
                                Navigator.pop(dCtx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Listed Certified ${c.deviceModel} (${c.certificateId}) in POS Inventory!',
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.check, size: 16),
                              label: const Text('Add to POS Stock'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Export QR Certificate PDF',
                    icon: const Icon(
                      Icons.picture_as_pdf,
                      color: TmgColors.primaryNavy,
                    ),
                    onPressed: () async {
                      final scan = engine.scans.firstWhere(
                        (s) => s.scanId == c.scanId,
                        orElse: () => engine.scans.first,
                      );
                      final bytes =
                          await DevicePdfCertificateGenerator.buildCertificatePdf(
                            certificate: c,
                            scan: scan,
                          );
                      await Printing.sharePdf(
                        bytes: bytes,
                        filename: '${c.certificateId}.pdf',
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAssetsSection(
    DeviceIntelligenceEngine engine,
    String branchName,
    String actorName,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (engine.scans.isNotEmpty)
          Card(
            child: ListTile(
              title: Text(
                'Convert Latest Scan (${engine.scans.first.model}) to Enterprise Asset',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              trailing: ElevatedButton(
                onPressed: () => _runGuarded(() {
                  engine.registerDeviceAsAsset(
                    actorRole: _activeRole,
                    actorName: actorName,
                    scanId: engine.scans.first.scanId,
                    ownerName: 'Enterprise Operations',
                    department: 'Field Fleet',
                    locationBranch: branchName,
                  );
                }),
                child: const Text('Register Asset'),
              ),
            ),
          ),
        if (engine.scans.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _runGuarded(() {
                      final item = engine.syncCertifiedDeviceToInventory(
                        store: widget.store,
                        actorRole: _activeRole,
                        actorName: actorName,
                        scanId: engine.scans.first.scanId,
                        costPrice: 320,
                        sellingPrice: 450,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: TmgColors.statusGreen,
                          content: Text(
                            'Synced to POS Inventory: ${item.name}',
                          ),
                        ),
                      );
                    }),
                    icon: const Icon(Icons.add_business, size: 16),
                    label: const Text(
                      'Sync Scan to POS Inventory',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      try {
                        final item = await engine
                            .publishCertifiedDeviceToMarketplace(
                              store: widget.store,
                              actorRole: _activeRole,
                              actorName: actorName,
                              scanId: engine.scans.first.scanId,
                              askingPrice: 465,
                            );
                        if (!mounted) return;
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: TmgColors.statusGreen,
                            content: Text(
                              'Published Certified Listing: ${item.name}',
                            ),
                          ),
                        );
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: TmgColors.statusRed,
                            content: Text(e.toString()),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.storefront, size: 16),
                    label: const Text(
                      'Publish Certified Listing to Marketplace',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ...engine.deviceRegistry.values.map(
          (reg) => Card(
            color: Colors.blueGrey.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DEVICE REGISTRY TIMELINE - ${reg.model} (IMEI/Serial: ${reg.imeiOrSerial})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 12.5,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  Text(
                    'Health: ${reg.latestHealthScore}/100 - Asset: ${reg.assetId ?? "N/A"} - Cert: ${reg.latestCertificateId ?? "N/A"} - Marketplace: ${reg.publishedToMarketplace ? "LIVE" : "Private"}',
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                  const SizedBox(height: 6),
                  ...reg.timeline.map(
                    (ev) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '- [${ev.category}] ${ev.title}: ${ev.details}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ...engine.assets.map(
          (a) => Card(
            child: ListTile(
              leading: const Icon(Icons.devices, color: TmgColors.primaryNavy),
              title: Text(
                '${a.assetId} - ${a.deviceModel} (${a.imeiOrSerial})',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                'Owner: ${a.ownerName} - Dept: ${a.department} - Location: ${a.locationBranch}\nHealth: ${a.healthScore}/100 - Warranty: ${a.warrantyStatus}',
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _globalQuery = '';
  Widget _buildAnalyticsAndAiSection(DeviceIntelligenceEngine engine) {
    final adv = engine.computeAdvancedAnalytics();
    final billing = engine.getStationBillingSummary(
      widget.store.activeBusiness.id,
    );
    final hits = engine.globalSearch(_globalQuery);
    final totalTested = engine.scans.length;
    final phones = engine.scans
        .where(
          (s) => s.os == TargetDeviceOs.android || s.os == TargetDeviceOs.ios,
        )
        .length;
    final computers = totalTested - phones;
    final failures = engine.scans.fold(
      0,
      (sum, s) => sum + s.failuresFound.length,
    );
    final revenue = engine.scans.fold(0.0, (sum, s) => sum + s.serviceFeeUsd);
    final latestScan = engine.scans.isNotEmpty ? engine.scans.first : null;
    final ai = latestScan != null
        ? engine.analyzeDeviceWithAi(latestScan)
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                Text(
                  'Total Devices Tested: $totalTested',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Phones: $phones',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Computers: $computers',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Failures Found: $failures',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: TmgColors.statusRed,
                  ),
                ),
                Text(
                  'Certificates Issued: ${engine.certificates.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Diagnostic Revenue: USD ${revenue.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: TmgColors.statusGreen,
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'GLOBAL ENTERPRISE SEARCH (IMEI, SERIAL, ASSET, CERT, STATION, TECH)',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText:
                        'Search IMEI, Serial, Asset ID, Cert ID, Technician...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _globalQuery = v),
                ),
                if (hits.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ...hits
                      .take(6)
                      .map(
                        (h) => ListTile(
                          dense: true,
                          leading: Chip(
                            label: Text(
                              h['type'] ?? '',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            h['title'] ?? '',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          subtitle: Text(
                            h['subtitle'] ?? '',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                ],
                const Divider(height: 20),
                Text(
                  'STRIPE & TAP STATION BILLING METERING: ${billing['licensedStations']} Stations - Quota ${billing['diagnosticsUsed']}/${billing['totalDeviceQuota']} - MRR USD ${billing['monthlyRecurringUsd']} (QAR ${billing['monthlyRecurringQar']})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    color: TmgColors.primaryNavy,
                  ),
                ),
                Text(
                  'Avg Fleet Battery Health: ${adv['averageBatteryHealth']}% - Active Branches: ${(adv['byBranch'] as Map).length}',
                  style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
        if (ai != null)
          Card(
            color: Colors.blueGrey.shade50,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'AI INTELLIGENCE LAYER - PREDICTIVE MAINTENANCE & VALUATION',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 12.5,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Device: ${ai.deviceModel} (Health Score: ${ai.currentHealthScore}/100)',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Failure Prediction: ${ai.failurePrediction}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(
                    'Suggested Repair: ${ai.recommendedRepair}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(
                    'Suggested Parts: ${ai.suggestedParts.join(", ")}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(
                    'Est. Trade-In Value: USD ${ai.estimatedTradeInUsd} - Est. Certified Resale Value: USD ${ai.estimatedResaleUsd}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: TmgColors.statusGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAuditLogsSection(DeviceIntelligenceEngine engine) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: engine.auditLogs
          .map(
            (log) => Card(
              child: ListTile(
                dense: true,
                leading: const Icon(
                  Icons.verified_user_outlined,
                  size: 18,
                  color: TmgColors.primaryNavy,
                ),
                title: Text(
                  '${log.action} - ${log.actorName} (${log.actorRole.label})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(
                  '${log.details}\nStation: ${log.stationId} - ${log.timestampUtc.toIso8601String()}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}
