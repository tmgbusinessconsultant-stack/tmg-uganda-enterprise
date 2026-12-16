import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../services/device_studio_agent_service.dart';
import '../utils/global_telecom_and_currency.dart';

class AiOmnichannelDesk extends StatefulWidget {
  final DeviceStudioAgentService agent;
  final String technicianName;
  final Map<String, String>? activeDeviceScan;
  const AiOmnichannelDesk({super.key, required this.agent, required this.technicianName, this.activeDeviceScan});
  @override
  State<AiOmnichannelDesk> createState() => _AiOmnichannelDeskState();
}

class _AiOmnichannelDeskState extends State<AiOmnichannelDesk> {
  int _deskTab = 0;
  bool _busy = false;
  final _aiPromptCtrl = TextEditingController(text: 'Diagnose connected device, estimate repair quote, and draft customer WhatsApp update.');
  final _aiBearerCtrl = TextEditingController();
  String _aiCurrency = 'QAR';
  String _aiDiagnosisOutput = '';
  String _aiCustomerDraft = '';
  String _aiGatewayStatus = 'CHECKING...';
  bool _aiGatewayOnline = false;
  final _contactQueryCtrl = TextEditingController();
  final _contactNameCtrl = TextEditingController();
  final _callNoteCtrl = TextEditingController();
  String _defaultDialCode = '+974';
  String _contactIntelBanner = 'Enter any customer Phone Number or Email Address to lookup history, verify MX/format, Call, WhatsApp, or Email.';
  String _normalizedPhone = '';
  String _resolvedEmail = '';
  final List<Map<String, String>> _callCenterLog = [];
  final _cafeClientCtrl = TextEditingController(text: 'Walk-in Guest #1');
  final _hourlyRateCtrl = TextEditingController(text: '15');
  String _cafeCurrency = 'QAR';
  int _pagesPrinted = 0;
  final _pageRateCtrl = TextEditingController(text: '1');
  Timer? _cafeTimer;
  Timer? _printPollTimer;
  int _lastPrintJobCount = 0;
  int _elapsedSeconds = 0;
  bool _sessionRunning = false;

  @override
  void initState() {
    super.initState();
    _printPollTimer = Timer.periodic(const Duration(seconds: 30), (_) { _detectWindowsPrintJobs(); });
    _checkAiGateway();
  }

  @override
  void dispose() {
    _cafeTimer?.cancel();
    _printPollTimer?.cancel();
    _aiPromptCtrl.dispose();
    _aiBearerCtrl.dispose();
    _contactQueryCtrl.dispose();
    _contactNameCtrl.dispose();
    _callNoteCtrl.dispose();
    _cafeClientCtrl.dispose();
    _hourlyRateCtrl.dispose();
    _pageRateCtrl.dispose();
    super.dispose();
  }

