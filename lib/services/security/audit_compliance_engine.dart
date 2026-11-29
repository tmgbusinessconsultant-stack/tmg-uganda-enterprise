import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../models/business_model.dart';
import 'audit_log_service.dart';

enum AuditDateWindow {
  allTime('All Time'),
  today('Today'),
  last7Days('Last 7 Days'),
  last30Days('Last 30 Days');

  final String label;
  const AuditDateWindow(this.label);
}

enum AuditModuleFilter {
  all('All Modules'),
  procurement('Procurement'),
  assets('Assets & Maintenance'),
  crm('CRM Pipeline'),
  approvals('Approvals & Governance'),
  backup('Backup & Restore'),
  sync('Cloud Sync'),
  pos('POS & Inventory');

  final String label;
  const AuditModuleFilter(this.label);
}

class AuditFilterCriteria {
  final String searchQuery;
  final String roleFilter;
  final AuditModuleFilter moduleFilter;
  final AuditDateWindow dateWindow;

  const AuditFilterCriteria({
    this.searchQuery = '',
    this.roleFilter = 'ALL',
    this.moduleFilter = AuditModuleFilter.all,
    this.dateWindow = AuditDateWindow.allTime,
  });
}

class ComplianceMetricsSummary {
  final int complianceScore;
  final int totalEvents;
  final int approvalsGranted;
  final int rejectedActions;
  final int backupEvents;
  final int restoreEvents;
  final int syncEvents;
  final int securityAlerts;

  const ComplianceMetricsSummary({
    required this.complianceScore,
    required this.totalEvents,
    required this.approvalsGranted,
    required this.rejectedActions,
    required this.backupEvents,
    required this.restoreEvents,
    required this.syncEvents,
    required this.securityAlerts,
  });
}

class AuditComplianceEngine {
  static AuditModuleFilter classifyModule(AuditLogEntry e) {
    final a = e.action.toUpperCase();
    if (a.contains('PROCUREMENT') || a.contains('PURCHASE')) {
      return AuditModuleFilter.procurement;
    }
    if (a.contains('ASSET') || a.contains('MAINTENANCE')) {
      return AuditModuleFilter.assets;
    }
    if (a.contains('CRM') || a.contains('LEAD')) {
      return AuditModuleFilter.crm;
    }
    if (a.contains('GOVERNANCE') || a.contains('APPROV')) {
      return AuditModuleFilter.approvals;
    }
    if (a.contains('BACKUP') || a.contains('RESTORE')) {
      return AuditModuleFilter.backup;
    }
    if (a.contains('SYNC')) {
      return AuditModuleFilter.sync;
    }
    return AuditModuleFilter.pos;
  }

