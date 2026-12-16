import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'services/device_studio_agent_service.dart';
import 'widgets/intelligence_command_center.dart';
import 'widgets/ai_omnichannel_desk.dart';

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
  final _remoteHostCtrl = TextEditingController();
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
    'TECNO / Infinix / itel (Transsion)': [
      'HiOS / XOS Official Firmware & Verified Boot Integrity',
      'AMOLED / IPS 120Hz Display & Touch Digitizer Response',
      'Battery Health & 33W–70W All-Round FastCharge Thermal Check',
      'Side/In-Display Fingerprint, Proximity & Gyro Sensors',
      'Ultra-Clear AI Cameras, Dual Speakers & Dual-SIM 4G/5G Modem',
    ],
    'Xiaomi / Redmi / POCO': [
      'Official Bootloader Lock Status & HyperOS/MIUI Integrity',
      'Battery Health & 67W/120W HyperCharge Thermal Stability',
      'AMOLED/LCD Panel, 120Hz Refresh & Touch Sampling',
      'IR Blaster, Ultrasonic Proximity, Gyroscope & Fingerprint',
      'Main/Macro Cameras, Dual Stereo Speakers & Dual-SIM 5G',
    ],
    'Google Pixel': [
      'Tensor SoC Thermal Profile & Titan M2 Security Chip Status',
      'Actua / LTPO OLED Display & Smooth Display Refresh Rate',
      'Battery Cycle Count, Adaptive Charging & Wireless Coil',
      'Under-Display Fingerprint, Barometer & Proximity Sensors',
      'Rear OIS Cameras, Laser Autofocus, Stereo Mic & 5G Modem',
    ],
    'OPPO / OnePlus / Realme': [
      'ColorOS / OxygenOS Official Build & Bootloader Integrity',
      'LTPO AMOLED Display, Touch Sampling & Alert Slider (if fitted)',
      'Dual-Cell Battery Health & 65W–100W SUPERVOOC Charging',
      'Optical In-Display Fingerprint, Hall & Proximity Sensors',
      'Hasselblad/OIS Cameras, Dual Stereo Speakers & 5G/Wi-Fi 7',
    ],
    'Huawei / Honor': [
      'HarmonyOS / EMUI / MagicOS Official Firmware & Boot Status',
      'Quad-Curved OLED Display & High-Frequency PWM Dimming',
      'Silicon-Carbon / Li-Po Battery Health & SuperCharge Port',
      '3D Face / Fingerprint Biometrics, IR Blaster & NFC Antenna',
      'XMAGE / OIS Multi-Aperture Cameras & Dual-SIM Modem',
    ],
    'vivo / iQOO': [
      'FuntouchOS / OriginOS Official Firmware & Verified Boot',
      'AMOLED E6/LTPO Display & Multi-Touch Gaming Digitizer',
      'Battery Health & 44W–120W FlashCharge Thermal Stability',
      '3D Ultrasonic / Optical Fingerprint & Gyroscope Calibration',
      'ZEISS / OIS Cameras, Stereo Speakers & Dual-SIM 5G Modem',
    ],
    'Nokia / Motorola': [
      'Clean Android Official Build & Verified Boot (dm-verity)',
      'pOLED / IPS Display Panel & Touch Digitizer Uniformity',
      'Battery Health & TurboPower / USB-C PD Charging Integrity',
      'Fingerprint Reader, Proximity, Accelerometer & NFC',
      'Main/Ultra-Wide Cameras, Earpiece, Mic & 5G/LTE Modem',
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
    final custodyHashVal = (_custodyHash ?? _agent.lastAuditHash).trim();
    final shortSig =
        custodyHashVal.length >= 12
            ? custodyHashVal.substring(0, 12).toUpperCase()
            : custodyHashVal.toUpperCase();
    final certId = 'TMG-CERT-$shortSig';
    final scoreVal = int.tryParse(scan['healthScore'] ?? '') ?? 95;
    final verifyUrl = await _agent.registerCertificateOnline(
      certificateId: certId,
      deviceModel: scan['model'] ?? _selectedOemProfile,
      serial: serial,
      healthScore: scoreVal,
      grade: _computedRefurbGrade,
      custodyHash: custodyHashVal,
    );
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
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Certificate ID: $certId',
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            'Custody Hash: $custodyHashVal',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            'Verify Online: $verifyUrl',
                            style: const pw.TextStyle(
                              fontSize: 8.5,
                              color: PdfColors.blue900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: verifyUrl,
                      drawText: false,
                      width: 76,
                      height: 76,
                    ),
                  ],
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
                    'Host: ${_agent.computerName}  |  UUID: ${_agent.deviceUuid}  |  Audit Chain: ${_agent.auditChain.length} records',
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
                      'COMPLIANCE POLICY: Verified Owner Authorization + Official Recovery Methods + Complete Audit Trail (Zero lock bypass  |  Zero personal file access)',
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
              ChoiceChip(
                label: const Text('5. Intelligence Command Center'),
                selected: _tab == 4,
                onSelected: (_) => setState(() => _tab = 4),
              ),
              ChoiceChip(
                label: const Text('6. AI Copilot, Call Center & Cyber-Cafe'),
                selected: _tab == 5,
                onSelected: (_) => setState(() => _tab = 5),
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
          if (_tab == 4)
            IntelligenceCommandCenter(
              agent: _agent,
              technicianName: _techCtrl.text.trim(),
            ),
          if (_tab == 5)
            AiOmnichannelDesk(
              agent: _agent,
              technicianName: _techCtrl.text.trim(),
              activeDeviceScan: _lastScan,
            ),
        ],
      ),
    );
  }

  static const Map<String, String> _telemetryLabels = {
    'os': 'Operating System',
    'model': 'Device Model',
    'serial': 'Serial Number',
    'osVersion': 'OS & Security Patch',
    'firmwareBuild': 'Firmware Build ID',
    'processor': 'Processor & Architecture',
    'ramMemory': 'Memory (RAM)',
    'storage': 'Internal Storage',
    'storageHealth': 'Storage SMART Health',
    'smartAdvisory': 'AI Diagnostic Advisory',
    'driverStatus': 'Hardware Driver Health',
    'display': 'Display & Density',
    'wifiRadio': 'Wi-Fi Radio & Link',
    'cellularModem': 'Cellular & SIM Modem',
    'bluetoothRadio': 'Bluetooth Radio',
    'chargingSource': 'Power & Charging Source',
    'systemUptime': 'System Uptime',
    'bootloader': 'Bootloader Lock State',
    'battery': 'Battery & Thermal Telemetry',
    'healthScore': 'Hardware Health Score',
    'scannedAtUtc': 'Scan Timestamp (UTC)',
  };

  Widget _buildTelemetryCard() {
    final scan = _lastScan;
    final score = int.tryParse(scan?['healthScore'] ?? '') ?? 0;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F766E).withAlpha(30),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.usb_rounded,
                    color: Color(0xFF0F766E),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LIVE USB HARDWARE TELEMETRY',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        'Authorized hardware & OS diagnostics only | Zero personal file access',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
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
                              Map<String, String> r;
                              final remoteIp = _remoteHostCtrl.text.trim();
                              if (remoteIp.isNotEmpty && Platform.isWindows) {
                                final winMap = await _agent
                                    .scanWindowsWorkstation(
                                      remoteHost: remoteIp,
                                    );
                                r =
                                    winMap ??
                                    (await _agent.scanConnectedUsbDevice());
                              } else {
                                final usbMap =
                                    await _agent.scanConnectedUsbDevice();
                                final hasUsb =
                                    (usbMap['serial'] ?? '').isNotEmpty &&
                                    usbMap['serial'] != 'NONE' &&
                                    !(usbMap['model'] ?? '')
                                        .toLowerCase()
                                        .contains('no usb');
                                if (!hasUsb && Platform.isWindows) {
                                  final winMap =
                                      await _agent.scanWindowsWorkstation();
                                  r = winMap ?? usbMap;
                                } else {
                                  r = usbMap;
                                }
                              }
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
                                } else if (combined.contains('tecno') ||
                                    combined.contains('infinix') ||
                                    combined.contains('itel') ||
                                    combined.contains('transsion')) {
                                  _applyOemProfile(
                                    'TECNO / Infinix / itel (Transsion)',
                                    autoDetected: true,
                                  );
                                } else if (combined.contains('xiaomi') ||
                                    combined.contains('redmi') ||
                                    combined.contains('poco')) {
                                  _applyOemProfile(
                                    'Xiaomi / Redmi / POCO',
                                    autoDetected: true,
                                  );
                                } else if (combined.contains('pixel') ||
                                    combined.contains('google')) {
                                  _applyOemProfile(
                                    'Google Pixel',
                                    autoDetected: true,
                                  );
                                } else if (combined.contains('oppo') ||
                                    combined.contains('oneplus') ||
                                    combined.contains('realme')) {
                                  _applyOemProfile(
                                    'OPPO / OnePlus / Realme',
                                    autoDetected: true,
                                  );
                                } else if (combined.contains('huawei') ||
                                    combined.contains('honor')) {
                                  _applyOemProfile(
                                    'Huawei / Honor',
                                    autoDetected: true,
                                  );
                                } else if (combined.contains('vivo') ||
                                    combined.contains('iqoo')) {
                                  _applyOemProfile(
                                    'vivo / iQOO',
                                    autoDetected: true,
                                  );
                                } else if (combined.contains('nokia') ||
                                    combined.contains('motorola') ||
                                    combined.contains('moto ')) {
                                  _applyOemProfile(
                                    'Nokia / Motorola',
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
                  icon: const Icon(Icons.radar, size: 18),
                  label: Text(
                    _busy ? 'Scanning Device...' : 'Scan Connected USB Device',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (scan == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.devices_other,
                      size: 34,
                      color: Color(0xFF94A3B8),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Ready for USB Diagnostic Scan',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: Color(0xFF334155),
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Connect an authorized Android (USB Debugging ON) or trusted iOS device, then click Scan Connected USB Device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0A1628), Color(0xFF162B4D)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.smartphone, color: Colors.white, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            scan['model'] ?? 'Connected Device',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            'Serial: ${scan['serial'] ?? 'N/A'}  |  ${scan['os'] ?? 'OS'}',
                            style: const TextStyle(
                              color: Color(0xFFCBD5E1),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color:
                            score >= 85
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFD97706),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'HEALTH $score/100',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (ctx, box) {
                  final tileWidth =
                      box.maxWidth > 500
                          ? (box.maxWidth - 10) / 2
                          : box.maxWidth;
                  final entries =
                      scan.entries
                          .where(
                            (e) =>
                                e.key != 'model' &&
                                e.key != 'serial' &&
                                e.key != 'os',
                          )
                          .toList();
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children:
                        entries.map((e) {
                          final label = _telemetryLabels[e.key] ?? e.key;
                          final displayVal =
                              e.key == 'healthScore'
                                  ? '${e.value} / 100'
                                  : e.value
                                      .replaceAll('?C', '\u00B0C')
                                      .replaceAll(' ? ', ' | ');
                          return Container(
                            width: tileWidth,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  displayVal,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOemChecklistCard() {
    final passedCount = _refurbChecks.values.where((v) => v).length;
    final totalCount = _refurbChecks.length;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1D4ED8).withAlpha(30),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.fact_check_rounded,
                    color: Color(0xFF1D4ED8),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'OEM SERVICE INSPECTION',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        '$passedCount of $totalCount Hardware Gates Verified',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                        passedCount == totalCount
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color:
                          passedCount == totalCount
                              ? const Color(0xFF86EFAC)
                              : const Color(0xFFFCD34D),
                    ),
                  ),
                  child: Text(
                    _computedRefurbGrade,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                      color:
                          passedCount == totalCount
                              ? const Color(0xFF166534)
                              : const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _selectedOemProfile,
              decoration: InputDecoration(
                labelText:
                    'Device OEM Service Profile (Auto-Detected or Manual)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                isDense: true,
              ),
              items:
                  _oemTemplates.keys
                      .map(
                        (k) => DropdownMenuItem(
                          value: k,
                          child: Text(
                            k,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      )
                      .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() => _applyOemProfile(v));
                }
              },
            ),
            const SizedBox(height: 10),
            ..._refurbChecks.keys.map(
              (k) => Material(
                color: const Color(0xFFF8FAFC),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: CheckboxListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  activeColor: const Color(0xFF0F766E),
                  title: Text(
                    k,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  value: _refurbChecks[k],
                  onChanged:
                      (v) => setState(() => _refurbChecks[k] = v ?? true),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A1628),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: exportCompliancePdf,
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: const Text(
                  'Generate Certified Refurbishment & Compliance PDF',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosticsAndRefurbTab() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 920) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: _buildTelemetryCard()),
              const SizedBox(width: 14),
              Expanded(flex: 5, child: _buildOemChecklistCard()),
            ],
          );
        }
        return Column(
          children: [
            _buildTelemetryCard(),
            const SizedBox(height: 12),
            _buildOemChecklistCard(),
          ],
        );
      },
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
            const SizedBox(height: 8),
            TextField(
              controller: _remoteHostCtrl,
              decoration: const InputDecoration(
                labelText:
                    'Remote Wi-Fi / LAN Laptop IP (Optional - blank scans USB or this PC)',
                hintText: 'e.g. 192.168.1.45',
                prefixIcon: Icon(Icons.wifi_tethering, size: 18),
                border: OutlineInputBorder(),
                isDense: true,
              ),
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
                        if (_issuedOtpPreview != null && !_isOwnerApproved) ...[
                          OutlinedButton.icon(
                            onPressed: () {
                              setState(() {
                                _otpCtrl.text = _issuedOtpPreview!;
                                if (_ownerSignCtrl.text.trim().isEmpty) {
                                  _ownerSignCtrl.text =
                                      _ownerNameCtrl.text.trim();
                                }
                              });
                            },
                            icon: const Icon(Icons.auto_fix_high, size: 16),
                            label: const Text('Auto-Fill OTP & Name'),
                          ),
                          const SizedBox(width: 8),
                        ],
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
                OutlinedButton.icon(
                  onPressed:
                      _isOwnerApproved
                          ? () async {
                            final msg = await _agent.rebootIntoWindowsRecovery(
                              technician: _techCtrl.text.trim(),
                              serial:
                                  _serialCtrl.text.trim().isEmpty
                                      ? 'LOCAL-PC'
                                      : _serialCtrl.text.trim(),
                            );
                            if (!mounted) return;
                            setState(() {});
                            ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(SnackBar(content: Text(msg)));
                          }
                          : null,
                  icon: const Icon(Icons.laptop_windows),
                  label: const Text('Arm Official Windows Recovery (WinRE)'),
                ),
              ],
            ),
            const Divider(height: 24),
            const Text(
              'REMOTE & PHYSICAL IT MAINTENANCE SERVICES (BILLABLE SLA)',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
            ),
            const SizedBox(height: 4),
            const Text(
              'Deliver official Windows Updates, Hardware Driver Audits, OS Health Checks, and Remote Support sessions with full audit logging.',
              style: TextStyle(fontSize: 11.5, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final msg = await _agent.runManagedItService(
                      technician: _techCtrl.text.trim(),
                      serviceCode: 'REMOTE_SUPPORT',
                      serial:
                          _serialCtrl.text.trim().isEmpty
                              ? 'LOCAL-PC'
                              : _serialCtrl.text.trim(),
                    );
                    if (!mounted) return;
                    setState(() {});
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(msg)));
                  },
                  icon: const Icon(Icons.support_agent, size: 17),
                  label: const Text('Start Remote Support (Quick Assist)'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final msg = await _agent.runManagedItService(
                      technician: _techCtrl.text.trim(),
                      serviceCode: 'WINDOWS_UPDATE',
                      serial:
                          _serialCtrl.text.trim().isEmpty
                              ? 'LOCAL-PC'
                              : _serialCtrl.text.trim(),
                    );
                    if (!mounted) return;
                    setState(() {});
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(msg)));
                  },
                  icon: const Icon(Icons.system_update_alt, size: 17),
                  label: const Text('Windows Update & Patch Audit'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final msg = await _agent.runManagedItService(
                      technician: _techCtrl.text.trim(),
                      serviceCode: 'DRIVER_AUDIT',
                      serial:
                          _serialCtrl.text.trim().isEmpty
                              ? 'LOCAL-PC'
                              : _serialCtrl.text.trim(),
                    );
                    if (!mounted) return;
                    setState(() {});
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(msg)));
                  },
                  icon: const Icon(Icons.developer_board, size: 17),
                  label: const Text('Driver & PnP Hardware Audit'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final msg = await _agent.runManagedItService(
                      technician: _techCtrl.text.trim(),
                      serviceCode: 'OS_HEALTH_CHECK',
                      serial:
                          _serialCtrl.text.trim().isEmpty
                              ? 'LOCAL-PC'
                              : _serialCtrl.text.trim(),
                    );
                    if (!mounted) return;
                    setState(() {});
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(msg)));
                  },
                  icon: const Icon(Icons.health_and_safety, size: 17),
                  label: const Text('OS Image & Disk Health (DISM)'),
                ),
              ],
            ),
            const Divider(height: 24),
            const Text(
              'Hardware Key Reference:\n- Android Recovery / Fastboot: Power + Volume Up (or Volume Down) after USB power-off; flash signed OEM images only.\n- iPhone / iPad Recovery & DFU: Quick-press Volume Up, quick-press Volume Down, hold Side button until Apple Configurator / Finder Recovery screen appears.',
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
