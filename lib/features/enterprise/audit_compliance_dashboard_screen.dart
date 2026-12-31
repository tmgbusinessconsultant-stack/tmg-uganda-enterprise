// F1 family: docs/families/F1.md
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tmg_components.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/security/audit_compliance_engine.dart';
import '../../services/security/audit_log_service.dart';
import '../../widgets/tmg_messenger.dart';
import '../ai_center/domain/document_permissions.dart';

class AuditComplianceDashboardScreen extends StatefulWidget {
  final TmgStore store;

  const AuditComplianceDashboardScreen({super.key, required this.store});

  @override
  State<AuditComplianceDashboardScreen> createState() =>
      _AuditComplianceDashboardScreenState();
}

class _AuditComplianceDashboardScreenState
    extends State<AuditComplianceDashboardScreen> {
  static const int _pageSize = 25;

  String _searchQuery = '';
  String _roleFilter = 'ALL';
  AuditModuleFilter _moduleFilter = AuditModuleFilter.all;
  AuditDateWindow _dateWindow = AuditDateWindow.allTime;
  int _currentPage = 0;

  late Future<List> _entriesFuture = AuditLogService.all(
    businessId: widget.store.activeBusiness.id,
  );

  void _reload() {
    setState(() {
      _currentPage = 0;
      _entriesFuture = AuditLogService.all(
        businessId: widget.store.activeBusiness.id,
      );
    });
  }

  void _resetFilters() {
    setState(() {
      _searchQuery = '';
      _roleFilter = 'ALL';
      _moduleFilter = AuditModuleFilter.all;
      _dateWindow = AuditDateWindow.allTime;
      _currentPage = 0;
    });
  }

  bool get _hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _roleFilter != 'ALL' ||
      _moduleFilter != AuditModuleFilter.all ||
      _dateWindow != AuditDateWindow.allTime;

  /// TMG-058: Event Detail Presentation Dialog
  void _showEventDetailDialog(AuditLogEntry entry, String businessId) {
    final module = AuditComplianceEngine.classifyModule(entry);
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(entry.action),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: TmgSpacing.sm,
                children: [
                  TmgStatusBadge(label: module.label, tone: TmgBadgeTone.info),
                  TmgStatusBadge(
                    label: entry.actorRole,
                    tone: TmgBadgeTone.neutral,
                  ),
                ],
              ),
              const Divider(height: TmgSpacing.md),
              _detailRow('Actor', '${entry.actorName} (${entry.actorRole})'),
              _detailRow('Business Scope', businessId),
              _detailRow(
                'Local Timestamp',
                DateFormat('dd MMM yyyy, HH:mm:ss').format(entry.timestamp),
              ),
              _detailRow(
                'UTC Timestamp',
                '${DateFormat('yyyy-MM-dd HH:mm:ss').format(entry.timestamp.toUtc())} UTC',
              ),
              const SizedBox(height: TmgSpacing.sm),
              const Text('EVENT DETAILS', style: TmgType.kpiLabel),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(TmgSpacing.smd),
                decoration: BoxDecoration(
                  color: TmgColors.background,
                  borderRadius: BorderRadius.circular(TmgRadius.sm),
                  border: Border.all(color: TmgColors.border),
                ),
                child: Text(entry.details, style: TmgType.bodySm),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: TmgType.caption),
          ),
          Expanded(child: Text(value, style: TmgType.label)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final actor = TmgUserContext.fromStore(widget.store);
    // TMG-059: Enforce export authorization
    final canExport =
        actor.hasPermission(DocumentPermission.exportDocuments) &&
        const {'ADMIN', 'BOSS', 'OWNER', 'MANAGER'}
            .contains(actor.roleCode.trim().toUpperCase());

    return Scaffold(
      backgroundColor: TmgColors.background,
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Audit & Compliance Center',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
          // TMG-056: Explicit Error & Retry Handling
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(TmgSpacing.md),
              child: TmgErrorState(
                message: 'Failed to load compliance audit trail.',
                onRetry: _reload,
              ),
            );
          }
          if (!snapshot.hasData) {
            return const TmgLoadingState(
              message: 'Loading immutable compliance audit trail...',
            );
          }

          final allEntries = List<AuditLogEntry>.from(snapshot.data!);
          final filtered = AuditComplianceEngine.filterEntries(
            allEntries,
            AuditFilterCriteria(
              searchQuery: _searchQuery,
              roleFilter: _roleFilter,
              moduleFilter: _moduleFilter,
              dateWindow: _dateWindow,
            ),
          );
          final metrics = AuditComplianceEngine.computeMetrics(filtered);

          // TMG-060: Large-dataset pagination
          final totalPages = filtered.isEmpty
              ? 1
              : (filtered.length / _pageSize).ceil();
          final safePage = _currentPage.clamp(0, totalPages - 1);
          final startIdx = safePage * _pageSize;
          final endIdx = (startIdx + _pageSize).clamp(0, filtered.length);
          final pageEntries = filtered.isEmpty
              ? const <AuditLogEntry>[]
              : filtered.sublist(startIdx, endIdx);

          return ListView(
            padding: const EdgeInsets.all(TmgSpacing.md),
            children: [
              TmgEnterprisePageHeader(
                title: biz.businessName,
                subtitle:
                    'Immutable Audit Trail • Actor: ${actor.userName} (${actor.roleCode})',
                contextChips: [
                  TmgStatusBadge(
                    label: 'Compliance: ${metrics.complianceScore}/100',
                    tone: metrics.complianceScore >= 80
                        ? TmgBadgeTone.positive
                        : TmgBadgeTone.warning,
                  ),
                  if (!canExport)
                    const TmgStatusBadge(
                      label: 'Export Restricted',
                      tone: TmgBadgeTone.negative,
                    ),
                ],
                actions: [
                  OutlinedButton.icon(
                    key: const Key('export_audit_csv_btn'),
                    onPressed: canExport
                        ? () async {
                            final csv = AuditComplianceEngine.buildAuditCsv(
                              filtered,
                            );
                            await AuditLogService.record(
                              businessId: biz.id,
                              actorName: actor.userName,
                              actorRole: actor.roleCode,
                              action: 'AUDIT_EXPORT_CSV',
                              details:
                                  'Exported ${filtered.length} audit events to CSV',
                            );
                            await SharePlus.instance.share(
                              ShareParams(text: csv),
                            );
                          }
                        : null,
                    icon: const Icon(Icons.table_chart, size: 16),
                    label: const Text('Export CSV'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('export_audit_json_btn'),
                    onPressed: canExport
                        ? () async {
                            final jsonStr =
                                AuditComplianceEngine.buildAuditJson(
                                  business: biz,
                                  entries: filtered,
                                );
                            await AuditLogService.record(
                              businessId: biz.id,
                              actorName: actor.userName,
                              actorRole: actor.roleCode,
                              action: 'AUDIT_EXPORT_JSON',
                              details:
                                  'Exported ${filtered.length} audit events to JSON',
                            );
                            await SharePlus.instance.share(
                              ShareParams(text: jsonStr),
                            );
                          }
                        : null,
                    icon: const Icon(Icons.code, size: 16),
                    label: const Text('Export JSON'),
                  ),
                  FilledButton.icon(
                    key: const Key('export_audit_pdf_btn'),
                    style: FilledButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: TmgColors.onBrand,
                    ),
                    onPressed: canExport
                        ? () async {
                            await AuditLogService.record(
                              businessId: biz.id,
                              actorName: actor.userName,
                              actorRole: actor.roleCode,
                              action: 'AUDIT_EXPORT_PDF',
                              details:
                                  'Exported ${filtered.length} audit events to PDF',
                            );
                            await AuditComplianceEngine.exportAuditPdf(
                              business: biz,
                              entries: filtered,
                            );
                            if (context.mounted) {
                              TmgMessenger.info(
                                context,
                                'Audit PDF report generated.',
                              );
                            }
                          }
                        : null,
                    icon: const Icon(Icons.picture_as_pdf, size: 16),
                    label: const Text('Export Audit PDF'),
                  ),
                ],
              ),
              const SizedBox(height: TmgSpacing.smd),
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
                              color: TmgColors.onBrandMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: TmgColors.statusGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${metrics.complianceScore}/100',
                              style: const TextStyle(
                                color: TmgColors.onBrand,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Approvals: ${metrics.approvalsGranted} • Rejected: ${metrics.rejectedActions} • Backups: ${metrics.backupEvents} • Restores: ${metrics.restoreEvents} • Syncs: ${metrics.syncEvents}',
                        style: const TextStyle(
                          color: TmgColors.onBrand,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: TmgSpacing.smd),

              // TMG-057: Consolidated Search & Filters
              TmgSearchFilterToolbar(
                searchHint: 'Search actor, action, PO, backup, approval...',
                searchQuery: _searchQuery,
                onSearchChanged: (v) => setState(() {
                  _searchQuery = v;
                  _currentPage = 0;
                }),
                trailing: _hasActiveFilters
                    ? TextButton.icon(
                        key: const Key('clear_audit_filters_btn'),
                        onPressed: _resetFilters,
                        icon: const Icon(Icons.filter_alt_off, size: 16),
                        label: const Text('Clear Filters'),
                      )
                    : null,
                filterChips: [
                  for (final r in const [
                    'ALL',
                    'BOSS',
                    'MANAGER',
                    'SUPERVISOR',
                    'WORKER',
                    'SYSTEM',
                  ])
                    ChoiceChip(
                      label: Text(
                        'Role: $r',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _roleFilter == r,
                      onSelected: (_) => setState(() {
                        _roleFilter = r;
                        _currentPage = 0;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ...AuditModuleFilter.values.map(
                      (m) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            m.label,
                            style: const TextStyle(fontSize: 11),
                          ),
                          selected: _moduleFilter == m,
                          onSelected: (_) => setState(() {
                            _moduleFilter = m;
                            _currentPage = 0;
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ...AuditDateWindow.values.map(
                      (w) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            w.label,
                            style: const TextStyle(fontSize: 11),
                          ),
                          selected: _dateWindow == w,
                          onSelected: (_) => setState(() {
                            _dateWindow = w;
                            _currentPage = 0;
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: TmgSpacing.smd),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'MATCHING AUDIT EVENTS (${filtered.length})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  if (filtered.length > _pageSize)
                    Text(
                      'Showing ${startIdx + 1}-$endIdx of ${filtered.length}',
                      style: TmgType.caption,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (filtered.isEmpty)
                TmgEmptyState(
                  message: 'No audit events match the active filter criteria.',
                  actionLabel: _hasActiveFilters ? 'Reset Filters' : null,
                  onAction: _hasActiveFilters ? _resetFilters : null,
                )
              else ...[
                ...pageEntries.map(
                  (e) => Padding(
                    padding: const EdgeInsets.only(bottom: TmgSpacing.xs),
                    child: TmgRecordCard(
                      title: '${e.action} • ${e.actorName} (${e.actorRole})',
                      subtitle:
                          '${AuditComplianceEngine.classifyModule(e).label} • ${DateFormat('dd MMM yyyy, HH:mm').format(e.timestamp)}\n${e.details}',
                      badge: TmgStatusBadge(
                        label: e.actorRole,
                        tone: TmgBadgeTone.neutral,
                      ),
                      onTap: () => _showEventDetailDialog(e, biz.id),
                    ),
                  ),
                ),
                if (totalPages > 1) ...[
                  const SizedBox(height: TmgSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('audit_prev_page_btn'),
                        onPressed: safePage > 0
                            ? () => setState(() => _currentPage = safePage - 1)
                            : null,
                        icon: const Icon(Icons.chevron_left, size: 16),
                        label: const Text('Previous'),
                      ),
                      const SizedBox(width: TmgSpacing.sm),
                      Text(
                        'Page ${safePage + 1} of $totalPages',
                        style: TmgType.label,
                      ),
                      const SizedBox(width: TmgSpacing.sm),
                      OutlinedButton.icon(
                        key: const Key('audit_next_page_btn'),
                        onPressed: safePage < totalPages - 1
                            ? () => setState(() => _currentPage = safePage + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right, size: 16),
                        label: const Text('Next'),
                      ),
                    ],
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}


