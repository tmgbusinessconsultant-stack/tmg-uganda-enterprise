import 'package:share_plus/share_plus.dart';

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/governance/tenant_data_context.dart';
import '../../../core/ontology/business_ontology.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/graph/business_graph_engine.dart';
import '../../../services/intelligence/smart_data_ingestion_engine.dart';
import '../../../services/intelligence/unified_dataset.dart';

import '../../../widgets/tmg_messenger.dart';

class DataFabricImportHub extends StatefulWidget {
  final TenantDataContext tenant;
  final VoidCallback? onDatasetCommitted;

  const DataFabricImportHub({
    super.key,
    required this.tenant,
    this.onDatasetCommitted,
  });

  @override
  State<DataFabricImportHub> createState() => _DataFabricImportHubState();
}

class _DataFabricImportHubState extends State<DataFabricImportHub> {
  Uint8List? _rawBytes;
  String? _fileName;
  UnifiedDataset? _previewDataset;
  final Map<String, CanonicalField> _manualOverrides =
      <String, CanonicalField>{};
  String? _errorMsg;

  Future<void> _pickFile() async {
    setState(() => _errorMsg = null);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx', 'xls', 'csv', 'tsv', 'json'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = file.path != null
          ? await XFile(file.path!).readAsBytes()
          : null;
      if (bytes == null) {
        setState(
          () =>
              _errorMsg = 'Could not read file bytes. Please try another file.',
        );
        return;
      }
      _rawBytes = bytes;
      _fileName = file.name;
      _manualOverrides.clear();
      _recomputePreview();
    } catch (e) {
      setState(() => _errorMsg = 'Import failed: $e');
    }
  }

  void _recomputePreview() {
    if (_rawBytes == null || _fileName == null) return;
    try {
      final ds = SmartDataIngestionEngine.ingestBytes(
        tenant: widget.tenant,
        bytes: _rawBytes!,
        fileName: _fileName!,
        manualMappings: Map<String, CanonicalField>.from(_manualOverrides),
      );
      setState(() {
        _previewDataset = ds;
        _errorMsg = null;
      });
    } catch (e) {
      setState(() => _errorMsg = e.toString());
    }
  }

  void _commitToBusinessGraph() {
    final ds = _previewDataset;
    if (ds == null) return;
    BusinessGraphStore.attachDataset(ds);
    widget.onDatasetCommitted?.call();
    TmgMessenger.success(
      context,
      'Linked ${ds.records.length} clean records from "${ds.sourceName}" into TMG Business Graph!',
    );
    setState(() {
      _previewDataset = null;
      _rawBytes = null;
      _fileName = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final existing = BusinessGraphStore.datasetsFor(widget.tenant.businessId);
    final ds = _previewDataset;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.hub_rounded,
                  color: TmgColors.primaryNavy,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'TMG DATA FABRIC \u2022 AUTO EXCEL / CSV / ERP CONNECTOR',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: _pickFile,
                  icon: const Icon(Icons.upload_file, size: 16),
                  label: const Text(
                    'Upload Excel / CSV',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Drop messy POS exports, Excel sheets, Tally/QuickBooks CSVs, or JSON feeds. TMG automatically cleans dirty rows, maps columns to the Canonical Business Ontology, and links them into your Business Knowledge Graph.',
              style: TextStyle(fontSize: 12, color: TmgColors.textSecondary),
            ),
            if (_errorMsg != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: TmgColors.negativeSurface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _errorMsg!,
                  style: TextStyle(color: TmgColors.negative, fontSize: 12),
                ),
              ),
            ],
            if (ds != null) ...[
              const Divider(height: 20),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: TmgColors.infoSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: TmgColors.primaryNavy.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DATA QUALITY & SCHEMA REPORT: ${ds.sourceName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Clean Rows: ${ds.qualityReport.cleanRowCount}/${ds.qualityReport.rawRowCount} \u2022 Duplicates Removed: ${ds.qualityReport.duplicateRowsDropped} \u2022 Values Normalized: ${ds.qualityReport.valuesNormalizedCount} \u2022 Completeness: ${ds.qualityReport.completenessPercent}%',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'AUTO-DETECTED ONTOLOGY MAPPINGS (ADJUST IF NEEDED)',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: TmgColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              ...ds.rawHeaders.where((h) => h.trim().isNotEmpty).map((header) {
                final mapped = ds.columnMappings[header];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: Text(
                          header,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward,
                        size: 14,
                        color: TmgColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 5,
                        child: DropdownButtonFormField<CanonicalField?>(
                          value: mapped,
                          isDense: true,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem<CanonicalField?>(
                              value: null,
                              child: Text(
                                'Custom Attribute (Unmapped)',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            ...CanonicalField.values.map(
                              (cf) => DropdownMenuItem<CanonicalField?>(
                                value: cf,
                                child: Text(
                                  '${cf.canonicalKey} (${cf.primaryEntity.canonicalName})',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            if (val == null) {
                              _manualOverrides.remove(header);
                            } else {
                              _manualOverrides[header] = val;
                            }
                            _recomputePreview();
                          },
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.statusGreen,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: _commitToBusinessGraph,
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: Text(
                    'Activate ${ds.records.length} Records in Business Graph & Power BI',
                  ),
                ),
              ),
            ],
            if (existing.isNotEmpty) ...[
              const Divider(height: 18),
              Text(
                'ACTIVE LINKED EXTERNAL SOURCES (${existing.length})',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: TmgColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              ...existing.map(
                (item) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.table_view,
                    color: TmgColors.primaryNavy,
                    size: 20,
                  ),
                  title: Text(
                    item.sourceName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  subtitle: Text(
                    '${item.records.length} clean records \u2022 ${item.columnMappings.length} mapped ontology fields',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: TmgColors.statusRed,
                    ),
                    onPressed: () {
                      BusinessGraphStore.removeDataset(
                        widget.tenant.businessId,
                        item.datasetId,
                      );
                      widget.onDatasetCommitted?.call();
                      setState(() {});
                    },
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