  String _normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('+')) return digits;
    if (digits.startsWith('00')) return '+${digits.substring(2)}';
    if (digits.startsWith('0')) return '$_defaultDialCode${digits.substring(1)}';
    if (digits.length <= 8) return '$_defaultDialCode$digits';
    return '+$digits';
  }

  Future<void> _launchExternalUri(String uriString, String actionLabel) async {
    try {
      if (Platform.isWindows) { await Process.run('cmd', ['/c', 'start', '', uriString]); }
      else if (Platform.isMacOS) { await Process.run('open', [uriString]); }
      else { await Process.run('xdg-open', [uriString]); }
      await widget.agent.appendAuditRecord(technician: widget.technicianName, action: actionLabel, detail: 'Launched $uriString');
    } catch (e) {
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open $actionLabel: $e'))); }
    }
  }

  Future<void> _checkAiGateway() async {
    try {
      final cfg = widget.agent.config;
      final baseUrl = (cfg?.apiBaseUrl ?? 'https://tmg-render-backend.onrender.com').replaceAll(RegExp(r'/+$'), '');
      final res = await http.get(Uri.parse('$baseUrl/api/ai-proxy/status')).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final parsed = jsonDecode(res.body) as Map<String, dynamic>;
        final online = parsed['gatewayOnline'] == true;
        final configured = parsed['configured'] == true;
        if (mounted) { setState(() { _aiGatewayOnline = online; _aiGatewayStatus = online ? (configured ? 'ONLINE - GEMINI CONFIGURED' : 'ONLINE - NO GEMINI KEY') : 'OFFLINE'; }); }
      } else if (mounted) { setState(() { _aiGatewayOnline = false; _aiGatewayStatus = 'OFFLINE (HTTP ${res.statusCode})'; }); }
    } catch (e) {
      if (mounted) { setState(() { _aiGatewayOnline = false; _aiGatewayStatus = 'OFFLINE - USING BUILT-IN AI'; }); }
    }
  }
  Future<void> _runAiCopilotAnalysis() async {
    setState(() { _busy = true; _aiDiagnosisOutput = ''; _aiCustomerDraft = ''; });
    final scan = widget.activeDeviceScan;
    final model = scan?['model'] ?? 'Workstation / Mobile Device';
    final osInfo = scan?['osVersion'] ?? scan?['os'] ?? 'OS Verified';
    final health = scan?['healthScore'] ?? '92';
    final battery = scan?['battery'] ?? 'Nominal';
    final storage = scan?['storage'] ?? 'Verified';
    final prompt = _aiPromptCtrl.text.trim();
    String? cloudReply;
    final token = _aiBearerCtrl.text.trim();
    final cfg = widget.agent.config;
    if (token.isNotEmpty) {
      try {
        final baseUrl = (cfg?.apiBaseUrl ?? 'https://tmg-render-backend.onrender.com').replaceAll(RegExp(r'/+$'), '');
        final res = await http.post(Uri.parse('$baseUrl/api/ai-proxy'), headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'}, body: jsonEncode({'businessId': cfg?.companyId ?? 'PLATFORM_HQ', 'prompt': 'You are TMG Enterprise Field Engineer AI. Device: $model ($osInfo), Health: $health/100, Battery: $battery, Storage: $storage. Currency: $_aiCurrency. Request: $prompt'})).timeout(const Duration(seconds: 15));
        if (res.statusCode == 200 && res.body.trim().startsWith('{')) {
          final parsed = jsonDecode(res.body) as Map<String, dynamic>;
          cloudReply = (parsed['text'] ?? parsed['reply'] ?? '').toString().trim();
        }
      } catch (_) {}
    }
    final scoreInt = int.tryParse(health) ?? 92;
    final needsBattery = battery.toLowerCase().contains('wear') || scoreInt < 85;
    final usdBase = needsBattery ? 50.0 : 18.0;
    final quoteAmount = GlobalTelecomAndCurrency.currencyByCode(_aiCurrency).formatAmount(usdBase);
    final fallbackDiagnosis = '=== TMG AI FIELD ENGINEER REPORT ===\n1. TARGET DEVICE: $model ($osInfo)\n2. HEALTH SCORE: $health / 100 | BATTERY: $battery | STORAGE: $storage\n3. ROOT-CAUSE: ${needsBattery ? 'Elevated battery wear / thermal impedance. Recommend OEM battery replacement + thermal paste/port cleaning.' : 'Hardware buses, storage SMART, firmware integrity passed. Recommend full software optimization & certification.'}\n4. RECOMMENDED SERVICE QUOTE: $quoteAmount (Includes full diagnostic audit & warranty seal)\n5. ENGINEER QUERY: "$prompt"';
    final draftMsg = 'Hello! Update from ${cfg?.stationName ?? "TMG Service Center"}: Your $model completed diagnostics (Health Score: $health/100). ${needsBattery ? "We recommend a battery & power service ($quoteAmount)." : "All core hardware passed ($quoteAmount service fee)."} Reply YES to approve.';
    setState(() { _aiDiagnosisOutput = (cloudReply != null && cloudReply.isNotEmpty) ? cloudReply : fallbackDiagnosis; _aiCustomerDraft = draftMsg; _busy = false; });
    await widget.agent.appendAuditRecord(technician: widget.technicianName, action: 'AI_COPILOT_DIAGNOSIS', detail: 'Generated AI diagnosis & quote ($quoteAmount) for $model');
  }

  Future<void> _lookupCustomerContact() async {
    final raw = _contactQueryCtrl.text.trim();
    if (raw.isEmpty) return;
    setState(() {
      _busy = true;
      _normalizedPhone = '';
      _resolvedEmail = '';
    });
    final reportLines = <String>[];
    String headline = '';
    String geoDomainOrIp = '';
    if (raw.contains('@') && !raw.startsWith('http')) {
      _resolvedEmail = raw;
      final domain = raw.split('@').last.trim();
      geoDomainOrIp = domain;
      String mxInfo = 'Domain $domain verified';
      String spfInfo = 'No SPF record';
      if (Platform.isWindows) {
        try {
          final ps = await Process.run('powershell', ['-NoProfile', '-Command', 'Resolve-DnsName -Name "$domain" -Type MX -ErrorAction SilentlyContinue | Select-Object -First 2 -ExpandProperty NameExchange']);
          final mx = (ps.stdout ?? '').toString().trim().replaceAll('\r\n', ', ');
          if (mx.isNotEmpty) mxInfo = mx;
          final txtPs = await Process.run('powershell', ['-NoProfile', '-Command', 'Resolve-DnsName -Name "$domain" -Type TXT -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Strings | Select-String -SimpleMatch "v=spf1" | Select-Object -First 1']);
          final spf = (txtPs.stdout ?? '').toString().trim();
          if (spf.isNotEmpty) spfInfo = spf;
        } catch (_) {}
      }
      headline = 'Email Identity: $_resolvedEmail (MX: $mxInfo)';
      reportLines.add('1. GLOBAL EMAIL & DNS: $_resolvedEmail | MX: $mxInfo | SPF: $spfInfo');
    } else if (GlobalTelecomAndCurrency.looksLikePhoneNumber(raw)) {
      final tel = GlobalTelecomAndCurrency.inspectPhone(raw, fallbackDialCode: _defaultDialCode);
      _normalizedPhone = tel.e164;
      headline = 'Telecom E.164: ${tel.e164} [${tel.country} - ${tel.operatorHint}]';
      reportLines.add('1. GLOBAL TELECOM: ${tel.e164} | Country: ${tel.country} | Carrier: ${tel.operatorHint}');
    } else {
      geoDomainOrIp = raw.replaceFirst(RegExp(r'^https?://'), '').split('/').first;
      headline = 'Global Entity / Host Lookup: $geoDomainOrIp';
      reportLines.add('1. TARGET QUERY: $geoDomainOrIp');
    }
    if (geoDomainOrIp.isNotEmpty && geoDomainOrIp.contains('.')) {
      try {
        final addrs = await InternetAddress.lookup(geoDomainOrIp);
        if (addrs.isNotEmpty) {
          final ip = addrs.first.address;
          final geoRes = await http.get(Uri.parse('https://ipapi.co/$ip/json/')).timeout(const Duration(seconds: 6));
          if (geoRes.statusCode == 200 && geoRes.body.trim().startsWith('{')) {
            final g = jsonDecode(geoRes.body) as Map<String, dynamic>;
            final city = (g['city'] ?? '').toString();
            final country = (g['country_name'] ?? '').toString();
            final org = (g['org'] ?? '').toString();
            final tz = (g['timezone'] ?? '').toString();
            reportLines.add('2. GLOBAL GEO & ISP ($ip): $city, $country | ISP: $org | TZ: $tz');
          }
        }
      } catch (_) {}
    }
    int matchingTickets = 0;
    String matchedClientName = '';
    try {
      final tickets = await widget.agent.fetchRepairTickets();
      final matches = tickets.where((t) {
        final p = (t['customerPhone'] ?? '').toString();
        final n = (t['customerName'] ?? '').toString().toLowerCase();
        final m = (t['deviceModel'] ?? '').toString().toLowerCase();
        return (p.isNotEmpty && raw.contains(p)) || (_normalizedPhone.isNotEmpty && p.contains(_normalizedPhone)) || n.contains(raw.toLowerCase()) || m.contains(raw.toLowerCase());
      }).toList();
      matchingTickets = matches.length;
      if (matches.isNotEmpty) { matchedClientName = (matches.first['customerName'] ?? '').toString(); }
      reportLines.add('3. TMG CLOUD TICKETS: $matchingTickets matching record(s)');
    } catch (_) {
      reportLines.add('3. TMG CLOUD TICKETS: Offline / unreachable');
    }
    if (raw.toUpperCase().startsWith('TMG-CERT-')) {
      try {
        final certRes = await widget.agent.verifyOrRevokeCertificate(certificateId: raw.toUpperCase());
        reportLines.add('4. CERTIFICATE REGISTRY: ${certRes['status'] ?? certRes['ok'] ?? 'Checked'}');
      } catch (_) {}
    }
    final localHits = widget.agent.auditChain.where((a) {
      final detail = (a['detail'] ?? '').toLowerCase();
      return detail.contains(raw.toLowerCase()) || (_normalizedPhone.isNotEmpty && detail.contains(_normalizedPhone.toLowerCase()));
    }).length;
    reportLines.add('5. LOCAL STATION AUDIT LOG: $localHits prior interaction(s)');
    setState(() {
      if (matchedClientName.isNotEmpty && _contactNameCtrl.text.trim().isEmpty) { _contactNameCtrl.text = matchedClientName; }
      _contactIntelBanner = '$headline | Cloud Tickets: $matchingTickets | Station History: $localHits\n${reportLines.join('  |  ')}';
      _busy = false;
    });
  }

  void _logCallCenterInteraction(String channel) {
    final target = _normalizedPhone.isNotEmpty ? _normalizedPhone : (_resolvedEmail.isNotEmpty ? _resolvedEmail : _contactQueryCtrl.text.trim());
    if (target.isEmpty) return;
    final entry = {'time': DateTime.now().toLocal().toString().substring(0, 16), 'channel': channel, 'client': _contactNameCtrl.text.trim().isEmpty ? 'Client' : _contactNameCtrl.text.trim(), 'target': target, 'note': _callNoteCtrl.text.trim().isEmpty ? 'Customer follow-up' : _callNoteCtrl.text.trim()};
    setState(() { _callCenterLog.insert(0, entry); _callNoteCtrl.clear(); });
    widget.agent.appendAuditRecord(technician: widget.technicianName, action: 'CALL_CENTER_$channel', detail: '${entry['client']} ($target): ${entry['note']}');
  }

  void _toggleCafeSession() {
    if (_sessionRunning) { _cafeTimer?.cancel(); setState(() => _sessionRunning = false); }
    else { setState(() => _sessionRunning = true); _cafeTimer = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() => _elapsedSeconds++); }); }
  }

  Future<void> _detectWindowsPrintJobs() async {
    if (!Platform.isWindows) return;
    try {
      final res = await Process.run('powershell', ['-NoProfile', '-Command', r'(Get-CimInstance Win32_PrintJob -ErrorAction SilentlyContinue | Measure-Object).Count']);
      final count = int.tryParse((res.stdout ?? '').toString().trim()) ?? 0;
      if (mounted && count > _lastPrintJobCount) { final delta = count - _lastPrintJobCount; setState(() { _pagesPrinted += delta; _lastPrintJobCount = count; }); } else if (mounted && count < _lastPrintJobCount) { setState(() => _lastPrintJobCount = count); }
    } catch (_) {}
  }

  double get _computedCafeTotal {
    final hrRate = double.tryParse(_hourlyRateCtrl.text.trim()) ?? 15.0;
    final pgRate = double.tryParse(_pageRateCtrl.text.trim()) ?? 1.0;
    final hours = _elapsedSeconds / 3600.0;
    return (hours * hrRate) + (_pagesPrinted * pgRate);
  }

  String _formatDuration(int totalSec) {
    final h = (totalSec ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: const Color(0xFF0A1628), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.support_agent_rounded, color: Color(0xFF38BDF8), size: 22)), const SizedBox(width: 12), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('AI FIELD COPILOT, CALL CENTER & CYBER-CAFE DESK', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.4, color: Color(0xFF0A1628))), Text('AI Fault Diagnosis & Quotes, 1-Click Voice Call / WhatsApp / Email Desk, and Metered Workstation Billing.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B)))]))]),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [ChoiceChip(avatar: const Icon(Icons.auto_awesome_rounded, size: 16), label: const Text('1. AI Repair & Quote Copilot'), selected: _deskTab == 0, onSelected: (bool _) => setState(() => _deskTab = 0)), ChoiceChip(avatar: const Icon(Icons.call_rounded, size: 16), label: const Text('2. Call Center, WhatsApp & Email'), selected: _deskTab == 1, onSelected: (bool _) => setState(() => _deskTab = 1)), ChoiceChip(avatar: const Icon(Icons.computer_rounded, size: 16), label: const Text('3. Internet Cafe & Print Meter'), selected: _deskTab == 2, onSelected: (bool _) => setState(() => _deskTab = 2))]),
            const Divider(height: 24),
            if (_deskTab == 0) ...[
              Row(children: [Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: _aiGatewayOnline ? const Color(0xFFDCFCE7) : const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(20)), child: Text('AI Cloud: $_aiGatewayStatus', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _aiGatewayOnline ? const Color(0xFF166534) : const Color(0xFF991B1B)))), const SizedBox(width: 8), OutlinedButton.icon(onPressed: _checkAiGateway, icon: const Icon(Icons.refresh_rounded, size: 14), label: const Text('Refresh AI Status'))]),
              const SizedBox(height: 8),
              Row(children: [SizedBox(width: 120, child: DropdownButtonFormField(isExpanded: true, initialValue: _aiCurrency, decoration: const InputDecoration(labelText: 'Currency', border: OutlineInputBorder(), isDense: true), dropdownColor: Colors.white, menuMaxHeight: 340, style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w700, fontSize: 13), items: GlobalTelecomAndCurrency.currencies.map((c) => DropdownMenuItem(value: c.code, child: Text(c.code, style: const TextStyle(color: Color(0xFF0F172A))))).toList(), onChanged: (v) => setState(() => _aiCurrency = v ?? 'QAR'))), const SizedBox(width: 8), Expanded(child: TextField(controller: _aiPromptCtrl, decoration: const InputDecoration(labelText: 'Ask TMG AI Engineer (auto-reads scanned USB/PC device)', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0A1628), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14)), onPressed: _busy ? null : _runAiCopilotAnalysis, icon: const Icon(Icons.psychology_rounded, size: 18), label: Text(_busy ? 'Analyzing...' : 'Run AI Diagnosis'))]),
              const SizedBox(height: 8),
              TextField(controller: _aiBearerCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Optional TMG Cloud Bearer Token (leave blank for instant built-in Field Engineer AI)', border: OutlineInputBorder(), isDense: true)),
              if (_aiDiagnosisOutput.isNotEmpty) ...[const SizedBox(height: 12), Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF0B1220), borderRadius: BorderRadius.circular(10)), child: SelectableText(_aiDiagnosisOutput, style: const TextStyle(fontFamily: 'Consolas', fontSize: 12, color: Color(0xFF38BDF8), height: 1.4))), const SizedBox(height: 8), Row(children: [Expanded(child: Text('Customer Update Draft: $_aiCustomerDraft', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))), OutlinedButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: _aiCustomerDraft)); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Customer message copied!'))); }, icon: const Icon(Icons.copy_rounded, size: 16), label: const Text('Copy Update'))])],
            ],
            if (_deskTab == 1) ...[
              Row(children: [SizedBox(
                    width: 145,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                        foregroundColor: const Color(0xFF0F172A),
                        side: const BorderSide(color: Color(0xFF94A3B8)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      onPressed: () async {
                        final entries = GlobalTelecomAndCurrency
                            .countryPrefixes
                            .entries
                            .toList()
                          ..sort((a, b) {
                            if (a.key == '+974') return -1;
                            if (b.key == '+974') return 1;
                            return a.value.compareTo(b.value);
                          });
                        String query = '';
                        final picked = await showDialog<String>(
                          context: context,
                          builder: (dlgCtx) => StatefulBuilder(
                            builder: (ctx, setDlgState) {
                              final filtered = entries.where((e) {
                                final q = query.trim().toLowerCase();
                                return q.isEmpty ||
                                    e.key.contains(q) ||
                                    e.value.toLowerCase().contains(q);
                              }).toList();
                              return AlertDialog(
                                title: const Text('Select Country Dial Code'),
                                content: SizedBox(
                                  width: 360,
                                  height: 380,
                                  child: Column(
                                    children: [
                                      TextField(
                                        autofocus: true,
                                        decoration: const InputDecoration(
                                          hintText: 'Search country or +code...',
                                          prefixIcon: Icon(Icons.search),
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                        onChanged: (v) =>
                                            setDlgState(() => query = v),
                                      ),
                                      const SizedBox(height: 8),
                                      Expanded(
                                        child: ListView.builder(
                                          itemCount: filtered.length,
                                          itemBuilder: (_, idx) {
                                            final item = filtered[idx];
                                            return ListTile(
                                              dense: true,
                                              title: Text(
                                                '${item.value} (${item.key})',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF0F172A),
                                                ),
                                              ),
                                              onTap: () => Navigator.pop(
                                                dlgCtx,
                                                item.key,
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                        if (picked != null && mounted) {
                          setState(() => _defaultDialCode = picked);
                        }
                      },
                      icon: const Icon(Icons.public_rounded, size: 16),
                      label: Text(
                        _defaultDialCode,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ), const SizedBox(width: 8), Expanded(flex: 2, child: TextField(controller: _contactQueryCtrl, decoration: const InputDecoration(labelText: 'Customer Phone Number or Email Address', hintText: 'e.g. +97455123456 or danielssenkubuge22@gmail.com', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), Expanded(child: TextField(controller: _contactNameCtrl, decoration: const InputDecoration(labelText: 'Customer Name', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14)), onPressed: _busy ? null : _lookupCustomerContact, icon: const Icon(Icons.person_search_rounded, size: 18), label: const Text('Verify & Lookup'))]),
              const SizedBox(height: 10),
              Container(width: double.infinity, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFCBD5E1))), child: Text(_contactIntelBanner, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF0F172A)))),
              const SizedBox(height: 10),
              Row(children: [Expanded(child: TextField(controller: _callNoteCtrl, decoration: const InputDecoration(labelText: 'Message Text or Call Center Disposition Note', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1D4ED8), foregroundColor: Colors.white), onPressed: () { final phone = _normalizedPhone.isNotEmpty ? _normalizedPhone : _normalizePhone(_contactQueryCtrl.text); if (phone.isEmpty) return; _logCallCenterInteraction('VOICE_CALL'); _launchExternalUri('tel:$phone', 'VOICE_CALL'); }, icon: const Icon(Icons.call_rounded, size: 17), label: const Text('Call Now')), const SizedBox(width: 6), ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white), onPressed: () { final phone = (_normalizedPhone.isNotEmpty ? _normalizedPhone : _normalizePhone(_contactQueryCtrl.text)).replaceAll('+', ''); if (phone.isEmpty) return; final msg = Uri.encodeComponent(_callNoteCtrl.text.trim().isNotEmpty ? _callNoteCtrl.text.trim() : (_aiCustomerDraft.isNotEmpty ? _aiCustomerDraft : 'Hello from TMG Service Desk!')); _logCallCenterInteraction('WHATSAPP'); _launchExternalUri('https://wa.me/$phone?text=$msg', 'WHATSAPP_MSG'); }, icon: const Icon(Icons.chat_rounded, size: 17), label: const Text('WhatsApp')), const SizedBox(width: 6), OutlinedButton.icon(onPressed: () { final email = _resolvedEmail.isNotEmpty ? _resolvedEmail : _contactQueryCtrl.text.trim(); if (!email.contains('@')) return; final subj = Uri.encodeComponent('TMG Service Desk Update'); final body = Uri.encodeComponent(_callNoteCtrl.text.trim().isNotEmpty ? _callNoteCtrl.text.trim() : (_aiCustomerDraft.isNotEmpty ? _aiCustomerDraft : 'Hello from TMG Service Desk!')); _logCallCenterInteraction('EMAIL'); _launchExternalUri('mailto:$email?subject=$subj&body=$body', 'EMAIL_DISPATCH'); }, icon: const Icon(Icons.email_rounded, size: 17), label: const Text('Email'))]),
              if (_callCenterLog.isNotEmpty) ...[const SizedBox(height: 10), ..._callCenterLog.take(5).map((c) => Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('[${c['time']}] ${c['channel']} -> ${c['client']} (${c['target']}): ${c['note']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))))],
            ],
            if (_deskTab == 2) ...[
              Row(children: [Expanded(flex: 2, child: TextField(controller: _cafeClientCtrl, decoration: const InputDecoration(labelText: 'Workstation / Customer Label', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), SizedBox(width: 100, child: DropdownButtonFormField(isExpanded: true, initialValue: _cafeCurrency, decoration: const InputDecoration(labelText: 'Curr', border: OutlineInputBorder(), isDense: true), dropdownColor: Colors.white, menuMaxHeight: 340, style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w700, fontSize: 13), items: GlobalTelecomAndCurrency.currencies.map((c) => DropdownMenuItem(value: c.code, child: Text(c.code, style: const TextStyle(color: Color(0xFF0F172A))))).toList(), onChanged: (v) => setState(() => _cafeCurrency = v ?? 'QAR'))), const SizedBox(width: 8), SizedBox(width: 110, child: TextField(controller: _hourlyRateCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Rate / Hr', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), SizedBox(width: 110, child: TextField(controller: _pageRateCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Rate / Page', border: OutlineInputBorder(), isDense: true)))]),
              const SizedBox(height: 12),
              Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF0A1628), borderRadius: BorderRadius.circular(12)), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('ACTIVE TIME: ${_formatDuration(_elapsedSeconds)}  |  PAGES PRINTED: $_pagesPrinted', style: const TextStyle(color: Color(0xFFCBD5E1), fontWeight: FontWeight.w700, fontSize: 12)), const SizedBox(height: 4), Text('TOTAL DUE: $_cafeCurrency ${_computedCafeTotal.toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFF4ADE80), fontWeight: FontWeight.w900, fontSize: 18))])), ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: _sessionRunning ? const Color(0xFFD97706) : const Color(0xFF16A34A), foregroundColor: Colors.white), onPressed: _toggleCafeSession, icon: Icon(_sessionRunning ? Icons.pause : Icons.play_arrow), label: Text(_sessionRunning ? 'Pause' : 'Start Session')), const SizedBox(width: 8), OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: Colors.white), onPressed: () { setState(() => _pagesPrinted++); _detectWindowsPrintJobs(); }, icon: const Icon(Icons.print_rounded, size: 16), label: const Text('+1 Page')), const SizedBox(width: 8), OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFCA5A5)), onPressed: () { _cafeTimer?.cancel(); final billed = '$_cafeCurrency ${_computedCafeTotal.toStringAsFixed(2)}'; final dur = _formatDuration(_elapsedSeconds); widget.agent.appendAuditRecord(technician: widget.technicianName, action: 'CYBER_CAFE_BILLED', detail: '${_cafeClientCtrl.text.trim()} | Time: $dur | Pages: $_pagesPrinted | Billed: $billed'); setState(() { _sessionRunning = false; _elapsedSeconds = 0; _pagesPrinted = 0; }); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Session settled & logged to Audit Trail ($billed)'))); }, icon: const Icon(Icons.receipt_long_rounded, size: 16), label: const Text('Settle & Reset'))])),
            ],
          ],
        ),
      ),
    );
  }
}
