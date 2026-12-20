import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../services/device_studio_agent_service.dart';
import '../utils/global_telecom_and_currency.dart';

class IntelligenceCommandCenter extends StatefulWidget {
  final DeviceStudioAgentService agent;
  final String technicianName;

  const IntelligenceCommandCenter({
    super.key,
    required this.agent,
    required this.technicianName,
  });

  @override
  State<IntelligenceCommandCenter> createState() =>
      _IntelligenceCommandCenterState();
}

class _IntelligenceCommandCenterState extends State<IntelligenceCommandCenter> {
  int _subTab = 0;
  bool _running = false;
  String _executiveSummary =
      'Select an Intelligence Module below or tap a 1-Click Preset to fetch live telemetry.';
  String _rawOutput = '';
  int? _lastLatencyMs;
  int? _lastStatusCode;

  final _urlCtrl = TextEditingController(
    text: 'https://web.app',
  );
  String _httpMethod = 'GET';
  final _bearerCtrl = TextEditingController();
  final _postBodyCtrl = TextEditingController();

  final _domainCtrl = TextEditingController(
    text: 'tmg-uganda-enterprise.web.app',
  );
  final _portCtrl = TextEditingController(text: '443');

  final _sysFilterCtrl = TextEditingController();
  String _sysMode = 'PROCESSES';

  final _pathCtrl = TextEditingController(text: r'C:\Projects\tmg_app');
  final _patternCtrl = TextEditingController();
  final _tktCustCtrl = TextEditingController();
  final _tktPhoneCtrl = TextEditingController();
  final _tktModelCtrl = TextEditingController();
  final _tktFaultCtrl = TextEditingController();
  final _certLookupCtrl = TextEditingController();
  String _fileMode = 'LARGEST';

  @override
  void dispose() {
    _urlCtrl.dispose();
    _bearerCtrl.dispose();
    _postBodyCtrl.dispose();
    _domainCtrl.dispose();
    _portCtrl.dispose();
    _sysFilterCtrl.dispose();
    _pathCtrl.dispose();
    _patternCtrl.dispose();
    _tktCustCtrl.dispose();
    _tktPhoneCtrl.dispose();
    _tktModelCtrl.dispose();
    _tktFaultCtrl.dispose();
    _certLookupCtrl.dispose();
    super.dispose();
  }

