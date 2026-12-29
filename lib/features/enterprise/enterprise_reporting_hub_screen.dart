// F1 family: docs/families/F1.md
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../services/analytics/enterprise_reporting_engine.dart';
import '../../services/offline/tmg_store.dart';
import '../../widgets/tmg_messenger.dart';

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
  final ScrollController _packScrollCtrl = ScrollController();
  late Future<EnterpriseReportDocument> _reportFuture =
      EnterpriseReportingEngine.generate(
        store: widget.store,
        pack: _selectedPack,
      );
  @override
  void dispose() {
    _packScrollCtrl.dispose();
    super.dispose();
  }

  void _scrollPacksBy(double offset) {
    if (!_packScrollCtrl.hasClients) return;
    final target = (_packScrollCtrl.offset + offset).clamp(
      0.0,
      _packScrollCtrl.position.maxScrollExtent,
    );
    _packScrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  void _selectPack(EnterpriseReportPack pack) {
    setState(() {
      _selectedPack = pack;
      _reportFuture = EnterpriseReportingEngine.generate(
        store: widget.store,
        pack: _selectedPack,
      );
    });
  }

  Future _runExportAction(String label, Future Function() action) async {
    try {
      await action();
      if (!mounted) return;
      TmgMessenger.info(context, '$label ready.');
    } catch (e) {
      if (!mounted) return;
      TmgMessenger.error(context, '$label failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Enterprise Reporting Hub',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text(
            'SELECT BOARD-LEVEL REPORT PACK',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: TmgColors.bgLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: TmgColors.border),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Scroll packs left',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 34,
                  ),
                  icon: const Icon(
                    Icons.chevron_left_rounded,
                    size: 20,
                    color: TmgColors.primaryNavy,
                  ),
                  onPressed: () => _scrollPacksBy(-150),
                ),
                Expanded(
                  child: ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        TmgColors.transparent,
                        TmgColors.textPrimary,
                        TmgColors.textPrimary,
                        TmgColors.transparent,
                      ],
                      stops: [0.0, 0.03, 0.97, 1.0],
                    ).createShader(bounds),
                    blendMode: BlendMode.dstIn,
                    child: SingleChildScrollView(
                      controller: _packScrollCtrl,
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: EnterpriseReportPack.values
                            .map(
                              (p) => Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  selectedColor: TmgColors.primaryNavy,
                                  label: Text(
                                    p.title,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: _selectedPack == p
                                          ? TmgColors.onBrand
                                          : TmgColors.primaryNavy,
                                    ),
                                  ),
                                  selected: _selectedPack == p,
                                  onSelected: (_) => _selectPack(p),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Scroll packs right',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 34,
                  ),
                  icon: const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: TmgColors.primaryNavy,
                  ),
                  onPressed: () => _scrollPacksBy(150),
                ),
              ],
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
              final entries = doc.summaryKpis.entries.toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    color: TmgColors.primaryNavy,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.pack.title.toUpperCase(),
                            style: const TextStyle(
                              color: TmgColors.executiveGold,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            doc.pack.subtitle,
                            style: const TextStyle(
                              color: TmgColors.onBrandMuted,
                              fontSize: 11,
                            ),
                          ),
                          const Divider(color: TmgColors.onBrand54),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: entries
                                .map(
                                  (e) => Container(
                                    width: 155,
                                    padding: const EdgeInsets.all(9),
                                    decoration: BoxDecoration(
                                      color: TmgColors.onBrand.withValues(
                                        alpha: 0.11,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: TmgColors.onBrand54,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          e.key,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: TmgColors.onBrandMuted,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          e.value,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: TmgColors.onBrand,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                .toList(),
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
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () => _runExportAction(
                          'PDF Report',
                          () => EnterpriseReportingEngine.exportReportPdf(doc),
                        ),
                        icon: const Icon(Icons.picture_as_pdf, size: 16),
                        label: const Text(
                          'Export PDF',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.positive,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () => _runExportAction(
                          'Excel Workbook (.xlsx)',
                          () =>
                              EnterpriseReportingEngine.exportReportExcel(doc),
                        ),
                        icon: const Icon(Icons.grid_on, size: 16),
                        label: const Text(
                          'Export Excel (.xlsx)',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF128C7E),
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () => _runExportAction(
                          'WhatsApp Daily Summary',
                          () =>
                              EnterpriseReportingEngine.shareWhatsAppDailySummary(
                                doc,
                              ),
                        ),
                        icon: const Icon(Icons.chat, size: 16),
                        label: const Text(
                          'WhatsApp Summary',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _runExportAction('CSV Export', () async {
                          final csv = EnterpriseReportingEngine.buildReportCsv(
                            doc,
                          );
                          await SharePlus.instance.share(
                            ShareParams(
                              files: [
                                XFile.fromData(
                                  utf8.encode(csv),
                                  mimeType: 'text/csv',
                                  name:
                                      'TMG${doc.pack.name}${doc.businessId}.csv',
                                ),
                              ],
                              subject: 'TMG ${doc.pack.title} (CSV)',
                            ),
                          );
                        }),
                        icon: const Icon(Icons.table_chart, size: 16),
                        label: const Text(
                          'Export CSV',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _runExportAction('JSON Export', () async {
                          final jsonStr =
                              EnterpriseReportingEngine.buildReportJson(doc);
                          await SharePlus.instance.share(
                            ShareParams(
                              files: [
                                XFile.fromData(
                                  utf8.encode(jsonStr),
                                  mimeType: 'application/json',
                                  name:
                                      'TMG${doc.pack.name}${doc.businessId}.json',
                                ),
                              ],
                              subject: 'TMG ${doc.pack.title} (JSON)',
                            ),
                          );
                        }),
                        icon: const Icon(Icons.code, size: 16),
                        label: const Text(
                          'Export JSON',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _runExportAction('Word Document Export', () async {
                          final docx =
                              EnterpriseReportingEngine.buildReportDocxContent(
                                doc,
                              );
                          await SharePlus.instance.share(
                            ShareParams(
                              files: [
                                XFile.fromData(
                                  utf8.encode(docx),
                                  mimeType: 'application/msword',
                                  name:
                                      'TMG${doc.pack.name}_${doc.businessId}.doc',
                                ),
                              ],
                              subject: 'TMG ${doc.pack.title} (DOC)',
                            ),
                          );
                        }),
                        icon: const Icon(Icons.description, size: 16),
                        label: const Text(
                          'Export DOCX',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'REPORT LINE ITEMS (${doc.rows.length})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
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
                          title: Text(
                            r.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          subtitle: Text(
                            '${r.metric1} \u2022 ${r.metric2}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Chip(
                            label: Text(
                              r.status,
                              style: const TextStyle(fontSize: 11),
                            ),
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
