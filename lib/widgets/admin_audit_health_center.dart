import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../services/monitoring/app_telemetry_service.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/security/audit_log_service.dart';
import '../../services/website/website_generator_service.dart';

class AdminAuditAndHealthCenter extends StatefulWidget {
  final TmgStore store;
  const AdminAuditAndHealthCenter({super.key, required this.store});
  @override
  State<AdminAuditAndHealthCenter> createState() =>
      _AdminAuditAndHealthCenterState();
}

class _AdminAuditAndHealthCenterState extends State<AdminAuditAndHealthCenter> {
  String _roleFilter = 'ALL';
  String _search = '';
  List<dynamic> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final items = await AuditLogService.recentLogs(limit: 150);
    if (!mounted) return;
    setState(() {
      _logs = items;
      _loading = false;
    });
  }

  Future<void> exportJson() async {
    final jsonStr = await AuditLogService.exportLogsJson();
    final bytes = Uint8List.fromList(utf8.encode(jsonStr));
    final fileName = 'TMG_ADMIN_AUDIT_${DateTime.now().millisecondsSinceEpoch}.json';
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/json', name: fileName)],
        subject: 'TMG Enterprise Audit & Telemetry Report',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalBranches = widget.store.businesses.fold<int>(
      0,
      (sum, b) => sum + b.branches.length,
    );
    final totalWorkers = widget.store.businesses.fold<int>(
      0,
      (sum, b) => sum + b.branches.fold<int>(0, (s, br) => s + br.workers.length),
    );
    final telemetryEvents = AppTelemetryService.recentEvents;
    final fatalCount =
        telemetryEvents.where((e) => e.level == 'FATAL').length;
    final filteredLogs = _logs.where((l) {
      if (_roleFilter != 'ALL' && l.actorRole.toString().toUpperCase() != _roleFilter) {
        return false;
      }
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return l.actorName.toString().toLowerCase().contains(q) ||
          l.action.toString().toLowerCase().contains(q) ||
          l.details.toString().toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: TmgColors.primaryNavy,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PLATFORM HEALTH, TELEMETRY & AUDIT CENTER',
                  style: TextStyle(
                    color: TmgColors.accentGold,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _metricChip('Active Businesses', '${widget.store.businesses.length}', Colors.greenAccent),
                    _metricChip('Branches / Staff', '$totalBranches / $totalWorkers', Colors.cyanAccent),
                    _metricChip('Exported Sites', '${WebsiteGeneratorService.exportedSites.length}', Colors.amberAccent),
                    _metricChip('Fatal Errors', '$fatalCount', fatalCount == 0 ? Colors.greenAccent : Colors.redAccent),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Filter audit logs by worker, action, or details...',
                  prefixIcon: Icon(Icons.search, size: 18),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: TmgColors.primaryNavy),
              tooltip: 'Refresh Logs',
              onPressed: _reload,
              icon: const Icon(Icons.refresh, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              onPressed: exportJson,
              icon: const Icon(Icons.download, size: 16),
              label: const Text('Export JSON', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['ALL', 'BOSS', 'WORKER', 'TMG_ADMIN', 'SYSTEM']
                .map(
                  (role) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(role, style: const TextStyle(fontSize: 11)),
                      selected: _roleFilter == role,
                      onSelected: (_) => setState(() => _roleFilter = role),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 10),
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          )
        else if (filteredLogs.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No audit log entries match the selected filter.'),
            ),
          )
        else
          ...filteredLogs.take(40).map(
            (entry) => Card(
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: entry.action.toString().contains('ERROR') ||
                          entry.action.toString().contains('FAILED')
                      ? TmgColors.statusRed
                      : TmgColors.primaryNavy,
                  child: const Icon(Icons.history, color: Colors.white, size: 15),
                ),
                title: Text(
                  '${entry.action} - ${entry.actorName} (${entry.actorRole})',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                subtitle: Text(
                  '${entry.details}\n${DateFormat('dd MMM yyyy HH:mm:ss').format(entry.timestamp)}',
                  style: const TextStyle(fontSize: 11),
                ),
                isThreeLine: true,
              ),
            ),
          ),
      ],
    );
  }

  Widget _metricChip(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
          Text(value, style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 14)),
        ],
      ),
    );
  }
}

