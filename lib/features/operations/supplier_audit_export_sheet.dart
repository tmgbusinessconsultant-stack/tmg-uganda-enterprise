// F6 family: docs/families/F6.md
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/localization/language_governance_engine.dart';
import '../../core/localization/tmg_doc_labels.dart';
import '../../core/theme/app_theme.dart';
import '../../services/offline/tmg_store.dart';

class SupplierAuditExportSheet extends StatefulWidget {
  final TmgStore store;
  const SupplierAuditExportSheet({super.key, required this.store});

  static String buildCsv({
    required List<SupplierAuditEntry> entries,
    String supplierIdFilter = 'ALL',
    String eventTypeFilter = 'ALL',
    DateTime? sinceDate,
    SupportedLanguage language = SupportedLanguage.english,
  }) {
    final filtered = filterEntries(
      entries: entries,
      supplierIdFilter: supplierIdFilter,
      eventTypeFilter: eventTypeFilter,
      sinceDate: sinceDate,
    );
    final buf = StringBuffer(TmgSupplierAuditLabels.of(language).csvHeader);
    for (final e in filtered) {
      final ts = e.timestamp.toIso8601String();
      final safeName = e.supplierName.replaceAll(',', ' ');
      final safeDetails = e.details.replaceAll(',', ';').replaceAll('\n', ' ');
      buf.writeln(
        '$ts,${e.supplierId},$safeName,${e.orderId ?? ''},${e.eventType},$safeDetails,${e.deviceId}',
      );
    }
    return buf.toString();
  }

  static List<SupplierAuditEntry> filterEntries({
    required List<SupplierAuditEntry> entries,
    String supplierIdFilter = 'ALL',
    String eventTypeFilter = 'ALL',
    DateTime? sinceDate,
  }) {
    return entries.where((e) {
      if (supplierIdFilter != 'ALL' && e.supplierId != supplierIdFilter) {
        return false;
      }
      if (eventTypeFilter != 'ALL' && e.eventType != eventTypeFilter) {
        return false;
      }
      if (sinceDate != null && e.timestamp.isBefore(sinceDate)) return false;
      return true;
    }).toList();
  }

  @override
  State<SupplierAuditExportSheet> createState() =>
      _SupplierAuditExportSheetState();
}

class _SupplierAuditExportSheetState extends State<SupplierAuditExportSheet> {
  String _selectedSupplierId = 'ALL';
  String _selectedEventType = 'ALL';
  bool _todayOnly = false;

  @override
  Widget build(BuildContext context) {
    final L = TmgSupplierAuditLabels.of(
      SupportedLanguage.fromCode(widget.store.preferredLanguageCode),
    );
    final now = DateTime.now();
    final since = _todayOnly ? DateTime(now.year, now.month, now.day) : null;
    final filtered = SupplierAuditExportSheet.filterEntries(
      entries: widget.store.supplierAuditLogs,
      supplierIdFilter: _selectedSupplierId,
      eventTypeFilter: _selectedEventType,
      sinceDate: since,
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  L.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: TmgColors.primaryNavy,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _selectedSupplierId,
                    decoration: InputDecoration(
                      labelText: L.supplier,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'ALL',
                        child: Text(L.allSuppliers),
                      ),
                      ...widget.store.suppliers.map(
                        (s) => DropdownMenuItem(
                          value: s.id,
                          child: Text('${s.name} (${s.supplierCode})'),
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedSupplierId = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _selectedEventType,
                    decoration: InputDecoration(
                      labelText: L.eventType,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem(value: 'ALL', child: Text(L.allEvents)),
                      DropdownMenuItem(value: 'LOGIN', child: Text(L.login)),
                      DropdownMenuItem(
                        value: 'PIN_CHANGED',
                        child: Text(L.pinChanged),
                      ),
                      DropdownMenuItem(
                        value: 'STATUS_CHANGE',
                        child: Text(L.statusChange),
                      ),
                      DropdownMenuItem(
                        value: 'GPS_SHARED',
                        child: Text(L.gpsShared),
                      ),
                      DropdownMenuItem(
                        value: 'ORDER_CONFIRMED',
                        child: Text(L.orderConfirmed),
                      ),
                      DropdownMenuItem(
                        value: 'UNAUTHORIZED',
                        child: Text(L.unauthorized),
                      ),
                      DropdownMenuItem(value: 'LOGOUT', child: Text(L.logout)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedEventType = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                FilterChip(
                  selected: _todayOnly,
                  label: Text(L.todayOnly),
                  onSelected: (v) => setState(() => _todayOnly = v),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: () async {
                    final csv = SupplierAuditExportSheet.buildCsv(
                      entries: widget.store.supplierAuditLogs,
                      supplierIdFilter: _selectedSupplierId,
                      eventTypeFilter: _selectedEventType,
                      sinceDate: since,
                      language: SupportedLanguage.fromCode(
                        widget.store.preferredLanguageCode,
                      ),
                    );
                    await SharePlus.instance.share(
                      ShareParams(
                        text: csv,
                        subject:
                            '${L.subject} (${filtered.length} ${L.events})',
                      ),
                    );
                  },
                  icon: const Icon(Icons.download, size: 16),
                  label: Text('${L.exportCsv} (${filtered.length})'),
                ),
              ],
            ),
            const Divider(),
            SizedBox(
              height: 280,
              child: filtered.isEmpty
                  ? Center(child: Text(L.noEntries))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final e = filtered[idx];
                        return ListTile(
                          dense: true,
                          title: Text(
                            '${e.eventType} \u2022 ${e.supplierName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            '${e.details}\n${DateFormat('dd MMM HH:mm:ss').format(e.timestamp)} \u2022 ${L.device}: ${e.deviceId}',
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
