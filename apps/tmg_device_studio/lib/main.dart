import 'dart:convert';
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
  Map<String, String>? _lastScan;
  String? _error;
  bool _busy = false;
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
    super.dispose();
  }

  Future<void> exportPdf(Map<String, String> scan) async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build:
            (ctx) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'TMG DEVICE STUDIO - CERTIFIED DIAGNOSTIC REPORT',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 12),
                ...scan.entries.map(
                  (e) => pw.Text('${e.key.toUpperCase()}: ${e.value}'),
                ),
              ],
            ),
      ),
    );
    await Printing.sharePdf(
      bytes: await doc.save(),
      filename: 'TMG_Scan_${scan['serial'] ?? 'Device'}.pdf',
    );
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
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _agent.statusDetail,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Host: ${_agent.computerName} - UUID: ${_agent.deviceUuid} - Offline Queue: ${_agent.offlineSyncQueue.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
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
                                      final s =
                                          await _agent.scanConnectedUsbDevice();
                                      if (mounted) {
                                        setState(() => _lastScan = s);
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        setState(() => _error = e.toString());
                                      }
                                    } finally {
                                      if (mounted) {
                                        setState(() => _busy = false);
                                      }
                                    }
                                  },
                          icon: const Icon(Icons.usb),
                          label: const Text('Scan Connected USB Device'),
                        ),
                        OutlinedButton(
                          onPressed: () {
                            final ctrl = TextEditingController();
                            showDialog(
                              context: context,
                              builder:
                                  (ctx) => AlertDialog(
                                    title: const Text(
                                      'Load Station Manifest (station.json)',
                                    ),
                                    content: TextField(
                                      controller: ctrl,
                                      maxLines: 6,
                                      decoration: const InputDecoration(
                                        hintText:
                                            'Paste station.json from TMG Admin Portal...',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text('Cancel'),
                                      ),
                                      ElevatedButton(
                                        onPressed: () async {
                                          final map =
                                              jsonDecode(ctrl.text.trim())
                                                  as Map<String, dynamic>;
                                          _agent.config =
                                              BoundStationConfig.fromJson(map);
                                          Navigator.pop(ctx);
                                          await _agent
                                              .registerAndActivateWithCloud();
                                          if (mounted) setState(() {});
                                        },
                                        child: const Text('Activate Station'),
                                      ),
                                    ],
                                  ),
                            );
                          },
                          child: const Text('Bind station.json'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null)
              Card(
                color: Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            if (_lastScan != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${_lastScan!['model']} (${_lastScan!['os']})',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => exportPdf(_lastScan!),
                            icon: const Icon(Icons.picture_as_pdf, size: 16),
                            label: const Text('Export PDF Report'),
                          ),
                        ],
                      ),
                      const Divider(),
                      ..._lastScan!.entries.map(
                        (e) => Text(
                          '${e.key}: ${e.value}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
