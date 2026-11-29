import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/security/audit_compliance_engine.dart';
import '../../services/security/audit_log_service.dart';

class AuditComplianceDashboardScreen extends StatefulWidget {
  final TmgStore store;

  const AuditComplianceDashboardScreen({super.key, required this.store});

  @override
  State<AuditComplianceDashboardScreen> createState() =>
      _AuditComplianceDashboardScreenState();
}

class _AuditComplianceDashboardScreenState
    extends State<AuditComplianceDashboardScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _roleFilter = 'ALL';
  AuditModuleFilter _moduleFilter = AuditModuleFilter.all;
  AuditDateWindow _dateWindow = AuditDateWindow.allTime;
  late Future<List> _entriesFuture =
      AuditLogService.all(businessId: widget.store.activeBusiness.id);
  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }
  void _reload() {
    setState(() {
      _entriesFuture =
          AuditLogService.all(businessId: widget.store.activeBusiness.id);
    });
  }
  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'Audit & Compliance Center',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Audit Logs',
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
        ],
      ),
      body: FutureBuilder<List>(
        future: _entriesFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final allEntries = List<AuditLogEntry>.from(snapshot.data!);
          final filtered = AuditComplianceEngine.filterEntries(
            allEntries,
            AuditFilterCriteria(
              searchQuery: _searchCtrl.text,
              roleFilter: _roleFilter,
              moduleFilter: _moduleFilter,
              dateWindow: _dateWindow,
            ),
          );
          final metrics = AuditComplianceEngine.computeMetrics(filtered);
          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Card(
                color: TmgColors.primaryNavy,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'COMPLIANCE SCORE',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.bold),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: TmgColors.statusGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${metrics.complianceScore}/100',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Approvals: ${metrics.approvalsGranted} • Rejected: ${metrics.rejectedActions} • Backups: ${metrics.backupEvents} • Restores: ${metrics.restoreEvents} • Syncs: ${metrics.syncEvents}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 18),
                  hintText: 'Search actor, action, PO, backup, approval...',
                  isDense: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['ALL', 'BOSS', 'SUPERVISOR', 'WORKER', 'SYSTEM']
                      .map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('Role: $r',
                                style: const TextStyle(fontSize: 10.5)),
                            selected: _roleFilter == r,
                            onSelected: (_) => setState(() => _roleFilter = r),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 4),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: AuditModuleFilter.values
                      .map(
                        (m) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(m.label,
                                style: const TextStyle(fontSize: 10.5)),
                            selected: _moduleFilter == m,
                            onSelected: (_) =>
                                setState(() => _moduleFilter = m),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 4),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: AuditDateWindow.values
                      .map(
                        (w) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(w.label,
                                style: const TextStyle(fontSize: 10.5)),
                            selected: _dateWindow == w,
                            onSelected: (_) => setState(() => _dateWindow = w),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      final csv = AuditComplianceEngine.buildAuditCsv(filtered);
                      SharePlus.instance.share(ShareParams(text: csv));
                    },
                    icon: const Icon(Icons.table_chart, size: 15),
                    label: const Text('Export CSV',
                        style: TextStyle(fontSize: 11)),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      final jsonStr = AuditComplianceEngine.buildAuditJson(
                        business: biz,
                        entries: filtered,
                      );
                      SharePlus.instance.share(ShareParams(text: jsonStr));
                    },
                    icon: const Icon(Icons.code, size: 15),
                    label: const Text('Export JSON',
                        style: TextStyle(fontSize: 11)),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => AuditComplianceEngine.exportAuditPdf(
                      business: biz,
                      entries: filtered,
                    ),
                    icon: const Icon(Icons.picture_as_pdf, size: 15),
                    label: const Text('Export Audit PDF',
                        style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'MATCHING AUDIT EVENTS (${filtered.length})',
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.black54),
              ),
              const SizedBox(height: 6),
              if (filtered.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No audit events match the active filter criteria.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                )
              else
                ...filtered.map(
                  (e) => Card(
                    child: ListTile(
                      dense: true,
                      title: Text(
                        '${e.action} • ${e.actorName} (${e.actorRole})',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      subtitle: Text(
                        '${AuditComplianceEngine.classifyModule(e).label} • ${DateFormat('dd MMM yyyy, HH:mm').format(e.timestamp)}\n${e.details}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