  Future<void> _runWebApiIntel() async {
    final rawUrl = _urlCtrl.text.trim();
    if (rawUrl.isEmpty) return;
    final normalized =
        rawUrl.startsWith('http://') || rawUrl.startsWith('https://')
            ? rawUrl
            : 'https://$rawUrl';
    setState(() {
      _running = true;
      _rawOutput = '';
      _lastStatusCode = null;
      _lastLatencyMs = null;
    });
    final sw = Stopwatch()..start();
    try {
      final uri = Uri.parse(normalized);
      final headers = <String, String>{
        'User-Agent': 'TMG-Intelligence-Console/1.0',
        'Accept': 'application/json, text/plain, */*',
      };
      final token = _bearerCtrl.text.trim();
      if (token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      http.Response res;
      if (_httpMethod == 'POST') {
        headers['Content-Type'] = 'application/json';
        res = await http
            .post(uri, headers: headers, body: _postBodyCtrl.text)
            .timeout(const Duration(seconds: 15));
      } else {
        res = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 15));
      }
      sw.stop();
      final bodyTrim = res.body.trim();
      String formattedBody = bodyTrim;
      if (bodyTrim.startsWith('{') || bodyTrim.startsWith('[')) {
        try {
          final parsed = jsonDecode(bodyTrim);
          formattedBody = const JsonEncoder.withIndent('  ').convert(parsed);
        } catch (_) {}
      } else if (formattedBody.length > 4000) {
        formattedBody =
            '${formattedBody.substring(0, 4000)}\n... [Truncated ${formattedBody.length} total chars]';
      }
      final headerLines = res.headers.entries
          .map((e) => '${e.key}: ${e.value}')
          .join('\n');
      setState(() {
        _lastStatusCode = res.statusCode;
        _lastLatencyMs = sw.elapsedMilliseconds;
        _executiveSummary =
            'HTTP ${res.statusCode} (${res.reasonPhrase ?? "OK"}) in ${sw.elapsedMilliseconds}ms | Payload: ${res.bodyBytes.length} bytes';
        _rawOutput =
            '=== RESPONSE HEADERS ===\n$headerLines\n\n=== RESPONSE BODY ===\n$formattedBody';
      });
      await widget.agent.appendAuditRecord(
        technician: widget.technicianName,
        action: 'INTEL_API_QUERY',
        detail: '$_httpMethod $normalized -> HTTP ${res.statusCode}',
      );
    } catch (e) {
      sw.stop();
      setState(() {
        _lastLatencyMs = sw.elapsedMilliseconds;
        _executiveSummary = 'Request Failed: $e';
        _rawOutput = e.toString();
      });
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

    Future<void> _runPhoneProbe(String rawInput) async {
    setState(() { _running = true; _rawOutput = ''; });
    final sw = Stopwatch()..start();
    final info = GlobalTelecomAndCurrency.inspectPhone(rawInput);
    int ticketMatches = 0;
    try {
      final tickets = await widget.agent.fetchRepairTickets();
      ticketMatches = tickets.where((t) {
        final p = (t['customerPhone'] ?? '').toString().replaceAll(RegExp(r'[^0-9+]'), '');
        return p.isNotEmpty && (p.contains(info.e164) || info.e164.contains(p));
      }).length;
    } catch (_) {}
    sw.stop();
    final waDigits = info.e164.replaceAll('+', '');
    setState(() {
      _executiveSummary = 'Global Telecom E.164: ${info.e164} (${info.country} - ${info.operatorHint}) | Prior Tickets: $ticketMatches';
      _rawOutput = '=== GLOBAL TELECOM & CALLER IDENTITY PROBE ===\nNormalized E.164: ${info.e164}\nCountry / Territory: ${info.country} (${info.dialCode})\nOperator / Network Hint: ${info.operatorHint}\nMatching Repair Tickets: $ticketMatches\nProbe Time: ${sw.elapsedMilliseconds}ms\n\n=== INSTANT ACTION LINKS ===\nVoice Call URI: tel:${info.e164}\nWhatsApp Direct: https://wa.me/$waDigits';
      _running = false;
    });
    await widget.agent.appendAuditRecord(technician: widget.technicianName, action: 'INTEL_PHONE_PROBE', detail: '${info.e164} (${info.country})');
  }
Future<void> _runDomainDnsIntel() async {
    var rawInput = _domainCtrl.text.trim();
    if (rawInput.isEmpty) return;
    if (GlobalTelecomAndCurrency.looksLikePhoneNumber(rawInput)) { await _runPhoneProbe(rawInput); return; }

    String? emailUser;
    if (rawInput.contains('@') && !rawInput.startsWith('http')) {
      final parts = rawInput.split('@');
      emailUser = parts.first.trim();
      rawInput = parts.last.trim();
    }

    final domain = rawInput
        .replaceFirst(RegExp(r'^https?://'), '')
        .split('/')
        .first
        .split(':')
        .first;
    final port = int.tryParse(_portCtrl.text.trim()) ?? 443;
    setState(() {
      _running = true;
      _rawOutput = '';
      _lastStatusCode = null;
      _lastLatencyMs = null;
    });
    final sw = Stopwatch()..start();
    try {
      final addrs = await InternetAddress.lookup(domain);
      final ipList = addrs.map((a) => '${a.address} (${a.type.name})').join('\n');

      String portStatus = 'Port $port: CLOSED / TIMEOUT';
      try {
        final sock = await Socket.connect(
          domain,
          port,
          timeout: const Duration(seconds: 5),
        );
        sock.destroy();
        portStatus = 'Port $port: OPEN & REACHABLE';
      } catch (e) {
        portStatus = 'Port $port: UNREACHABLE ($e)';
      }

      String dnsRecords = '';
      String mxRecords = '';
      if (Platform.isWindows) {
        final safeDom = domain.replaceAll(RegExp(r'[^A-Za-z0-9\.\-]'), '');
        final ps = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          'Resolve-DnsName -Name "$safeDom" -ErrorAction SilentlyContinue | Select-Object Name, Type, TTL, IPAddress, NameExchange, Strings | Format-Table -AutoSize | Out-String -Width 140',
        ]);
        dnsRecords = (ps.stdout ?? '').toString().trim();

        final mxPs = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          'Resolve-DnsName -Name "$safeDom" -Type MX -ErrorAction SilentlyContinue | Select-Object Name, Type, NameExchange, Preference | Format-Table -AutoSize | Out-String -Width 140',
        ]);
        mxRecords = (mxPs.stdout ?? '').toString().trim();
      }
      sw.stop();

      final emailSection = emailUser != null
          ? '=== EMAIL IDENTITY & MAIL DOMAIN PROBE ===\nMailbox: $emailUser@$domain\nMail Provider Domain: $domain\n\n'
          : '';
      final mxSection = mxRecords.isNotEmpty
          ? '=== MAIL EXCHANGE (MX) SERVERS ===\n$mxRecords\n\n'
          : '';

      setState(() {
        _lastLatencyMs = sw.elapsedMilliseconds;
        _executiveSummary = emailUser != null
            ? 'Email Domain $domain verified (${addrs.length} IPs + MX Mail Servers) | $portStatus (${sw.elapsedMilliseconds}ms)'
            : '$domain -> ${addrs.length} IP(s) resolved | $portStatus (${sw.elapsedMilliseconds}ms)';
        _rawOutput =
            '$emailSection=== RESOLVED IP ADDRESSES ===\n$ipList\n\n=== TCP PORT PROBE ===\n$portStatus\n\n$mxSection${dnsRecords.isNotEmpty ? "=== ALL DNS RECORDS (A / AAAA / TXT / SPF) ===\n$dnsRecords" : ""}';
      });
      await widget.agent.appendAuditRecord(
        technician: widget.technicianName,
        action: 'INTEL_DOMAIN_PROBE',
        detail: '${emailUser != null ? "$emailUser@" : ""}$domain:$port ($portStatus)',
      );
    } catch (e) {
      sw.stop();
      setState(() {
        _executiveSummary = 'DNS / Domain Lookup Failed for $domain: $e';
        _rawOutput = e.toString();
      });
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _runSystemNetworkIntel() async {
    if (!Platform.isWindows) {
      setState(() {
        _executiveSummary =
            'System & Network Telemetry is optimized for Windows Workstations.';
      });
      return;
    }
    setState(() {
      _running = true;
      _rawOutput = '';
    });
    final sw = Stopwatch()..start();
    try {
      final filter = _sysFilterCtrl.text.trim().replaceAll("'", '');
      String cmd;
      if (_sysMode == 'NETWORK') {
        cmd =
            r'Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue | Select-Object LocalAddress, LocalPort, RemoteAddress, RemotePort, @{N="Process";E={(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName}} | Sort-Object RemotePort | Format-Table -AutoSize | Out-String -Width 160';
      } else if (_sysMode == 'HARDWARE') {
        cmd =
            r'Get-ComputerInfo | Select-Object CsName, CsManufacturer, CsModel, OsName, OsVersion, OsBuildNumber, CsProcessors, @{N="RAM_GB";E={[math]::Round($_.CsTotalPhysicalMemory/1GB,2)}} | Format-List | Out-String -Width 140';
      } else {
        cmd = filter.isEmpty
            ? r'Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 20 Name, Id, @{N="RAM_MB";E={[math]::Round($_.WorkingSet64/1MB,1)}}, @{N="CPU_Sec";E={[math]::Round($_.CPU,1)}} | Format-Table -AutoSize | Out-String -Width 140'
            : "Get-Process | Where-Object { \$_.Name -like '*$filter*' } | Sort-Object WorkingSet64 -Descending | Select-Object Name, Id, @{N='RAM_MB';E={[math]::Round(\$_.WorkingSet64/1MB,1)}}, @{N='CPU_Sec';E={[math]::Round(\$_.CPU,1)}} | Format-Table -AutoSize | Out-String -Width 140";
      }
      final res = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        cmd,
      ]);
      sw.stop();
      final out = (res.stdout ?? '').toString().trim();
      setState(() {
        _lastLatencyMs = sw.elapsedMilliseconds;
        _executiveSummary =
            'Live $_sysMode Intelligence captured in ${sw.elapsedMilliseconds}ms';
        _rawOutput = out.isNotEmpty ? out : 'No matching records found.';
      });
    } catch (e) {
      sw.stop();
      setState(() {
        _executiveSummary = 'System Telemetry Error: $e';
        _rawOutput = e.toString();
      });
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _runFileInspectorIntel() async {
    final targetPath = _pathCtrl.text.trim();
    if (targetPath.isEmpty) return;
    setState(() {
      _running = true;
      _rawOutput = '';
    });
    final sw = Stopwatch()..start();
    try {
final safePath = targetPath.replaceAll("'", '');
final safePat = _patternCtrl.text.trim().replaceAll("'", '');
String cmd;
if (_fileMode == 'SEARCH' && safePat.isNotEmpty) {
cmd =
"Get-ChildItem -Path '$safePath' -Recurse -File -ErrorAction SilentlyContinue | Select-String -Pattern '$safePat' -SimpleMatch | Select-Object -First 35 Filename, LineNumber, Line | Format-Table -AutoSize | Out-String -Width 160";
} else if (_fileMode == 'LARGEST') {
cmd =
"Get-ChildItem -Path '$safePath' -Recurse -File -ErrorAction SilentlyContinue | Sort-Object Length -Descending | Select-Object -First 20 Name, @{N='Size_MB';E={[math]::Round(\$_.Length/1MB,2)}}, LastWriteTime | Format-Table -AutoSize | Out-String -Width 150";
} else {
cmd =
"if (Test-Path '$safePath' -PathType Leaf) { Get-FileHash -Path '$safePath' -Algorithm SHA256 | Format-List | Out-String } else { Get-ChildItem -Path '$safePath' -File -ErrorAction SilentlyContinue | Select-Object -First 15 | Get-FileHash -Algorithm SHA256 | Select-Object Algorithm, Hash, @{N='File';E={Split-Path \$_.Path -Leaf}} | Format-Table -AutoSize | Out-String -Width 160 }";
}
final res = await Process.run('powershell', [
'-NoProfile',
'-Command',
cmd,
]);
sw.stop();
final out = (res.stdout ?? '').toString().trim();
setState(() {
_lastLatencyMs = sw.elapsedMilliseconds;
_executiveSummary =
'File Intelligence ($_fileMode) completed in ${sw.elapsedMilliseconds}ms';
_rawOutput =
out.isNotEmpty ? out : 'No files or matches found at $targetPath';
});
} catch (e) {
sw.stop();
setState(() {
_executiveSummary = 'File Inspector Error: $e';
_rawOutput = e.toString();
});
} finally {
if (mounted) setState(() => _running = false);
}
}
  Future<void> _runAllDeviceIntel() async {
    if (!Platform.isWindows) { setState(() { _executiveSummary = 'All Device Data is optimized for Windows.'; }); return; }
    setState(() { _running = true; _rawOutput = ''; });
    final sw = Stopwatch()..start();
    try {
      const cmd = r'''
$cs = Get-CimInstance Win32_ComputerSystem | Select-Object -First 1
$os = Get-CimInstance Win32_OperatingSystem | Select-Object -First 1
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$mem = Get-CimInstance Win32_PhysicalMemory | Measure-Object -Property Capacity -Sum
$bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
$disks = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | Select-Object DeviceID, @{N="FreeGB";E={[math]::Round($_.FreeSpace/1GB,1)}}, @{N="SizeGB";E={[math]::Round($_.Size/1GB,1)}}
$net = Get-CimInstance Win32_NetworkAdapterConfiguration -Filter "IPEnabled=True" | Select-Object Description, IPAddress, DefaultIPGateway
$pnp = Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue
$bad = $pnp | Where-Object { $_.ConfigManagerErrorCode -ne 0 }
Write-Output "MODEL=$($cs.Manufacturer) $($cs.Model)"
Write-Output "OS=$($os.Caption) $($os.Version)"
Write-Output "CPU=$($cpu.Name)"
Write-Output "RAM_GB=$([math]::Round($mem.Sum/1GB,1))"
Write-Output "BATTERY_PCT=$($bat.EstimatedChargeRemaining)"
Write-Output "BATTERY_STATUS=$($bat.BatteryStatus)"
Write-Output "DISKS=$($disks | ForEach-Object { "$($_.DeviceID) $($_.FreeGB)/$($_.SizeGB)GB free" } | Out-String)"
Write-Output "NET=$($net | ForEach-Object { "$($_.Description) $($_.IPAddress -join ',')" } | Out-String)"
Write-Output "PNP_TOTAL=$($pnp.Count)"
Write-Output "PROBLEM_DEVICES=$($bad.Count)"
''';
      final res = await Process.run('powershell', ['-NoProfile', '-Command', cmd]);
      sw.stop();
      final out = (res.stdout ?? '').toString().trim();
      String model = '', cpu = '', ram = '', bat = '';
      int problem = 0;
      for (final line in out.split('\n')) {
        if (line.startsWith('MODEL=')) model = line.substring(6);
        if (line.startsWith('CPU=')) cpu = line.substring(4);
        if (line.startsWith('RAM_GB=')) ram = line.substring(7);
        if (line.startsWith('BATTERY_PCT=')) bat = line.substring(12);
        if (line.startsWith('PROBLEM_DEVICES=')) problem = int.tryParse(line.substring(16).trim()) ?? 0;
      }
      int score = 95;
      final warnings = <String>[];
      if (problem > 0) { score -= problem * 10; warnings.add('$problem problem device(s)'); }
      if (bat.isNotEmpty) { final b = int.tryParse(bat) ?? 100; if (b < 20) { score -= 15; warnings.add('Battery low $b%'); } }
      if (score < 55) score = 55;
      setState(() {
        _lastLatencyMs = sw.elapsedMilliseconds;
        _executiveSummary = '$model | $cpu | RAM ${ram}GB | Battery ${bat.isEmpty ? "N/A" : "$bat%"} | Health $score/100${warnings.isEmpty ? " - All systems healthy" : " - WARNING: ${warnings.join(", ")}"}';
        _rawOutput = '=== ALL DEVICE DATA (Intelligent Summary) ===\nHealth Score: $score/100\nWarnings: ${warnings.isEmpty ? "None" : warnings.join(", ")}\n\n=== RAW TELEMETRY ===\n$out';
      });
      await widget.agent.appendAuditRecord(technician: widget.technicianName, action: 'INTEL_ALL_DEVICE', detail: 'All-device scan Health $score - $model');
    } catch (e) {
      sw.stop();
      setState(() { _executiveSummary = 'All Device scan failed: $e'; _rawOutput = e.toString(); });
    } finally { if (mounted) setState(() => _running = false); }
  }
  Future<void> _runMultiDeviceAndLogs({required bool logsOnly}) async {
    setState(() { _running = true; _rawOutput = ''; });
    final sw = Stopwatch()..start();
    try {
      if (logsOnly) {
        final logs = await widget.agent.captureLiveCrashLogs();
        sw.stop();
        setState(() { _lastLatencyMs = sw.elapsedMilliseconds; _executiveSummary = 'Live Crash & Kernel Error Stream captured in ${sw.elapsedMilliseconds}ms'; _rawOutput = logs; });
      } else {
        final fleet = await widget.agent.scanAllConnectedDevices();
        sw.stop();
        final lines = fleet.asMap().entries.map((e) => '[Device #${e.key + 1}] ${e.value['model']} | OS: ${e.value['os']} | Serial: ${e.value['serial']} | ${e.value['status'] ?? e.value['healthScore'] ?? "OK"}').join('\n');
        setState(() { _lastLatencyMs = sw.elapsedMilliseconds; _executiveSummary = 'Detected ${fleet.length} active USB / Host device(s) in ${sw.elapsedMilliseconds}ms'; _rawOutput = fleet.isEmpty ? 'No USB phones or workstations detected.' : '=== SIMULTANEOUS MULTI-DEVICE BENCH SCAN ===\n$lines'; });
      }
    } catch (e) {
      sw.stop();
      setState(() { _executiveSummary = 'Bench Diagnostic Error: $e'; _rawOutput = e.toString(); });
    } finally { if (mounted) setState(() => _running = false); }
  }

  Future<void> _handleTicketOrCert(String mode) async {
    setState(() { _running = true; _rawOutput = ''; });
    final sw = Stopwatch()..start();
    try {
      if (mode == 'CREATE_TICKET') {
        final created = await widget.agent.submitRepairTicket(customerName: _tktCustCtrl.text.trim().isEmpty ? 'Walk-in Client' : _tktCustCtrl.text.trim(), customerPhone: _tktPhoneCtrl.text.trim(), deviceModel: _tktModelCtrl.text.trim().isEmpty ? 'Mobile / PC Device' : _tktModelCtrl.text.trim(), serialOrImei: widget.agent.deviceUuid, faultDescription: _tktFaultCtrl.text.trim().isEmpty ? 'Full Hardware Diagnostics' : _tktFaultCtrl.text.trim(), estimatedCost: 0);
        sw.stop();
        setState(() { _lastLatencyMs = sw.elapsedMilliseconds; _executiveSummary = created['status'] == 'QUEUED_OFFLINE' ? 'Repair Ticket ${created['ticketId']} saved OFFLINE - will sync when online!' : 'Repair Ticket ${created['ticketId']} synced to TMG Cloud!'; _rawOutput = const JsonEncoder.withIndent('  ').convert(created); });
      } else if (mode == 'LIST_TICKETS') {
        final list = await widget.agent.fetchRepairTickets();
        sw.stop();
        setState(() { _lastLatencyMs = sw.elapsedMilliseconds; _executiveSummary = 'Loaded ${list.length} active Repair Bench Ticket(s) from TMG Cloud'; _rawOutput = const JsonEncoder.withIndent('  ').convert(list); });
      } else if (mode == 'VERIFY_CERT' || mode == 'REVOKE_CERT') {
        final certId = _certLookupCtrl.text.trim();
        if (certId.isEmpty) { throw StateError('Enter a Certificate ID (e.g. TMG-CERT-...) first.'); }
        final res = await widget.agent.verifyOrRevokeCertificate(certificateId: certId, revoke: mode == 'REVOKE_CERT');
        sw.stop();
        setState(() { _lastLatencyMs = sw.elapsedMilliseconds; _executiveSummary = mode == 'REVOKE_CERT' ? 'Certificate $certId REVOKED in TMG Registry' : 'Certificate $certId Verification Result'; _rawOutput = const JsonEncoder.withIndent('  ').convert(res); });
      }
    } catch (e) {
      sw.stop();
      setState(() { _executiveSummary = 'Cloud Bench Action Error: $e'; _rawOutput = e.toString(); });
    } finally { if (mounted) setState(() => _running = false); }
  }

  Future<void> _exportReportToDisk() async {
    if (_rawOutput.isEmpty) return;
    final userProfile = Platform.environment['USERPROFILE'] ?? Directory.systemTemp.path;
    final dir = Directory('$userProfile\\Documents\\TMG_Reports');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}\\TMG_Intelligence$ts.txt');
    await file.writeAsString('$_executiveSummary\n\n$_rawOutput', flush: true);
    if (Platform.isWindows) { await Process.run('cmd', ['/c', 'start', '', file.path]); }
    if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved & opened report: ${file.path}'))); }
  }
