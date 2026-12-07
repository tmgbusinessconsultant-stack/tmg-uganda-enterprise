import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'services/device_studio_agent_service.dart';

void main() {
  runApp(const TmgDeviceStudioApp());
}

class TmgDeviceStudioApp extends StatelessWidget {
  const TmgDeviceStudioApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TMG Device Studio Enterprise',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0A1628),
        useMaterial3: true,
      ),
      home: const DeviceStudioWorkstationScreen(),
    );
  }
}

class DeviceStudioWorkstationScreen extends StatefulWidget {
  const DeviceStudioWorkstationScreen({super.key});
  @override
  State<DeviceStudioWorkstationScreen> createState() =>
      _DeviceStudioWorkstationScreenState();
}

class _DeviceStudioWorkstationScreenState
    extends State<DeviceStudioWorkstationScreen> {
  final _agent = DeviceStudioAgentService();
  int _tab = 0;
  Map<String, String>? _lastScan;
  String? _error;
  String? _infoBanner;
  bool _busy = false;
  final _techCtrl = TextEditingController(text: 'Tariq Hassan');
  final _locCtrl = TextEditingController(text: 'Doha Branch Repair 01');
  final _ownerNameCtrl = TextEditingController();
  final _ownerContactCtrl = TextEditingController();
  final _serialCtrl = TextEditingController();
  final _imeiCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _ownerSignCtrl = TextEditingController();
  final _firmwareShaCtrl = TextEditingController();
  String _requestedOp = 'official_firmware_restore';
  String? _consentId;
  String? _verificationUrl;
  String? _issuedOtpPreview;
  String _consentStatus = 'NOT_REQUESTED';
  String? _consentSignature;
  String? _custodyHash;
  static const Map<String, List<String>> _oemTemplates = {
    'Samsung Galaxy': [
      'Dynamic AMOLED Display & Touch Digitizer (Zero Burn-In)',
      'Samsung Knox Warranty Bit Intact (0x0 Official Status)',
      'Battery Health, Cycle Count & Super Fast Charging',
      'Ultrasonic Fingerprint, Face Recognition & Proximity Sensor',
      'Rear OIS Multi-Lens Cameras, Front Selfie & 5G/Wi-Fi Modem',
    ],
    'Apple iPhone / iPad': [
      'Super Retina Display, True Tone & Multi-Touch Digitizer',
      'Face ID / Touch ID Biometric Module & Genuine Parts Check',
      'Battery Maximum Capacity (>= 85%) & MagSafe / USB-C Charge',
      'Main/Ultra-Wide Cameras, LiDAR & Optical Image Stabilization',
      'Taptic Engine, Dual Speakers, Microphones & Cellular/Wi-Fi',
    ],
    'Xiaomi / Redmi / POCO': [
      'Official Bootloader Lock Status & HyperOS/MIUI Integrity',
      'Battery Health & 67W/120W HyperCharge Thermal Stability',
      'AMOLED/LCD Panel, 120Hz Refresh & Touch Sampling',
      'IR Blaster, Ultrasonic Proximity, Gyroscope & Fingerprint',
      'Main/Macro Cameras, Dual Stereo Speakers & Dual-SIM 5G',
    ],
    'Windows / macOS Laptop': [
      'NVMe SSD SMART Health (>= 90%) & RAM Memory Integrity',
      'Battery Full-Charge vs Design Capacity & USB-C PD Charging',
      'IPS/OLED Display Panel, Backlight Uniformity & Hinge Torque',
      'Full Keyboard Key-Travel, Multi-Touch Trackpad & Webcam/Mic',
      'Cooling Fans, Thermal Paste Load & Wi-Fi/Bluetooth/Thunderbolt',
    ],
  };

  String _selectedOemProfile = 'Samsung Galaxy';
  late Map<String, bool> _refurbChecks = {
    for (final item in _oemTemplates['Samsung Galaxy']!) item: true,
  };

  void _applyOemProfile(String profile, {bool autoDetected = false}) {
    final items = _oemTemplates[profile] ?? _oemTemplates['Samsung Galaxy']!;
    _selectedOemProfile = profile;
    _refurbChecks = {for (final item in items) item: true};
    if (autoDetected) {
      _infoBanner = 'Auto-selected OEM Service Checklist: $profile';
    }
  }

  String get _computedRefurbGrade {
    if (_refurbChecks.isEmpty) return 'PENDING';
    final passed = _refurbChecks.values.where((v) => v).length;
    final ratio = passed / _refurbChecks.length;
    if (ratio == 1.0) return 'GRADE A+ (CERTIFIED)';
    if (ratio >= 0.8) return 'GRADE A (VERIFIED)';
    if (ratio >= 0.6) return 'GRADE B (FUNCTIONAL)';
    return 'NEEDS REPAIR';
  }

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await _agent.initialize();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _agent.dispose();
    _techCtrl.dispose();
    _locCtrl.dispose();
    _ownerNameCtrl.dispose();
    _ownerContactCtrl.dispose();
    _serialCtrl.dispose();
    _imeiCtrl.dispose();
    _otpCtrl.dispose();
    _ownerSignCtrl.dispose();
    _firmwareShaCtrl.dispose();
    super.dispose();
  }

  bool get _isOwnerApproved => _consentStatus == 'approved';
  Future<void> _openBindManifestDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Load Station Manifest (station.json)'),
            content: SizedBox(
              width: 480,
              child: TextField(
                controller: ctrl,
                maxLines: 10,
                decoration: const InputDecoration(
                  hintText:
                      'Paste station.json exported from TMG Admin Portal...',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Activate Station'),
              ),
            ],
          ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      try {
        await _agent.saveBoundManifestToDisk(ctrl.text);
        await _agent.registerAndActivateWithCloud();
        if (mounted) setState(() => _error = null);
      } catch (e) {
        if (mounted) setState(() => _error = 'Invalid station.json: $e');
      }
    }
  }

  Future<void> exportCompliancePdf() async {
    final scan = _lastScan ?? {};
    final serial =
        _serialCtrl.text.trim().isNotEmpty
            ? _serialCtrl.text.trim()
            : (scan['serial'] ?? 'UNSPECIFIED');
    final imei =
        _imeiCtrl.text.trim().isNotEmpty ? _imeiCtrl.text.trim() : 'N/A';
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build:
            (ctx) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'TMG DEVICE STUDIO - CERTIFIED COMPLIANCE, RECOVERY & REFURBISHMENT REPORT',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Principle: Verified Owner Authorization + Official Recovery Methods + Complete Audit Trail',
                  style: const pw.TextStyle(fontSize: 9.5),
                ),
                pw.Divider(),
                pw.Text(
                  'STATION & CHAIN OF CUSTODY',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Station: ${_agent.config?.stationName ?? "Local"} (${_agent.config?.stationId ?? "LOCAL"})',
                ),
                pw.Text(
                  'Host UUID: ${_agent.deviceUuid} | Computer: ${_agent.computerName}',
                ),
                pw.Text(
                  'Technician: ${_techCtrl.text.trim()} | Location: ${_locCtrl.text.trim()}',
                ),
                pw.Text('Device Serial: $serial | IMEI: $imei'),
                pw.Text(
                  'Custody Hash: ${_custodyHash ?? _agent.lastAuditHash}',
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'OWNER AUTHORIZATION & CONSENT',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Owner: ${_ownerNameCtrl.text.trim().isEmpty ? "Not Recorded" : _ownerNameCtrl.text.trim()} (${_ownerContactCtrl.text.trim()})',
                ),
                pw.Text(
                  'Consent ID: ${_consentId ?? "N/A"} | Status: ${_consentStatus.toUpperCase()}',
                ),
                pw.Text(
                  'Digital Consent Signature: ${_consentSignature ?? "Pending Owner Verification"}',
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'HARDWARE & REFURBISHMENT VERIFICATION ($_selectedOemProfile - $_computedRefurbGrade)',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                ...scan.entries.map(
                  (e) => pw.Text('${e.key.toUpperCase()}: ${e.value}'),
                ),
                ..._refurbChecks.entries.map(
                  (e) => pw.Text('[${e.value ? "PASS" : "FAIL"}] ${e.key}'),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'DATA PROTECTION & REGULATORY COMPLIANCE',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text('- Zero reading or extraction of personal files.'),
                pw.Text(
                  '- Zero screen-lock, FRP, or iCloud activation lock bypass.',
                ),
                pw.Text(
                  '- Official manufacturer Recovery / Fastboot / DFU methods only.',
                ),
              ],
            ),
      ),
    );
    await _agent.appendAuditRecord(
      technician: _techCtrl.text.trim(),
      action: 'COMPLIANCE_PDF_EXPORTED',
      detail:
          'Exported certified recovery/refurbishment PDF for $serial (Consent: ${_consentId ?? "NONE"})',
    );
    final bytes = await doc.save();
    final userProfile =
        Platform.environment['USERPROFILE'] ?? Directory.systemTemp.path;
    final reportsDir = Directory('$userProfile\\Documents\\TMG_Reports');
    if (!reportsDir.existsSync()) {
      reportsDir.createSync(recursive: true);
    }
    final safeSerial = serial.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final outFile = File(
      '${reportsDir.path}\\TMG_Compliance_Certificate_$safeSerial.pdf',
    );
    await outFile.writeAsBytes(bytes, flush: true);

    if (Platform.isWindows) {
      final shellRes = await Process.run('cmd', [
        '/c',
        'start',
        '',
        outFile.path,
      ]);
      if (shellRes.exitCode != 0) {
        await Process.run('cmd', ['/c', 'start', 'msedge', outFile.path]);
      }
    } else {
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'TMG_Compliance_Certificate_$safeSerial.pdf',
      );
    }
    if (mounted) {
      setState(() {
        _infoBanner = 'Saved & opened PDF Certificate: ${outFile.path}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _agent.config;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A1628),
        foregroundColor: Colors.white,
        title: Text(
          cfg == null
              ? 'TMG Device Studio (Unbound)'
              : 'TMG Device Studio - ${cfg.stationName}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              label: Text(
                _agent.stationStatus,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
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
                    children: [
                      const Icon(Icons.verified_user, color: Color(0xFF0F766E)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _agent.statusDetail,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _openBindManifestDialog,
                        icon: const Icon(Icons.vpn_key, size: 16),
                        label: const Text('Bind station.json'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Host: ${_agent.computerName} ? UUID: ${_agent.deviceUuid} ? Audit Chain: ${_agent.auditChain.length} records',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: const Text(
                      'COMPLIANCE POLICY: Verified Owner Authorization + Official Recovery Methods + Complete Audit Trail (Zero lock bypass ? Zero personal file access)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF065F46),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('1. USB Diagnostics & Refurbishment'),
                selected: _tab == 0,
                onSelected: (_) => setState(() => _tab = 0),
              ),
              ChoiceChip(
                label: Text(
                  '2. Owner Consent & Chain of Custody (${_isOwnerApproved ? "APPROVED" : "REQUIRED"})',
                ),
                selected: _tab == 1,
                onSelected: (_) => setState(() => _tab = 1),
              ),
              ChoiceChip(
                label: const Text('3. Official Recovery (Fastboot / DFU)'),
                selected: _tab == 2,
                onSelected: (_) => setState(() => _tab = 2),
              ),
              ChoiceChip(
                label: Text(
                  '4. Audit Trail & Certificates (${_agent.auditChain.length})',
                ),
                selected: _tab == 3,
                onSelected: (_) => setState(() => _tab = 3),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Card(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: Colors.red.shade900,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          if (_infoBanner != null)
            Card(
              color: Colors.green.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _infoBanner!,
                  style: TextStyle(
                    color: Colors.green.shade900,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          if (_tab == 0) _buildDiagnosticsAndRefurbTab(),
          if (_tab == 1) _buildOwnerConsentTab(),
          if (_tab == 2) _buildOfficialRecoveryTab(),
          if (_tab == 3) _buildAuditAndCertTab(),
        ],
      ),
    );
  }

  Widget _buildDiagnosticsAndRefurbTab() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'HARDWARE DIAGNOSTICS & REFURBISHMENT VERIFICATION',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
            ),
            const SizedBox(height: 6),
            const Text(
              'Reads authorized hardware telemetry only. Personal user files, photos, messages, and locked partitions are strictly untouched.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                foregroundColor: Colors.white,
              ),
              onPressed:
                  _busy
                      ? null
                      : () async {
                        setState(() {
                          _busy = true;
                          _error = null;
                        });
                        try {
                          final r = await _agent.scanConnectedUsbDevice();
                          if (_serialCtrl.text.trim().isEmpty &&
                              (r['serial'] ?? '').isNotEmpty) {
                            _serialCtrl.text = r['serial']!;
                          }
                          await _agent.appendAuditRecord(
                            technician: _techCtrl.text.trim(),
                            action: 'USB_HARDWARE_SCAN',
                            detail:
                                'Scanned ${r['model']} (${r['serial']}) - Battery ${r['battery']}, Health ${r['healthScore']}/100',
                          );
                          setState(() {
                            _lastScan = r;
                            final combined =
                                '${r['model'] ?? ''} ${r['os'] ?? ''}'
                                    .toLowerCase();
                            if (combined.contains('samsung') ||
                                combined.contains('sm-')) {
                              _applyOemProfile(
                                'Samsung Galaxy',
                                autoDetected: true,
                              );
                            } else if (combined.contains('apple') ||
                                combined.contains('iphone') ||
                                combined.contains('ipad') ||
                                combined.contains('ios')) {
                              _applyOemProfile(
                                'Apple iPhone / iPad',
                                autoDetected: true,
                              );
                            } else if (combined.contains('xiaomi') ||
                                combined.contains('redmi') ||
                                combined.contains('poco')) {
                              _applyOemProfile(
                                'Xiaomi / Redmi / POCO',
                                autoDetected: true,
                              );
                            }
                          });
                        } catch (e) {
                          setState(() => _error = e.toString());
                        } finally {
                          setState(() => _busy = false);
                        }
                      },
              icon: const Icon(Icons.usb),
              label: Text(
                _busy ? 'Scanning USB...' : 'Scan Connected USB Device',
              ),
            ),
            if (_lastScan != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children:
                      _lastScan!.entries
                          .map(
                            (e) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                '${e.key.toUpperCase()}: ${e.value}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                ),
              ),
            ],
            const Divider(height: 24),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'OEM Service Inspection Checklist',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
                Chip(
                  label: Text(
                    _computedRefurbGrade,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedOemProfile,
              decoration: const InputDecoration(
                labelText:
                    'Device OEM Service Profile (Auto-Detected or Manual)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items:
                  _oemTemplates.keys
                      .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                      .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() => _applyOemProfile(v));
                }
              },
            ),
            const SizedBox(height: 6),
            ..._refurbChecks.keys.map(
              (k) => CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(k, style: const TextStyle(fontSize: 12.5)),
                value: _refurbChecks[k],
                onChanged: (v) => setState(() => _refurbChecks[k] = v ?? true),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: exportCompliancePdf,
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text(
                'Generate Refurbishment & Compliance Certificate (PDF)',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOwnerConsentTab() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'REMOTE OWNER AUTHORIZATION & SECURE CHAIN OF CUSTODY',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
            ),
            const SizedBox(height: 6),
            const Text(
              'Digital owner verification via OTP is mandatory before any firmware recovery or factory reset can execute.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _techCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Technician Name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _locCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Service Location / Branch',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ownerNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Device Owner Full Name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _ownerContactCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Owner Email or Mobile',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _serialCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Device Serial Number',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _imeiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'IMEI / MEID',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _requestedOp,
              decoration: const InputDecoration(
                labelText: 'Requested Authorized Service Operation',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(
                  value: 'official_firmware_restore',
                  child: Text('Official Manufacturer Firmware Restore'),
                ),
                DropdownMenuItem(
                  value: 'authorized_factory_reset',
                  child: Text('Owner-Approved Factory Reset'),
                ),
                DropdownMenuItem(
                  value: 'refurbishment_certification',
                  child: Text(
                    'Hardware Diagnostics & Refurbishment Certification',
                  ),
                ),
              ],
              onChanged:
                  (v) => setState(
                    () => _requestedOp = v ?? 'official_firmware_restore',
                  ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A1628),
                foregroundColor: Colors.white,
              ),
              onPressed:
                  _busy
                      ? null
                      : () async {
                        setState(() {
                          _busy = true;
                          _error = null;
                        });
                        try {
                          final res = await _agent.requestOwnerAuthorization(
                            deviceSerial: _serialCtrl.text.trim(),
                            imei: _imeiCtrl.text.trim(),
                            ownerName: _ownerNameCtrl.text.trim(),
                            ownerContact: _ownerContactCtrl.text.trim(),
                            technicianName: _techCtrl.text.trim(),
                            serviceLocation: _locCtrl.text.trim(),
                            requestedOperation: _requestedOp,
                          );
                          setState(() {
                            _consentId = res['consentId']?.toString();
                            _verificationUrl =
                                res['verificationUrl']?.toString();
                            _issuedOtpPreview = res['otpCode']?.toString();
                            _custodyHash = res['custodyHash']?.toString();
                            _consentStatus = 'pending_owner_verification';
                            _infoBanner =
                                'Owner Consent Request $_consentId created! Share link $_verificationUrl or verify OTP below.';
                          });
                        } catch (e) {
                          setState(() => _error = e.toString());
                        } finally {
                          setState(() => _busy = false);
                        }
                      },
              icon: const Icon(Icons.send_to_mobile),
              label: const Text(
                'Send Owner Verification Request & Generate OTP',
              ),
            ),
            if (_consentId != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      _isOwnerApproved
                          ? Colors.green.shade50
                          : Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _isOwnerApproved ? Colors.green : Colors.amber,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Consent ID: $_consentId ? Status: ${_consentStatus.toUpperCase()}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (_verificationUrl != null)
                      Text(
                        'Remote Owner Portal Link: $_verificationUrl',
                        style: const TextStyle(fontSize: 12),
                      ),
                    if (_issuedOtpPreview != null)
                      Text(
                        'Issued Owner OTP (SMS/Email Dispatch): $_issuedOtpPreview',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    if (_consentSignature != null)
                      Text(
                        'Verified Digital Signature: $_consentSignature',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                        ),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _otpCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Owner 6-Digit OTP',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _ownerSignCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Owner Full Name Signature',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () async {
                            try {
                              final v = await _agent.verifyOwnerConsentOtp(
                                consentId: _consentId!,
                                otpCode: _otpCtrl.text.trim(),
                                ownerTypedName: _ownerSignCtrl.text.trim(),
                              );
                              setState(() {
                                _consentStatus = 'approved';
                                _consentSignature =
                                    v['consentSignature']?.toString();
                                _infoBanner =
                                    'Owner Digital Consent APPROVED ($_consentSignature). Official Recovery unlocked!';
                              });
                            } catch (e) {
                              setState(() => _error = e.toString());
                            }
                          },
                          child: const Text('Verify OTP'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () async {
                            try {
                              final st = await _agent.checkOwnerConsentStatus(
                                _consentId!,
                              );
                              setState(() {
                                _consentStatus =
                                    (st['status'] ?? _consentStatus).toString();
                                _consentSignature =
                                    st['consentSignature']?.toString();
                              });
                            } catch (e) {
                              setState(() => _error = e.toString());
                            }
                          },
                          child: const Text('Refresh Status'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOfficialRecoveryTab() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'EMERGENCY OFFICIAL RECOVERY & FASTBOOT / DFU WORKFLOW',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
            ),
            const SizedBox(height: 6),
            Text(
              _isOwnerApproved
                  ? 'Owner Consent Verified ($_consentId). Official OEM recovery tools unlocked.'
                  : 'LOCKED: Complete Step 2 (Owner Consent & OTP Verification) before running recovery or factory reset.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color:
                    _isOwnerApproved
                        ? Colors.green.shade800
                        : Colors.red.shade800,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _firmwareShaCtrl,
              decoration: const InputDecoration(
                labelText:
                    'Official Manufacturer Firmware Package SHA-256 Checksum (Optional Verification)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed:
                      _isOwnerApproved
                          ? () async {
                            try {
                              final msg = await _agent
                                  .executeOfficialRecoveryAction(
                                    mode: 'android_recovery',
                                    technicianName: _techCtrl.text.trim(),
                                    ownerAuthorized: _isOwnerApproved,
                                  );
                              setState(() => _infoBanner = msg);
                            } catch (e) {
                              setState(() => _error = e.toString());
                            }
                          }
                          : null,
                  icon: const Icon(Icons.android),
                  label: const Text('Enter Official Android Recovery'),
                ),
                ElevatedButton.icon(
                  onPressed:
                      _isOwnerApproved
                          ? () async {
                            try {
                              final msg = await _agent
                                  .executeOfficialRecoveryAction(
                                    mode: 'android_fastboot',
                                    technicianName: _techCtrl.text.trim(),
                                    ownerAuthorized: _isOwnerApproved,
                                  );
                              setState(() => _infoBanner = msg);
                            } catch (e) {
                              setState(() => _error = e.toString());
                            }
                          }
                          : null,
                  icon: const Icon(Icons.system_update),
                  label: const Text('Enter Official Fastboot / Bootloader'),
                ),
                ElevatedButton.icon(
                  onPressed:
                      _isOwnerApproved
                          ? () async {
                            try {
                              final msg = await _agent
                                  .executeOfficialRecoveryAction(
                                    mode: 'apple_dfu_recovery',
                                    technicianName: _techCtrl.text.trim(),
                                    ownerAuthorized: _isOwnerApproved,
                                  );
                              setState(() => _infoBanner = msg);
                            } catch (e) {
                              setState(() => _error = e.toString());
                            }
                          }
                          : null,
                  icon: const Icon(Icons.phone_iphone),
                  label: const Text('Guide Apple Recovery / DFU Restore'),
                ),
                OutlinedButton.icon(
                  onPressed:
                      _isOwnerApproved
                          ? () async {
                            try {
                              final msg = await _agent
                                  .executeOfficialRecoveryAction(
                                    mode: 'authorized_factory_reset',
                                    technicianName: _techCtrl.text.trim(),
                                    ownerAuthorized: _isOwnerApproved,
                                  );
                              setState(() => _infoBanner = msg);
                            } catch (e) {
                              setState(() => _error = e.toString());
                            }
                          }
                          : null,
                  icon: const Icon(Icons.restore),
                  label: const Text('Log Owner-Approved Factory Reset'),
                ),
              ],
            ),
            const Divider(height: 24),
            const Text(
              'Hardware Key Reference:\n? Android Recovery / Fastboot: Power + Volume Up (or Volume Down) after USB power-off; flash signed OEM images only.\n? iPhone / iPad Recovery & DFU: Quick-press Volume Up, quick-press Volume Down, hold Side button until Apple Configurator / Finder Recovery screen appears.',
              style: TextStyle(fontSize: 12, color: Colors.black87),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuditAndCertTab() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'TAMPER-EVIDENT CHAIN-OF-CUSTODY & AUDIT LEDGER',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: exportCompliancePdf,
                  icon: const Icon(Icons.picture_as_pdf, size: 16),
                  label: const Text('Export Certificate PDF'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_agent.auditChain.isEmpty)
              const Text(
                'No audit events recorded yet in this session.',
                style: TextStyle(color: Colors.black54),
              )
            else
              ..._agent.auditChain.map(
                (e) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.lock_clock,
                    size: 18,
                    color: Color(0xFF0A1628),
                  ),
                  title: Text(
                    '${e['action']} ? ${e['technician']}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                  subtitle: Text(
                    '${e['detail']}\nHash: ${e['entryHash']} ? ${e['timestampUtc']}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
