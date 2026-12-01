import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../services/analytics/enterprise_reporting_engine.dart';
import '../../services/offline/tmg_store.dart';
class EnterpriseReportingHubScreen extends StatefulWidget {
  final TmgStore store;
  const EnterpriseReportingHubScreen({super.key, required this.store});
  @override
  State<EnterpriseReportingHubScreen> createState() =>
      _EnterpriseReportingHubScreenState();
}
class _EnterpriseReportingHubScreenState
    extends State<EnterpriseReportingHubScreen> {
  EnterpriseReportPack _selectedPack = EnterpriseReportPack.executiveBoard;
  late Future<EnterpriseReportDocument> _reportFuture =
      EnterpriseReportingEngine.generate(
          store: widget.store, pack: _selectedPack);
  void _selectPack(EnterpriseReportPack pack) {
    setState(() {
      _selectedPack = pack;
      _reportFuture = EnterpriseReportingEngine.generate(
          store: widget.store, pack: _selectedPack);
    });
  }
  Future<void> _runExportAction(
    String label,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$label ready.'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$label failed: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'Enterprise Reporting Hub',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text(
            'SELECT BOARD-LEVEL REPORT PACK',
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: Colors.black54),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: EnterpriseReportPack.values
                  .map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(p.title,
                            style: const TextStyle(fontSize: 11)),
                        selected: _selectedPack == p,
                        onSelected: (_) => _selectPack(p),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          FutureBuilder<EnterpriseReportDocument>(
            future: _reportFuture,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final doc = snapshot.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    color: TmgColors.primaryNavy,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.pack.title.toUpperCase(),
                            style: const TextStyle(
                                color: Colors.amberAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            doc.pack.subtitle,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 11),
                          ),
                          const Divider(color: Colors.white24),
                          ...doc.summaryKpis.entries.map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(e.key,
                                      style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11.5)),
                                  Text(e.value,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11.5)),
                                ],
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
                    runSpacing: 6,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.statusGreen,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _runExportAction(
                          'PDF Report',
                          () => EnterpriseReportingEngine.exportReportPdf(doc),
                        ),
                        icon: const Icon(Icons.picture_as_pdf, size: 15),
                        label: const Text('Export PDF',
                            style: TextStyle(fontSize: 11)),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal.shade700,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _runExportAction(
                          'Excel Workbook (.xlsx)',
                          () => EnterpriseReportingEngine.exportReportExcel(doc),
                        ),
                        icon: const Icon(Icons.grid_on, size: 15),
                        label: const Text('Export Excel (.xlsx)',
                            style: TextStyle(fontSize: 11)),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF128C7E),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _runExportAction(
                          'WhatsApp Daily Summary',
                          () => EnterpriseReportingEngine
                              .shareWhatsAppDailySummary(doc),
                        ),
                        icon: const Icon(Icons.chat, size: 15),
                        label: const Text('WhatsApp Summary',
                            style: TextStyle(fontSize: 11)),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _runExportAction('CSV Export', () async {
                          final csv =
                              EnterpriseReportingEngine.buildReportCsv(doc);
                          await SharePlus.instance.share(
                            ShareParams(
                              files: [
                                XFile.fromData(
                                  utf8.encode(csv),
                                  mimeType: 'text/csv',
                                  name:
                                      'TMG_${doc.pack.name}_${doc.businessId}.csv',
                                ),
                              ],
                              subject: 'TMG ${doc.pack.title} (CSV)',
                            ),
                          );
                        }),
                        icon: const Icon(Icons.table_chart, size: 15),
                        label: const Text('Export CSV',
                            style: TextStyle(fontSize: 11)),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _runExportAction('JSON Export', () async {
                          final jsonStr =
                              EnterpriseReportingEngine.buildReportJson(doc);
                          await SharePlus.instance.share(
                            ShareParams(
                              files: [
                                XFile.fromData(
                                  utf8.encode(jsonStr),
                                  mimeType: 'application/json',
                                  name:
                                      'TMG_${doc.pack.name}_${doc.businessId}.json',
                                ),
                              ],
                              subject: 'TMG ${doc.pack.title} (JSON)',
                            ),
                          );
                        }),
                        icon: const Icon(Icons.code, size: 15),
                        label: const Text('Export JSON',
                            style: TextStyle(fontSize: 11)),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _runExportAction('Word Document Export', () async {
                          final docx =
                              EnterpriseReportingEngine.buildReportDocxContent(
                                  doc);
                          await SharePlus.instance.share(
                            ShareParams(
                              files: [
                                XFile.fromData(
                                  utf8.encode(docx),
                                  mimeType: 'application/msword',
                                  name:
                                      'TMG_${doc.pack.name}_${doc.businessId}.doc',
                                ),
                              ],
                              subject: 'TMG ${doc.pack.title} (DOC)',
                            ),
                          );
                        }),
                        icon: const Icon(Icons.description, size: 15),
                        label: const Text('Export DOCX',
                            style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'REPORT LINE ITEMS (${doc.rows.length})',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.black54),
                  ),
                  const SizedBox(height: 6),
                  if (doc.rows.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Text(
                          'No records recorded in this category yet.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                  else
                    ...doc.rows.map(
                      (r) => Card(
                        child: ListTile(
                          dense: true,
                          title: Text(r.label,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                          subtitle: Text('${r.metric1} • ${r.metric2}',
                              style: const TextStyle(fontSize: 11)),
                          trailing: Chip(
                            label: Text(r.status,
                                style: const TextStyle(fontSize: 10)),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