  static List<AuditLogEntry> filterEntries(
    List<AuditLogEntry> entries,
    AuditFilterCriteria criteria,
  ) {
    final now = DateTime.now();
    final q = criteria.searchQuery.trim().toLowerCase();

    return entries.where((e) {
      if (criteria.roleFilter != 'ALL' &&
          e.actorRole.toUpperCase() != criteria.roleFilter.toUpperCase()) {
        return false;
      }
      if (criteria.moduleFilter != AuditModuleFilter.all &&
          classifyModule(e) != criteria.moduleFilter) {
        return false;
      }
      if (criteria.dateWindow == AuditDateWindow.today) {
        if (e.timestamp.year != now.year ||
            e.timestamp.month != now.month ||
            e.timestamp.day != now.day) {
          return false;
        }
      } else if (criteria.dateWindow == AuditDateWindow.last7Days) {
        if (now.difference(e.timestamp).inDays > 7) return false;
      } else if (criteria.dateWindow == AuditDateWindow.last30Days) {
        if (now.difference(e.timestamp).inDays > 30) return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${e.actorName} ${e.actorRole} ${e.action} ${e.details}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  static ComplianceMetricsSummary computeMetrics(List<AuditLogEntry> entries) {
    int approvals = 0;
    int rejected = 0;
    int backups = 0;
    int restores = 0;
    int syncs = 0;
    int alerts = 0;

    for (final e in entries) {
      final a = e.action.toUpperCase();
      if (a == 'GOVERNANCE_APPROVED') approvals++;
      if (a == 'GOVERNANCE_REJECTED') rejected++;
      if (a == AuditEvents.backupCreated) backups++;
      if (a == AuditEvents.backupRestoreCompleted) restores++;
      if (a.contains('SYNC')) syncs++;
      if (a == AuditEvents.pinFailed ||
          a == AuditEvents.pinLocked ||
          a == AuditEvents.saleVoided ||
          a == AuditEvents.backupRestoreFailed) {
        alerts++;
      }
    }

    int score = 70;
    if (entries.isNotEmpty) score += 10;
    if (backups > 0) score += 10;
    if (syncs > 0 || approvals > 0) score += 10;
    score -= (alerts * 4).clamp(0, 20);

    return ComplianceMetricsSummary(
      complianceScore: score.clamp(0, 100),
      totalEvents: entries.length,
      approvalsGranted: approvals,
      rejectedActions: rejected,
      backupEvents: backups,
      restoreEvents: restores,
      syncEvents: syncs,
      securityAlerts: alerts,
    );
  }

  static String _csvEscape(String value) {
    final clean = value.replaceAll('"', '""');
    return '"$clean"';
  }

  static String buildAuditCsv(List<AuditLogEntry> entries) {
    final buf = StringBuffer();
    buf.writeln('Timestamp,Actor,Role,Module,Action,Details');
    final fmt = DateFormat('yyyy-MM-dd HH:mm:ss');
    for (final e in entries) {
      buf.writeln([
        _csvEscape(fmt.format(e.timestamp)),
        _csvEscape(e.actorName),
        _csvEscape(e.actorRole),
        _csvEscape(classifyModule(e).label),
        _csvEscape(e.action),
        _csvEscape(e.details),
      ].join(','));
    }
    return buf.toString();
  }

  static String buildAuditJson({
    required BusinessModel business,
    required List<AuditLogEntry> entries,
  }) {
    final metrics = computeMetrics(entries);
    return const JsonEncoder.withIndent('  ').convert({
      'exportedAt': DateTime.now().toIso8601String(),
      'businessId': business.id,
      'businessName': business.bossName,
      'complianceScore': metrics.complianceScore,
      'summary': {
        'totalEvents': metrics.totalEvents,
        'approvalsGranted': metrics.approvalsGranted,
        'rejectedActions': metrics.rejectedActions,
        'backupEvents': metrics.backupEvents,
        'restoreEvents': metrics.restoreEvents,
        'syncEvents': metrics.syncEvents,
        'securityAlerts': metrics.securityAlerts,
      },
      'entries': entries
          .map((e) => {
                ...e.toJson(),
                'module': classifyModule(e).label,
              })
          .toList(),
    });
  }

  static Future<void> exportAuditPdf({
    required BusinessModel business,
    required List<AuditLogEntry> entries,
  }) async {
    pw.Font? regularFont;
    pw.Font? boldFont;
    try {
      final regData = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
      regularFont = pw.Font.ttf(regData);
      boldFont = pw.Font.ttf(boldData);
    } catch (_) {}

    final doc = pw.Document(
      theme: (regularFont != null && boldFont != null)
          ? pw.ThemeData.withFont(base: regularFont, bold: boldFont)
          : null,
    );

    final metrics = computeMetrics(entries);
    final fmt = DateFormat('dd MMM yyyy HH:mm');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Text(
            'TMG EXECUTIVE AUDIT & COMPLIANCE REPORT',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Business: ${business.bossName} • Generated: ${fmt.format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'Compliance Score: ${metrics.complianceScore}/100 | Events: ${metrics.totalEvents} | Approvals: ${metrics.approvalsGranted} | Backups: ${metrics.backupEvents} | Syncs: ${metrics.syncEvents}',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.Divider(),
          ...entries.take(80).map(
                (e) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 5),
                  child: pw.Text(
                    '[${fmt.format(e.timestamp)}] ${e.actorName} (${e.actorRole}) [${classifyModule(e).label}] ${e.action}: ${e.details}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ),
              ),
        ],
      ),
    );

    await Printing.sharePdf(
      bytes: await doc.save(),
      filename: 'TMG_Audit_Compliance_${business.id}.pdf',
    );
  }
}