@override
Widget build(BuildContext context) {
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
padding: const EdgeInsets.all(9),
decoration: BoxDecoration(
color: const Color(0xFF0A1628),
borderRadius: BorderRadius.circular(10),
),
child: const Icon(
Icons.psychology_alt_rounded,
color: Color(0xFFF59E0B),
size: 22,
),
),
const SizedBox(width: 12),
const Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'GLOBAL REAL-TIME INTELLIGENCE COMMAND CENTER',
style: TextStyle(
fontWeight: FontWeight.w900,
fontSize: 14,
letterSpacing: 0.4,
color: Color(0xFF0A1628),
),
),
Text(
'Visual API Fetcher, Domain/DNS Probe, Live System & Network Telemetry, and SHA-256 File Auditor.',
style: TextStyle(
fontSize: 12,
color: Color(0xFF64748B),
),
),
],
),
),
if (_rawOutput.isNotEmpty)
OutlinedButton.icon(
onPressed: () {
Clipboard.setData(ClipboardData(text: _rawOutput));
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text('Intelligence output copied to clipboard'),
),
);
},
icon: const Icon(Icons.copy_all_rounded, size: 16),
label: const Text('Copy Report'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    onPressed: _exportReportToDisk,
                    icon: const Icon(Icons.save_alt_rounded, size: 16),
                    label: const Text('Export File'),
                  ),
],
),
const SizedBox(height: 14),
Wrap(
spacing: 8,
runSpacing: 8,
children: [
ChoiceChip(
avatar: const Icon(Icons.api_rounded, size: 16),
label: const Text('1. Web & API Fetcher'),
selected: _subTab == 0,
onSelected: (bool _) => setState(() => _subTab = 0),
),
ChoiceChip(
avatar: const Icon(Icons.dns_rounded, size: 16),
label: const Text('2. Domain, DNS & Port Probe'),
selected: _subTab == 1,
onSelected: (bool _) => setState(() => _subTab = 1),
),
ChoiceChip(
avatar: const Icon(Icons.monitor_heart_rounded, size: 16),
label: const Text('3. System & Network Live'),
selected: _subTab == 2,
onSelected: (bool _) => setState(() => _subTab = 2),
),
ChoiceChip(
avatar: const Icon(Icons.manage_search_rounded, size: 16),
label: const Text('4. File Search & SHA-256'),
selected: _subTab == 3,
onSelected: (bool _) => setState(() => _subTab = 3),
),
              ChoiceChip(
                avatar: const Icon(Icons.devices_other_rounded, size: 16),
                label: const Text('5. All Device Data'),
                selected: _subTab == 4,
                onSelected: (bool _) => setState(() => _subTab = 4),
              ),
              ChoiceChip(
                avatar: const Icon(Icons.usb_rounded, size: 16),
                label: const Text('6. Multi-Device & Crash Logs'),
                selected: _subTab == 5,
                onSelected: (bool _) => setState(() => _subTab = 5),
              ),
              ChoiceChip(
                avatar: const Icon(Icons.confirmation_number_rounded, size: 16),
                label: const Text('7. Repair Tickets & Certs'),
                selected: _subTab == 6,
                onSelected: (bool _) => setState(() => _subTab = 6),
              ),
],
),
const Divider(height: 24),
                if (_subTab == 5) ...[
          Wrap(spacing: 10, runSpacing: 8, children: [
            ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0A1628), foregroundColor: Colors.white), onPressed: _running ? null : () => _runMultiDeviceAndLogs(logsOnly: false), icon: const Icon(Icons.devices_rounded, size: 18), label: const Text('Scan All USB & Host Devices')),
            ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFB91C1C), foregroundColor: Colors.white), onPressed: _running ? null : () => _runMultiDeviceAndLogs(logsOnly: true), icon: const Icon(Icons.bug_report_rounded, size: 18), label: const Text('Capture Live Crash & Kernel Error Logs')),
          ]),
        ],
        if (_subTab == 6) ...[
          Row(children: [Expanded(child: TextField(controller: _tktCustCtrl, decoration: const InputDecoration(labelText: 'Client Name', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), Expanded(child: TextField(controller: _tktPhoneCtrl, decoration: const InputDecoration(labelText: 'Client Phone', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), Expanded(child: TextField(controller: _tktModelCtrl, decoration: const InputDecoration(labelText: 'Device Model', border: OutlineInputBorder(), isDense: true)))]),
          const SizedBox(height: 8),
          Row(children: [Expanded(child: TextField(controller: _tktFaultCtrl, decoration: const InputDecoration(labelText: 'Fault / Service Issue', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white), onPressed: _running ? null : () => _handleTicketOrCert('CREATE_TICKET'), icon: const Icon(Icons.add_task_rounded, size: 18), label: const Text('Create Ticket')), const SizedBox(width: 6), OutlinedButton.icon(onPressed: _running ? null : () => _handleTicketOrCert('LIST_TICKETS'), icon: const Icon(Icons.list_alt_rounded, size: 18), label: const Text('Load Tickets'))]),
          const SizedBox(height: 10),
          Row(children: [Expanded(child: TextField(controller: _certLookupCtrl, decoration: const InputDecoration(labelText: 'Certificate ID (e.g. TMG-CERT-...)', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), ElevatedButton.icon(onPressed: _running ? null : () => _handleTicketOrCert('VERIFY_CERT'), icon: const Icon(Icons.verified_rounded, size: 18), label: const Text('Verify Cert')), const SizedBox(width: 6), OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade800), onPressed: _running ? null : () => _handleTicketOrCert('REVOKE_CERT'), icon: const Icon(Icons.block_rounded, size: 18), label: const Text('Revoke Cert'))]),
        ],if (_subTab == 4) ...[
          Row(
            children: [
              Expanded(child: Text('One click reads CPU, RAM, Battery, Disks, Network, USB/PnP + Problem Devices and gives you a Health Score + Warnings.', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14)),
                onPressed: _running ? null : _runAllDeviceIntel,
                icon: const Icon(Icons.memory_rounded, size: 18),
                label: Text(_running ? 'Reading...' : 'Read All Device Data'),
              ),
            ],
          ),
        ],if (_subTab == 0) ...[
Wrap(
spacing: 8,
runSpacing: 6,
children: [
ActionChip(
label: const Text('Preset: TMG Live Web'),
onPressed: () => setState(() {
_httpMethod = 'GET';
_urlCtrl.text = 'web.app';
}),
),
ActionChip(
label: const Text('Preset: TMG Render Health'),
onPressed: () => setState(() {
_httpMethod = 'GET';
_urlCtrl.text =
'tmg-render-backend.onrender.com';
}),
),
ActionChip(
label: const Text('Preset: GitHub Repo Info'),
onPressed: () => setState(() {
_httpMethod = 'GET';
_urlCtrl.text =
'github.com';
}),
),
],
),
const SizedBox(height: 10),
Row(
children: [
SizedBox(
width: 105,
child: DropdownButtonFormField(
        isExpanded: true,
initialValue: _httpMethod,
decoration: const InputDecoration(
labelText: 'Method',
border: OutlineInputBorder(),
isDense: true,
),
items: const [
DropdownMenuItem(value: 'GET', child: Text('GET')),
DropdownMenuItem(value: 'POST', child: Text('POST')),
],
onChanged: (v) =>
setState(() => _httpMethod = v ?? 'GET'),
),
),
const SizedBox(width: 8),
Expanded(
child: TextField(
controller: _urlCtrl,
decoration: const InputDecoration(
labelText: 'Target API or Website URL',
hintText: 'example.com',
border: OutlineInputBorder(),
isDense: true,
),
),
),
const SizedBox(width: 8),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: const Color(0xFF0A1628),
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(
horizontal: 16,
vertical: 14,
),
),
onPressed: _running ? null : _runWebApiIntel,
icon: const Icon(Icons.bolt_rounded, size: 18),
label: Text(_running ? 'Fetching...' : 'Fetch Data'),
),
],
),
const SizedBox(height: 8),
TextField(
controller: _bearerCtrl,
obscureText: true,
decoration: const InputDecoration(
labelText: 'Optional OAuth2 / Bearer Token (Gmail, GitHub, API)',
border: OutlineInputBorder(),
isDense: true,
),
),
if (_httpMethod == 'POST') ...[
const SizedBox(height: 8),
TextField(
controller: _postBodyCtrl,
maxLines: 3,
decoration: const InputDecoration(
labelText: 'JSON Request Body',
hintText: '{"key": "value"}',
border: OutlineInputBorder(),
isDense: true,
),
),
],
],
if (_subTab == 1) ...[
Row(
children: [
Expanded(
flex: 3,
child: TextField(
controller: _domainCtrl,
decoration: const InputDecoration(
labelText: 'Any Domain, Email, Website, IP, or International Phone Number',
hintText: 'gmail.com or tmg-uganda-enterprise.web.app',
border: OutlineInputBorder(),
isDense: true,
),
),
),
const SizedBox(width: 8),
SizedBox(
width: 100,
child: TextField(
controller: _portCtrl,
keyboardType: TextInputType.number,
decoration: const InputDecoration(
labelText: 'TCP Port',
border: OutlineInputBorder(),
isDense: true,
),
),
),
const SizedBox(width: 8),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: const Color(0xFF0F766E),
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(
horizontal: 16,
vertical: 14,
),
),
onPressed: _running ? null : _runDomainDnsIntel,
icon: const Icon(Icons.radar_rounded, size: 18),
label: Text(_running ? 'Probing...' : 'Run DNS & Port'),
),
],
),
],
if (_subTab == 2) ...[
Row(
children: [
SizedBox(
width: 190,
child: DropdownButtonFormField(
        isExpanded: true,
initialValue: _sysMode,
decoration: const InputDecoration(
labelText: 'Telemetry Scope',
border: OutlineInputBorder(),
isDense: true,
),
items: const [
DropdownMenuItem(
value: 'PROCESSES',
child: Text('Top Processes (RAM/CPU)'),
),
DropdownMenuItem(
value: 'NETWORK',
child: Text('Active TCP Connections'),
),
DropdownMenuItem(
value: 'HARDWARE',
child: Text('OS & BIOS Hardware'),
),
],
onChanged: (v) =>
setState(() => _sysMode = v ?? 'PROCESSES'),
),
),
const SizedBox(width: 8),
Expanded(
child: TextField(
controller: _sysFilterCtrl,
decoration: const InputDecoration(
labelText: 'Optional Process Filter (e.g. chrome, dart, node)',
border: OutlineInputBorder(),
isDense: true,
),
),
),
const SizedBox(width: 8),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: const Color(0xFF1D4ED8),
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(
horizontal: 16,
vertical: 14,
),
),
onPressed: _running ? null : _runSystemNetworkIntel,
icon: const Icon(Icons.speed_rounded, size: 18),
label: Text(_running ? 'Scanning...' : 'Capture Live'),
),
],
),
],
if (_subTab == 3) ...[
Row(
children: [
SizedBox(
width: 185,
child: DropdownButtonFormField(
        isExpanded: true,
initialValue: _fileMode,
decoration: const InputDecoration(
labelText: 'Audit Mode',
border: OutlineInputBorder(),
isDense: true,
),
items: const [
DropdownMenuItem(
value: 'HASH',
child: Text('SHA-256 Checksum'),
),
DropdownMenuItem(
value: 'LARGEST',
child: Text('Top 20 Largest Files'),
),
DropdownMenuItem(
value: 'SEARCH',
child: Text('Text / Code Search'),
),
],
onChanged: (v) =>
setState(() => _fileMode = v ?? 'HASH'),
),
),
const SizedBox(width: 8),
Expanded(
child: TextField(
controller: _pathCtrl,
decoration: const InputDecoration(
labelText: 'Folder or File Path',
border: OutlineInputBorder(),
isDense: true,
),
),
),
const SizedBox(width: 8),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: const Color(0xFF0A1628),
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(
horizontal: 16,
vertical: 14,
),
),
onPressed: _running ? null : _runFileInspectorIntel,
icon: const Icon(Icons.verified_outlined, size: 18),
label: Text(_running ? 'Auditing...' : 'Inspect Files'),
),
],
),
if (_fileMode == 'SEARCH') ...[
const SizedBox(height: 8),
TextField(
controller: _patternCtrl,
decoration: const InputDecoration(
labelText: 'Search Text or Pattern inside files',
border: OutlineInputBorder(),
isDense: true,
),
),
],
],
const SizedBox(height: 14),
Container(
width: double.infinity,
padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
decoration: BoxDecoration(
color: const Color(0xFFF1F5F9),
borderRadius: BorderRadius.circular(8),
border: Border.all(color: const Color(0xFFCBD5E1)),
),
child: Row(
children: [
Icon(
_lastStatusCode != null &&
_lastStatusCode! >= 200 &&
_lastStatusCode! < 300
? Icons.check_circle_rounded
: Icons.info_outline_rounded,
size: 18,
color: const Color(0xFF0F766E),
),
const SizedBox(width: 8),
Expanded(
child: Text(
_executiveSummary,
style: const TextStyle(
fontWeight: FontWeight.w800,
fontSize: 12,
color: Color(0xFF0F172A),
),
),
),
if (_lastLatencyMs != null)
Text(
'${_lastLatencyMs}ms',
style: const TextStyle(
fontWeight: FontWeight.w900,
fontSize: 11.5,
color: Color(0xFF1D4ED8),
),
),
],
),
),
if (_rawOutput.isNotEmpty) ...[
const SizedBox(height: 10),
Container(
width: double.infinity,
constraints: const BoxConstraints(maxHeight: 340),
padding: const EdgeInsets.all(12),
decoration: BoxDecoration(
color: const Color(0xFF0B1220),
borderRadius: BorderRadius.circular(10),
),
child: SingleChildScrollView(
child: SelectableText(
_rawOutput,
style: const TextStyle(
fontFamily: 'Consolas',
fontSize: 11.5,
color: Color(0xFF38BDF8),
height: 1.4,
),
),
),
),
],
],
),
),
);
}
}
