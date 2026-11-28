import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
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
  }) {
    final filtered = filterEntries(
      entries: entries,
      supplierIdFilter: supplierIdFilter,
      eventTypeFilter: eventTypeFilter,
      sinceDate: sinceDate,
    );
    final buf = StringBuffer('Timestamp,SupplierID,SupplierName,OrderID,EventType,Details,DeviceID\n');
    for (final e in filtered) {
      final ts = e.timestamp.toIso8601String();
      final safeName = e.supplierName.replaceAll(',', ' ');
      final safeDetails = e.details.replaceAll(',', ';').replaceAll('\n', ' ');
      buf.writeln('$ts,${e.supplierId},$safeName,${e.orderId ?? ''},${e.eventType},$safeDetails,${e.deviceId}');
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
      if (supplierIdFilter != 'ALL' && e.supplierId != supplierIdFilter) return false;
      if (eventTypeFilter != 'ALL' && e.eventType != eventTypeFilter) return false;
      if (sinceDate != null && e.timestamp.isBefore(sinceDate)) return false;
      return true;
    }).toList();
  }

  @override
  State<SupplierAuditExportSheet> createState() => _SupplierAuditExportSheetState();
}

class _SupplierAuditExportSheetState extends State<SupplierAuditExportSheet> {
  String _selectedSupplierId = 'ALL';
  String _selectedEventType = 'ALL';
  bool _todayOnly = false;

  @override
  Widget build(BuildContext context) {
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
                const Text(
                  'SUPPLIER SECURITY & ORDER AUDIT LOG',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TmgColors.primaryNavy),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                          isExpanded: true,
                    initialValue: _selectedSupplierId,
                    decoration: const InputDecoration(labelText: 'Supplier', border: OutlineInputBorder(), isDense: true),
                    items: [
                      const DropdownMenuItem(value: 'ALL', child: Text('All Suppliers')),
                      ...widget.store.suppliers.map(
                        (s) => DropdownMenuItem(value: s.id, child: Text('${s.name} (${s.supplierCode})')),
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
                    decoration: const InputDecoration(labelText: 'Event Type', border: OutlineInputBorder(), isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All Events')),
                      DropdownMenuItem(value: 'LOGIN', child: Text('Login')),
                      DropdownMenuItem(value: 'PIN_CHANGED', child: Text('PIN Changed')),
                      DropdownMenuItem(value: 'STATUS_CHANGE', child: Text('Status Change')),
                      DropdownMenuItem(value: 'GPS_SHARED', child: Text('GPS Shared')),
                      DropdownMenuItem(value: 'ORDER_CONFIRMED', child: Text('Order Confirmed')),
                      DropdownMenuItem(value: 'UNAUTHORIZED', child: Text('Unauthorized Block')),
                      DropdownMenuItem(value: 'LOGOUT', child: Text('Logout')),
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
                  label: const Text('Today Only'),
                  onSelected: (v) => setState(() => _todayOnly = v),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
                  onPressed: () async {
                    final csv = SupplierAuditExportSheet.buildCsv(
                      entries: widget.store.supplierAuditLogs,
                      supplierIdFilter: _selectedSupplierId,
                      eventTypeFilter: _selectedEventType,
                      sinceDate: since,
                    );
                    await SharePlus.instance.share(
                      ShareParams(text: csv, subject: 'TMG Supplier Audit Log (${filtered.length} events)'),
                    );
                  },
                  icon: const Icon(Icons.download, size: 16),
                  label: Text('Export CSV (${filtered.length})'),
                ),
              ],
            ),
            const Divider(),
            SizedBox(
              height: 280,
              child: filtered.isEmpty
                  ? const Center(child: Text('No audit entries match current filters.'))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final e = filtered[idx];
                        return ListTile(
                          dense: true,
                          title: Text('${e.eventType} \u2022 ${e.supplierName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                          subtitle: Text('${e.details}\n${DateFormat('dd MMM HH:mm:ss').format(e.timestamp)} \u2022 Device: ${e.deviceId}'),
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
