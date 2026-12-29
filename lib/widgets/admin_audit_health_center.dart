import '../services/customers/customer_service_hub_engine.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme/app_theme.dart';
import '../models/business_model.dart';
import '../services/enterprise/enterprise_p2_engine.dart';
import '../services/monitoring/app_telemetry_service.dart';
import '../services/offline/tmg_store.dart';

import 'package:http/http.dart' as http;

import '../services/analytics/tmg_ai_gateway_client.dart';
import '../services/security/integrity_validator.dart';
import '../services/security/audit_log_service.dart';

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
  List<AuditLogEntry> _logs = [];
  bool _loading = true;
  bool _auditingAi = false;
  String? _aiAuditReport;
  DateTime? _lastAiAuditAt;

  Future<void> _runAiSystemAudit() async {
    if (_auditingAi) return;
    setState(() => _auditingAi = true);
    try {
      final integrity = IntegrityValidator.validate(
        businesses: widget.store.businesses,
        suppliers: widget.store.suppliers,
        orders: widget.store.supplierOrders,
        waterCustomers: widget.store.allWaterCustomers,
      );
      final events = AppTelemetryService.recentEvents;
      final clientDiag = <String, dynamic>{
        'appHealthy': integrity.isClean,
        'schemaVersion': 1,
        'integrityIssuesCount': integrity.issues.length,
        'crashFreeUsersPercent': AppTelemetryService.crashFreeUsersPercent,
        'fatalEventsCount': events.where((e) => e.level == 'FATAL').length,
        'errorEventsCount': events.where((e) => e.level == 'ERROR').length,
        'recentErrors': events
            .where((e) => e.level == 'FATAL' || e.level == 'ERROR')
            .take(8)
            .map((e) => '${e.level}: ${e.message}')
            .toList(),
        'aiGatewayOnline': TmgAiGatewayClient.isGatewayOnline,
        'totalBusinesses': widget.store.businesses.length,
      };
      final token = await TmgAiGatewayClient.resolveFirebaseIdToken();
      final res = await http
          .post(
            Uri.parse(
              'https://tmg-render-backend.onrender.com/api/admin/ai-system-audit',
            ),
            headers: {
              'Content-Type': 'application/json',
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'clientDiagnostics': clientDiag}),
          )
          .timeout(const Duration(seconds: 60));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _auditingAi = false;
        _lastAiAuditAt = DateTime.now();
        _aiAuditReport = res.statusCode == 200
            ? (data['aiReport'] ?? 'Audit completed.').toString()
            : 'Audit HTTP ${res.statusCode}: ${(data['error'] ?? 'Unable to complete audit').toString()}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _auditingAi = false;
        _aiAuditReport = 'AI System Audit connection error: $e';
      });
    }
  }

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
    final jsonStr = await AppTelemetryService.traceAsync(
      'report_export',
      () => AuditLogService.exportLogsJson(),
    );
    final bytes = Uint8List.fromList(utf8.encode(jsonStr));
    final fileName =
        'TMG_ADMIN_AUDIT_${DateTime.now().millisecondsSinceEpoch}.json';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, mimeType: 'application/json', name: fileName),
        ],
        subject: 'TMG Enterprise Admin Audit & Crashlytics Report',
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
      (sum, b) =>
          sum + b.branches.fold<int>(0, (s, br) => s + br.workers.length),
    );
    final telemetryEvents = AppTelemetryService.recentEvents;
    final fatalCount = telemetryEvents.where((e) => e.level == 'FATAL').length;
    final traces = AppTelemetryService.traces.values.toList();
    final sessions = EnterpriseP2Engine.activeSessions;
    final gross = EnterpriseP2Engine.marketplaceRevenueLedger.fold<double>(
      0.0,
      (s, r) => s + r.grossAmountUsd,
    );
    final devShare = EnterpriseP2Engine.marketplaceRevenueLedger.fold<double>(
      0.0,
      (s, r) => s + r.developerShareUsd,
    );
    final tmgShare = EnterpriseP2Engine.totalTmgMarketplaceCommissionUsd;
    final filteredLogs = _logs.where((l) {
      if (_roleFilter != 'ALL' && l.actorRole.toUpperCase() != _roleFilter) {
        return false;
      }
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return l.actorName.toLowerCase().contains(q) ||
          l.action.toLowerCase().contains(q) ||
          l.details.toLowerCase().contains(q);
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.store.currentUserRole == 'ADMIN')
          Card(
            color: const Color(0xFF0F172A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: TmgColors.accentGold, width: 1.2),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        color: TmgColors.accentGold,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'SUPER ADMIN AI SYSTEM AUDITOR (RUNTIME HEALTH SCAN)',
                          style: TextStyle(
                            color: TmgColors.accentGold,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _auditingAi ? null : _runAiSystemAudit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.accentGold,
                          foregroundColor: TmgColors.primaryNavy,
                        ),
                        icon: _auditingAi
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.radar, size: 16),
                        label: Text(
                          _auditingAi
                              ? 'Scanning App...'
                              : 'Run AI System Health Scan',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Scans runtime database integrity, Crashlytics errors, Render backend health, Pesapal/PayPal gateways, and AI latency.',
                    style: TextStyle(
                      color: TmgColors.onBrandMuted,
                      fontSize: 12,
                    ),
                  ),
                  if (_aiAuditReport != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: TmgColors.textMuted,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: TmgColors.onBrand54),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_lastAiAuditAt != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                'Last Scan: ${DateFormat('yyyy-MM-dd HH:mm:ss').format(_lastAiAuditAt!)}',
                                style: const TextStyle(
                                  color: TmgColors.positive,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          SelectableText(
                            _aiAuditReport!,
                            style: const TextStyle(
                              color: TmgColors.onBrand,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        Card(
          color: TmgColors.primaryNavy,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.monitor_heart,
                      color: TmgColors.accentGold,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ADMIN CRASHLYTICS, PERFORMANCE & OBSERVABILITY',
                        style: TextStyle(
                          color: TmgColors.accentGold,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _metricChip(
                      'Crash-Free Users',
                      '${AppTelemetryService.crashFreeUsersPercent.toStringAsFixed(1)}%',
                      TmgColors.positive,
                    ),
                    _metricChip(
                      'Crash-Free Sessions',
                      '${AppTelemetryService.crashFreeSessionsPercent.toStringAsFixed(1)}%',
                      TmgColors.positive,
                    ),
                    _metricChip(
                      'Avg Startup',
                      '${AppTelemetryService.avgStartupMs} ms',
                      TmgColors.info,
                    ),
                    _metricChip(
                      'Failed Syncs',
                      '${AppTelemetryService.failedSyncOps}',
                      AppTelemetryService.failedSyncOps == 0
                          ? TmgColors.positive
                          : TmgColors.warning,
                    ),
                    _metricChip(
                      'Failed Exports',
                      '${AppTelemetryService.failedDocumentExports}',
                      AppTelemetryService.failedDocumentExports == 0
                          ? TmgColors.positive
                          : TmgColors.warning,
                    ),
                    _metricChip(
                      'Fatal Crashes',
                      '$fatalCount',
                      fatalCount == 0 ? TmgColors.positive : TmgColors.negative,
                    ),
                    _metricChip(
                      'Fleet (Biz/Branch/Staff)',
                      '${widget.store.businesses.length}/$totalBranches/$totalWorkers',
                      TmgColors.executiveGold,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'CUSTOM PERFORMANCE TRACES (AVG LATENCY)',
                  style: TextStyle(
                    color: TmgColors.onBrandMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: traces
                      .map(
                        (t) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: TmgColors.onBrand.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${t.name}: ${t.avgMs.toStringAsFixed(0)}ms (${t.count}x)',
                            style: const TextStyle(
                              color: TmgColors.onBrand,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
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
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.admin_panel_settings,
                      color: TmgColors.primaryNavy,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'PLATFORM SECURITY POLICIES & ACTIVE SESSIONS',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Enforce Global MFA for Admin & Boss Roles',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  value: EnterpriseP2Engine.enforceGlobalMfa,
                  onChanged: (v) async {
                    EnterpriseP2Engine.updateGlobalSecurityPolicy(
                      mfaRequired: v,
                    );
                    await _reload();
                  },
                ),
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Require Registered / Trusted Device Fingerprints',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  value: EnterpriseP2Engine.requireTrustedDevice,
                  onChanged: (v) async {
                    EnterpriseP2Engine.updateGlobalSecurityPolicy(
                      trustedDeviceOnly: v,
                    );
                    await _reload();
                  },
                ),
                Row(
                  children: [
                    const Text(
                      'Session Timeout Policy:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 10),
                    DropdownButton<int>(
                      value: EnterpriseP2Engine.sessionTimeoutMinutes,
                      items: const [
                        DropdownMenuItem(value: 15, child: Text('15 mins')),
                        DropdownMenuItem(value: 30, child: Text('30 mins')),
                        DropdownMenuItem(value: 60, child: Text('60 mins')),
                      ],
                      onChanged: (mins) async {
                        if (mins == null) return;
                        EnterpriseP2Engine.updateGlobalSecurityPolicy(
                          timeoutMinutes: mins,
                        );
                        await _reload();
                      },
                    ),
                    const Spacer(),
                    Text(
                      '${sessions.length} Active Sessions',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.statusGreen,
                      ),
                    ),
                  ],
                ),
                const Divider(),
                ...sessions.map(
                  (s) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      s.trustedDevice
                          ? Icons.verified_user
                          : Icons.device_unknown,
                      color: s.trustedDevice
                          ? TmgColors.statusGreen
                          : TmgColors.warning,
                      size: 20,
                    ),
                    title: Text(
                      '${s.userName} (${s.role})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      s.deviceLabel,
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: s.role == 'TMG_ADMIN'
                        ? const Chip(
                            label: Text(
                              'Current',
                              style: TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                          )
                        : TextButton(
                            onPressed: () async {
                              EnterpriseP2Engine.revokeSession(s.sessionId);
                              await _reload();
                            },
                            child: const Text(
                              'Revoke',
                              style: TextStyle(
                                color: TmgColors.statusRed,
                                fontSize: 11,
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_user,
                      color: TmgColors.primaryNavy,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'APP MARKETPLACE GOVERNANCE & DEVELOPER ECOSYSTEM',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                    Text(
                      'Commission: ${EnterpriseP2Engine.platformCommissionPercent.toStringAsFixed(0)}%',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Total Sales: \$${gross.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Developer Share (80%): \$${devShare.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: TmgColors.info,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'TMG Share (20%): \$${tmgShare.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: TmgColors.statusGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Approved Apps: ${EnterpriseP2Engine.approvedMarketplaceApps.length}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
                const Divider(),
                const Text(
                  'DEVELOPER ACCOUNTS (APPROVE / SUSPEND)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.textSecondary,
                  ),
                ),
                ...EnterpriseP2Engine.developers.map(
                  (dev) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${dev.companyName} (${dev.country})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    subtitle: Text(
                      'Status: ${dev.status} • Payout Queue: \$${dev.totalEarningsUsd.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        EnterpriseP2Engine.setDeveloperStatus(
                          developerId: dev.developerId,
                          status: dev.status == 'SUSPENDED'
                              ? 'APPROVED'
                              : 'SUSPENDED',
                        );
                        await _reload();
                      },
                      child: Text(
                        dev.status == 'SUSPENDED' ? 'Restore' : 'Ban / Suspend',
                        style: TextStyle(
                          color: dev.status == 'SUSPENDED'
                              ? TmgColors.statusGreen
                              : TmgColors.statusRed,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ),
                if (EnterpriseP2Engine
                    .pendingReviewMarketplaceApps
                    .isNotEmpty) ...[
                  const Divider(),
                  const Text(
                    'APP CERTIFICATION & SECURITY REVIEW QUEUE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  ...EnterpriseP2Engine.pendingReviewMarketplaceApps.map(
                    (pendingApp) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${pendingApp.name} by ${pendingApp.developerName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        'Scopes: ${pendingApp.requestedPermissions.join(', ')}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () async {
                              EnterpriseP2Engine.reviewMarketplaceApp(
                                appId: pendingApp.appId,
                                approve: true,
                              );
                              await _reload();
                            },
                            child: const Text(
                              'Approve App',
                              style: TextStyle(
                                color: TmgColors.statusGreen,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              EnterpriseP2Engine.reviewMarketplaceApp(
                                appId: pendingApp.appId,
                                approve: false,
                              );
                              await _reload();
                            },
                            child: const Text(
                              'Reject App',
                              style: TextStyle(
                                color: TmgColors.statusRed,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.gavel,
                      color: TmgColors.primaryNavy,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'MARKETPLACE OPERATIONS: FRAUD SCAN, MODERATION & DISPUTES',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: const Size(0, 28),
                      ),
                      onPressed: () async {
                        EnterpriseP2Engine.runAutomatedMarketplaceFraudScan();
                        await _reload();
                      },
                      icon: const Icon(Icons.security, size: 14),
                      label: const Text(
                        'Run Fraud Scan',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Builder(
                  builder: (_) {
                    final ops =
                        EnterpriseP2Engine.marketplaceOperationsAnalytics();
                    final topApps =
                        ops['topApps'] as List<MarketplaceAppListing>;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            Text(
                              'Total Apps: ${ops['totalApps']}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Total Devs: ${ops['totalDevelopers']}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            Text(
                              'Flagged: ${ops['flaggedApps']}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: TmgColors.statusRed,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Open Disputes: ${ops['openDisputes']}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: TmgColors.warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        if (topApps.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Top Apps: ${topApps.map((a) => '${a.name} (${a.installCount} installs)').join(' • ')}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: TmgColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
                const Divider(),
                const Text(
                  'SELLER KYC VERIFICATION & TRUST GOVERNANCE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.primaryNavy,
                  ),
                ),
                const SizedBox(height: 6),
                ...widget.store.businesses.map((b) {
                  final label = b.businessName.trim().isNotEmpty
                      ? b.businessName.trim()
                      : b.bossName;
                  final status = b.verificationStatus;
                  final badgeColor = status == SellerVerificationStatus.verified
                      ? TmgColors.positive
                      : (status == SellerVerificationStatus.suspended ||
                                status == SellerVerificationStatus.rejected
                            ? TmgColors.statusRed
                            : TmgColors.warning);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: TmgColors.bgLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: TmgColors.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '$label (${b.id})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                status.name.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if ((b.verificationReference ?? '').isNotEmpty ||
                            (b.verifiedBy ?? '').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Ref: ${b.verificationReference ?? 'N/A'} • Reviewer: ${b.verifiedBy ?? 'Pending'}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: TmgColors.textSecondary,
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                minimumSize: const Size(0, 26),
                              ),
                              onPressed: () {
                                widget.store.updateSellerVerificationStatus(
                                  businessId: b.id,
                                  status: SellerVerificationStatus.verified,
                                  verifiedBy:
                                      widget.store.activeBusiness.bossName,
                                  verificationReference:
                                      'KYC-VERIFIED-${b.id.toUpperCase()}',
                                );
                                setState(() {});
                              },
                              child: const Text(
                                'Verify',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.positive,
                                ),
                              ),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                minimumSize: const Size(0, 26),
                              ),
                              onPressed: () {
                                widget.store.updateSellerVerificationStatus(
                                  businessId: b.id,
                                  status: SellerVerificationStatus.suspended,
                                  verifiedBy:
                                      widget.store.activeBusiness.bossName,
                                  verificationReference:
                                      'KYC-SUSPENDED-${b.id.toUpperCase()}',
                                );
                                setState(() {});
                              },
                              child: const Text(
                                'Suspend',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.warning,
                                ),
                              ),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                minimumSize: const Size(0, 26),
                              ),
                              onPressed: () {
                                widget.store.updateSellerVerificationStatus(
                                  businessId: b.id,
                                  status: SellerVerificationStatus.rejected,
                                  verifiedBy:
                                      widget.store.activeBusiness.bossName,
                                  verificationReference:
                                      'KYC-REJECTED-${b.id.toUpperCase()}',
                                );
                                setState(() {});
                              },
                              child: const Text(
                                'Reject',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.statusRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(),
                const Text(
                  'MARKETPLACE LISTING MODERATION QUEUE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.primaryNavy,
                  ),
                ),
                const SizedBox(height: 6),
                ...widget.store.allCatalogItems
                    .where((i) => i.isPublishedToMarketplace)
                    .take(6)
                    .map((item) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: TmgColors.bgLight,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: TmgColors.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${item.name} (${item.category})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    'Tenant: ${item.businessId} | Price: ${widget.store.formatMoney(item.sellingPriceUGX)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: TmgColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                await AuditLogService.record(
                                  actorRole: 'ADMIN',
                                  actorName:
                                      widget.store.activeBusiness.bossName,
                                  businessId: item.businessId,
                                  action: AuditEvents.listingApproved,
                                  details:
                                      'Approved marketplace listing "${item.name}" (${item.id})',
                                );
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Approved "${item.name}" for public marketplace',
                                    ),
                                  ),
                                );
                              },
                              child: const Text(
                                'Approve',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.positive,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                widget.store.toggleProductMarketplace(
                                  itemId: item.id,
                                  publish: false,
                                );
                                await AuditLogService.record(
                                  actorRole: 'ADMIN',
                                  actorName:
                                      widget.store.activeBusiness.bossName,
                                  businessId: item.businessId,
                                  action: AuditEvents.listingSuspended,
                                  details:
                                      'Suspended & unpublished marketplace listing "${item.name}" (${item.id})',
                                );
                                setState(() {});
                              },
                              child: const Text(
                                'Suspend',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.statusRed,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                if (EnterpriseP2Engine.marketplaceFraudAlerts.isNotEmpty) ...[
                  const Divider(),
                  const Text(
                    'ACTIVE FRAUD & ABUSE ALERTS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.statusRed,
                    ),
                  ),
                  ...EnterpriseP2Engine.marketplaceFraudAlerts
                      .take(3)
                      .map(
                        (f) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.warning_amber_rounded,
                            color: TmgColors.statusRed,
                            size: 20,
                          ),
                          title: Text(
                            '${f.ruleTriggered} • ${f.appName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          subtitle: Text(
                            f.details,
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: TextButton(
                            onPressed: () async {
                              EnterpriseP2Engine.moderateMarketplaceApp(
                                appId: f.appId,
                                nextStatus: 'SUSPENDED',
                                reason: f.ruleTriggered,
                              );
                              await _reload();
                            },
                            child: const Text(
                              'Suspend App',
                              style: TextStyle(
                                color: TmgColors.statusRed,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
                if (EnterpriseP2Engine.openMarketplaceDisputes.isNotEmpty) ...[
                  const Divider(),
                  const Text(
                    'OPEN DISPUTE & REFUND QUEUE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  ...EnterpriseP2Engine.openMarketplaceDisputes.map(
                    (d) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${d.category}: ${d.appName} (\$${d.disputedAmountUsd.toStringAsFixed(2)})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        d.description,
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          TextButton(
                            onPressed: () async {
                              EnterpriseP2Engine.resolveMarketplaceDispute(
                                disputeId: d.disputeId,
                                issueRefund: true,
                                resolutionNotes: 'Full subscription refund approved by TMG Admin',
                              );
                              await _reload();
                            },
                            child: const Text(
                              'Refund',
                              style: TextStyle(
                                color: TmgColors.statusRed,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              EnterpriseP2Engine.resolveMarketplaceDispute(
                                disputeId: d.disputeId,
                                issueRefund: false,
                                resolutionNotes: 'Dispute reviewed & dismissed',
                              );
                              await _reload();
                            },
                            child: const Text(
                              'Dismiss',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance,
                      color: TmgColors.primaryNavy,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'MARKETPLACE FINANCIAL OPERATIONS & PAYOUT SCHEDULER',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: const Size(0, 28),
                      ),
                      onPressed: () async {
                        EnterpriseP2Engine.runScheduledDeveloperPayouts();
                        await _reload();
                      },
                      icon: const Icon(Icons.payments, size: 14),
                      label: const Text(
                        'Run Payout Batch',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Builder(
                  builder: (_) {
                    final fin =
                        EnterpriseP2Engine.marketplaceFinancialSummary();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            Text(
                              'TMG Revenue (20%): \$${(fin['tmgRevenueUsd'] as double).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: TmgColors.statusGreen,
                              ),
                            ),
                            Text(
                              'Developer Revenue (80%): \$${(fin['developerRevenueUsd'] as double).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: TmgColors.info,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Pending Payouts: \$${(fin['pendingPayoutsUsd'] as double).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Tax Withheld: \$${(fin['taxWithheldUsd'] as double).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: TmgColors.warning,
                              ),
                            ),
                            Text(
                              'Refunds Issued: \$${(fin['refundsTotalUsd'] as double).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: TmgColors.statusRed,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Payout Schedule:',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            DropdownButton<String>(
                              value: EnterpriseP2Engine.payoutScheduleCadence,
                              items: const [
                                DropdownMenuItem(
                                  value: 'Weekly',
                                  child: Text(
                                    'Weekly',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'Bi-Weekly',
                                  child: Text(
                                    'Bi-Weekly',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'Monthly',
                                  child: Text(
                                    'Monthly',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                              onChanged: (val) async {
                                if (val == null) return;
                                EnterpriseP2Engine.updatePayoutSchedule(
                                  cadence: val,
                                );
                                await _reload();
                              },
                            ),
                            Text(
                              'Next Run: ${fin['nextPayoutDate']} • 30d Forecast: \$${(fin['projected30dRevenueUsd'] as double).toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: TmgColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.record_voice_over,
                      color: TmgColors.primaryNavy,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'PHASE 9.0: VOICE OF CUSTOMER & FEATURE HEALTH INTELLIGENCE',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Builder(
                  builder: (_) {
                    final clusters =
                        CustomerServiceHubEngine.clusterCustomerFeedback();
                    final scores =
                        CustomerServiceHubEngine.computeFeatureHealthScores();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: scores
                              .map(
                                (s) => Chip(
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: s.needsReview
                                      ? TmgColors.warningSurface
                                      : TmgColors.activeSurface,
                                  label: Text(
                                    '${s.featureName}: ${s.score}/100${s.needsReview ? ' (Review)' : ''}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 6),
                        ...clusters
                            .take(3)
                            .map(
                              (c) => Text(
                                'Cluster [${c.priority}]: ${c.title} • ${c.reportCount} report(s) across ${c.countries.join(', ')}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.textPrimary,
                                ),
                              ),
                            ),
                      ],
                    );
                  },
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
                  hintText: 'Filter security audit logs by actor, action, or details...',
                  prefixIcon: Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
              ),
              tooltip: 'Refresh Logs',
              onPressed: _reload,
              icon: const Icon(
                Icons.refresh,
                color: TmgColors.onBrand,
                size: 20,
              ),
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
            children:
                ['ALL', 'BOSS', 'WORKER', 'TMG_ADMIN', 'DEVELOPER', 'SYSTEM']
                    .map(
                      (role) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            role,
                            style: const TextStyle(fontSize: 11),
                          ),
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
              child: Text(
                'No security audit log entries match the selected filter.',
              ),
            ),
          )
        else
          ...filteredLogs
              .take(40)
              .map(
                (entry) => Card(
                  child: ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 15,
                      backgroundColor:
                          entry.action.contains('ERROR') ||
                              entry.action.contains('FAILED') ||
                              entry.action.contains('DELETED')
                          ? TmgColors.statusRed
                          : TmgColors.primaryNavy,
                      child: const Icon(
                        Icons.history,
                        color: TmgColors.onBrand,
                        size: 16,
                      ),
                    ),
                    title: Text(
                      '${entry.action} - ${entry.actorName} (${entry.actorRole})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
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
        color: TmgColors.onBrand.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: TmgColors.onBrand54),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: TmgColors.onBrandMuted, fontSize: 11),
          ),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
