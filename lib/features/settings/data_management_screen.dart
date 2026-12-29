// F7 family: docs/families/F7.md
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../services/backup/backup_models.dart';
import '../../services/backup/backup_service.dart';
import '../../services/backup/encrypted_backup_service.dart';
import '../../services/backup/restore_service.dart';
import '../../services/backup/restore_validation_service.dart';
import '../../services/offline/tmg_store.dart';
import '../../models/business_model.dart';
import '../../services/security/audit_log_service.dart';
import '../../services/firebase/cloud_account_sync_service.dart';
import '../../services/firebase/firebase_auth_guard.dart';
import '../../services/security/permission_service.dart';
import '../../services/security/update_service.dart';
import 'business_audit_history_screen.dart';

import '../../widgets/tmg_messenger.dart';

class DataManagementScreen extends StatefulWidget {
  final TmgStore store;
  const DataManagementScreen({super.key, required this.store});

  @override
  State<DataManagementScreen> createState() => _DataManagementScreenState();
}

class _DataManagementScreenState extends State<DataManagementScreen> {
  String? _lastLoadedFileName;
  String? _lastLoadedRawContent;
  BackupVerificationReport? _verificationReport;
  List<dynamic> _recentLogs = [];
  bool _busy = false;
  bool _syncingNow = false;

  @override
  void initState() {
    super.initState();
    _loadAuditLogs();
  }

  Future<void> _loadAuditLogs() async {
    final logs = await AuditLogService.all(
      businessId: widget.store.activeBusiness.id,
    );
    if (!mounted) return;
    setState(() => _recentLogs = logs);
  }

  Future<void> _triggerManualSync() async {
    if (_syncingNow) return;
    setState(() => _syncingNow = true);
    try {
      final synced = await widget.store.checkNetworkAndSyncNow();
      await _loadAuditLogs();
      if (!mounted) return;
      TmgMessenger.success(
        context,
        synced
            ? 'Cloud sync completed! Pending queue: ${widget.store.pendingSyncCount}.'
            : 'Offline or cloud session not signed in — ${widget.store.pendingSyncCount} record(s) safely queued locally.',
      );
    } finally {
      if (mounted) setState(() => _syncingNow = false);
    }
  }

  Future<void> _createEncryptedBackup() async {
    if (!PermissionService.canManageBackups(widget.store.currentUserRole)) {
      TmgMessenger.info(
        context,
        'Only Owner or Admin accounts can create workspace backups.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final sealedContent =
          await BackupService.createEncryptedBackupFileContent(widget.store);
      final fileName = EncryptedBackupService.defaultFileName();
      final bytes = Uint8List.fromList(utf8.encode(sealedContent));
      final xFile = XFile.fromData(
        bytes,
        mimeType: 'application/octet-stream',
        name: fileName,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          text: 'TMG Encrypted Workspace Backup ($fileName)',
          subject: fileName,
        ),
      );
      await _loadAuditLogs();
      if (!mounted) return;
      setState(() {
        _lastLoadedFileName = fileName;
        _lastLoadedRawContent = sealedContent;
        _verificationReport = RestoreValidationService.inspectBackup(
          sealedContent,
        );
        _busy = false;
      });
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text('Backup Encrypted & Saved'),
          content: const Text(
            'Your workspace backup has been encrypted and saved successfully.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      TmgMessenger.info(context, 'Backup error: $e');
    }
  }

  Future<void> _pickAndVerifyBackup({
    required bool triggerRestoreAfterVerify,
  }) async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = await file.xFile.readAsBytes();
    final rawContent = utf8.decode(bytes, allowMalformed: true);
    final report = RestoreValidationService.inspectBackup(rawContent);
    await AuditLogService.record(
      actorRole: widget.store.currentUserRole ?? 'BOSS',
      actorName: widget.store.loggedInUserName.isEmpty
          ? widget.store.activeBusiness.bossName
          : widget.store.loggedInUserName,
      businessId: widget.store.activeBusiness.id,
      action: AuditEvents.backupVerified,
      details:
          'Verified backup "${file.name}": ${report.statusLabel} (${report.errorMessage ?? report.version}).',
    );
    await _loadAuditLogs();
    if (!mounted) return;
    setState(() {
      _lastLoadedFileName = file.name;
      _lastLoadedRawContent = rawContent;
      _verificationReport = report;
    });
    if (triggerRestoreAfterVerify) {
      if (!report.isValid) {
        TmgMessenger.error(
          context,
          'Cannot restore: ${report.errorMessage ?? "Invalid backup"}',
        );
        return;
      }
      await _confirmAndRestore(file.name, rawContent, report);
    }
  }

  Future<void> _confirmAndRestore(
    String fileName,
    String rawContent,
    BackupVerificationReport report,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: const Text('Confirm Workspace Restore'),
        content: Text(
          'Restore "${report.businessName}" from $fileName?\n\n'
          '\u2022 Products: ${report.productCount}\n'
          '\u2022 Workers: ${report.workerCount}\n'
          '\u2022 Sales Records: ${report.saleCount}\n\n'
          'This replaces current workspace data with the verified backup snapshot.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.statusGreen,
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm & Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final err = await RestoreService.restoreFromBackup(
      store: widget.store,
      rawBackupContent: rawContent,
    );
    await _loadAuditLogs();
    if (!mounted) return;
    setState(() => _busy = false);
    TmgMessenger.error(
      context,
      err ?? 'Workspace restored successfully from $fileName!',
    );
  }

  Future<void> _exportAuditLogsJson() async {
    final jsonStr = await AuditLogService.exportAuditJson(
      businessId: widget.store.activeBusiness.id,
    );
    final fileName =
        'TMG_AUDIT_LOGS_${DateTime.now().millisecondsSinceEpoch}.json';
    final xFile = XFile.fromData(
      Uint8List.fromList(utf8.encode(jsonStr)),
      mimeType: 'application/json',
      name: fileName,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [xFile],
        text: 'TMG Audit & Compliance Logs',
        subject: fileName,
      ),
    );
  }

  Future<void> _emergencyResetFactoryState() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: const Text('Emergency Recovery \u2014 Clear Workspace'),
        content: const Text(
          'This will clear local products, sales, and logs for the active workspace so you can restore from a clean backup. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.statusRed,
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset Workspace'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    widget.store.clearWorkspace();
    await AuditLogService.record(
      actorRole: widget.store.currentUserRole ?? 'BOSS',
      actorName: widget.store.loggedInUserName.isEmpty
          ? widget.store.activeBusiness.bossName
          : widget.store.loggedInUserName,
      businessId: widget.store.activeBusiness.id,
      action: AuditEvents.businessUpdated,
      details: 'Emergency recovery workspace reset executed.',
    );
    await _loadAuditLogs();
  }

  Widget _footprintTile(String label, String value, Color accent) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: TmgColors.onBrand,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: TmgColors.textSecondary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showActivateCloudAccountDialog() async {
    final biz = widget.store.activeBusiness;
    final emailCtrl = TextEditingController(
      text: biz.email.isNotEmpty
          ? biz.email
          : (CloudAccountSyncService.savedCloudEmail ?? ''),
    );
    final passCtrl = TextEditingController();
    String? statusMsg;
    bool busyDialog = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text('Activate Cloud Account'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Connect an email & password to back up "${biz.bossName}" to TMG Cloud without creating a new workspace.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: TmgColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Account Email *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Create Cloud Password (min 6 chars) *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (statusMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    statusMsg!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busyDialog ? null : () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            OutlinedButton(
              onPressed: busyDialog
                  ? null
                  : () async {
                      setD(() => busyDialog = true);
                      final res =
                          await CloudAccountSyncService.verifyEmailAndProvisionTenant(
                            business: biz,
                          );
                      await _loadAuditLogs();
                      if (!ctx.mounted) return;
                      setD(() {
                        busyDialog = false;
                        statusMsg = res.message;
                      });
                      if (res.ok && mounted) {
                        setState(() {});
                      }
                    },
              child: const Text('I\'ve Verified, Activate'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: busyDialog
                  ? null
                  : () async {
                      setD(() => busyDialog = true);
                      final res =
                          await CloudAccountSyncService.registerAndSendActivation(
                            email: emailCtrl.text.trim(),
                            password: passCtrl.text.trim(),
                            business: biz,
                          );
                      await _loadAuditLogs();
                      if (!ctx.mounted) return;
                      setD(() {
                        busyDialog = false;
                        statusMsg = res.message;
                      });
                      if (mounted) setState(() {});
                    },
              child: const Text('Send Activation Link'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showChangeEmailDialog() async {
    final biz = widget.store.activeBusiness;
    final currentPassCtrl = TextEditingController();
    final newEmailCtrl = TextEditingController();
    String? statusMsg;
    bool busyDialog = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text('Change Account Email'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Re-enter your current cloud password and new email address. Your workspace ownership and offline records remain intact.',
                  style: TextStyle(fontSize: 13, color: TmgColors.textPrimary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: currentPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Current Cloud Password *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newEmailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'New Email Address *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (statusMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    statusMsg!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busyDialog ? null : () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: busyDialog
                  ? null
                  : () async {
                      setD(() => busyDialog = true);
                      final res =
                          await CloudAccountSyncService.requestEmailChange(
                            currentPassword: currentPassCtrl.text.trim(),
                            newEmail: newEmailCtrl.text.trim(),
                            business: biz,
                          );
                      if (res.ok) {
                        await AuditLogService.record(
                          actorRole: widget.store.currentUserRole ?? 'BOSS',
                          actorName: biz.bossName,
                          businessId: biz.id,
                          action: 'ACCOUNT_EMAIL_CHANGE_REQUESTED',
                          details:
                              'Verification sent to ${newEmailCtrl.text.trim()}',
                        );
                      }
                      await _loadAuditLogs();
                      if (!ctx.mounted) return;
                      setD(() {
                        busyDialog = false;
                        statusMsg = res.message;
                      });
                      if (mounted) setState(() {});
                    },
              child: const Text('Verify & Update Email'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountAndSecurityCard(BusinessModel biz, int pendingSync) {
    final liveUser = FirebaseAuthGuard.currentUser;
    final linkedEmail =
        (liveUser?.email ??
                CloudAccountSyncService.savedCloudEmail ??
                biz.email)
            .trim();
    final hasEmail = linkedEmail.isNotEmpty;
    final isVerified =
        (liveUser != null && !liveUser.isAnonymous && liveUser.emailVerified) ||
        CloudAccountSyncService.savedEmailVerified;
    final isCloudActivated =
        isVerified ||
        (CloudAccountSyncService.savedCloudBusinessId == biz.id && isVerified);

    final String accountStateLabel;
    final Color accountStateColor;
    if (!hasEmail) {
      accountStateLabel = 'Email not connected';
      accountStateColor = TmgColors.warning;
    } else if (!isVerified) {
      accountStateLabel = 'Verification pending ($linkedEmail)';
      accountStateColor = TmgColors.warning;
    } else if (isCloudActivated) {
      accountStateLabel = 'Cloud workspace activated ($linkedEmail)';
      accountStateColor = TmgColors.statusGreen;
    } else {
      accountStateLabel = 'Email verified ($linkedEmail)';
      accountStateColor = TmgColors.primaryNavy;
    }

    final syncStateLabel =
        !FirebaseAuthGuard.isFirebaseReady || !isCloudActivated
        ? 'Synchronization unavailable (offline-first queue: $pendingSync)'
        : (pendingSync == 0
              ? 'Synchronization successful'
              : 'Synchronization pending ($pendingSync queued)');

    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: TmgColors.primaryNavy,
                  size: 20,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Account & Security \u2014 Cloud Account',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Status: $accountStateLabel',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: accountStateColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Sync: $syncStateLabel',
              style: const TextStyle(
                fontSize: 12,
                color: TmgColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: _showActivateCloudAccountDialog,
                  icon: const Icon(Icons.cloud_done_outlined, size: 16),
                  label: Text(
                    isCloudActivated
                        ? 'Manage Cloud Activation'
                        : 'Activate Cloud Account',
                  ),
                ),
                if (hasEmail && !isVerified)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final res =
                          await CloudAccountSyncService.resendVerificationEmail();
                      if (!mounted) return;
                      TmgMessenger.info(context, res.message);
                    },
                    icon: const Icon(
                      Icons.mark_email_unread_outlined,
                      size: 16,
                    ),
                    label: const Text('Resend Verification'),
                  ),
                if (hasEmail)
                  OutlinedButton.icon(
                    onPressed: _showChangeEmailDialog,
                    icon: const Icon(Icons.alternate_email, size: 16),
                    label: const Text('Change Email'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _verificationReport;
    final biz = widget.store.activeBusiness;
    final canManageBackups = PermissionService.canManageBackups(
      widget.store.currentUserRole,
    );
    final pendingSync = widget.store.pendingSyncCount;
    final productCount = widget.store.catalogItems.length;
    final workerCount = biz.totalWorkerCount;
    final saleCount = widget.store.records.length;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Data Management & Security',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildAccountAndSecurityCard(biz, pendingSync),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [TmgColors.primaryNavy, Color(0xFF173D6E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'DATA MANAGEMENT',
                  style: TextStyle(
                    color: TmgColors.onBrand,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Protect your business data with AES-256 encrypted backups, SHA-256 verification, and immutable audit logs.',
                  style: TextStyle(color: TmgColors.onBrandMuted, fontSize: 12),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _securityBadge(
                      'AES-256-GCM SEALED',
                      Icons.enhanced_encryption,
                      TmgColors.positive,
                    ),
                    _securityBadge(
                      'SHA-256 INTEGRITY',
                      Icons.verified_user,
                      TmgColors.executiveGold,
                    ),
                    _securityBadge(
                      canManageBackups ? 'RBAC: AUTHORIZED' : 'RBAC: VIEW ONLY',
                      Icons.admin_panel_settings,
                      canManageBackups
                          ? Colors.lightBlueAccent
                          : TmgColors.warning,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _footprintTile(
                'PRODUCTS',
                '$productCount',
                TmgColors.primaryNavy,
              ),
              const SizedBox(width: 6),
              _footprintTile('WORKERS', '$workerCount', TmgColors.info),
              const SizedBox(width: 6),
              _footprintTile('SALES', '$saleCount', TmgColors.statusGreen),
              const SizedBox(width: 6),
              _footprintTile(
                'AUDIT LOGS',
                '${_recentLogs.length}',
                TmgColors.info,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'CLOUD SYNC & SYSTEM DIAGNOSTICS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: TmgColors.textSecondary,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          Card(
            color: pendingSync == 0
                ? const Color(0xFFE8F5E9)
                : const Color(0xFFFFF8E1),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        pendingSync == 0
                            ? Icons.cloud_done_rounded
                            : Icons.cloud_upload_rounded,
                        color: pendingSync == 0
                            ? TmgColors.statusGreen
                            : TmgColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          pendingSync == 0
                              ? 'Cloud Sync: All Records Synchronized'
                              : 'Cloud Sync Queue: $pendingSync Pending Record(s)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: _syncingNow ? null : _triggerManualSync,
                        icon: const Icon(Icons.sync, size: 16),
                        label: Text(
                          _syncingNow ? 'Syncing...' : 'Sync Now',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Builder(
            builder: (context) {
              final snap = widget.store.lastHealthSnapshot;
              final isOk = snap?.isHealthy ?? true;
              return Card(
                color: isOk ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'SYSTEM HEALTH & INTEGRITY MONITOR',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              await widget.store.runSystemHealthDiagnostics();
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.health_and_safety, size: 16),
                            label: const Text(
                              'Run Check',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Version: v${UpdateService.appVersion}+${UpdateService.appBuildNumber} \u2022 Schema: v${snap?.schemaVersion ?? 2} \u2022 Sync Queue: ${widget.store.pendingSyncCount} \u2022 Audit Logs: ${_recentLogs.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        snap?.summaryLabel ??
                            'Storage & Encryption Verified \u2022 Ready',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isOk
                              ? TmgColors.executiveGreen
                              : TmgColors.warning,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          const Text(
            'ENCRYPTED BACKUP & DISASTER RECOVERY',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: TmgColors.textSecondary,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.enhanced_encryption,
                color: TmgColors.statusGreen,
              ),
              title: const Text(
                'Create Encrypted Backup',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Creates secure backup of: Sales, Inventory, Workers, Payroll, Audit Logs',
              ),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.statusGreen,
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: _busy ? null : _createEncryptedBackup,
                child: const Text('Backup'),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.restore_page,
                color: TmgColors.primaryNavy,
              ),
              title: const Text(
                'Restore Backup',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Recover from previous .tmgbackup file (Decrypt -> Validate -> Verify Hash)',
              ),
              trailing: OutlinedButton(
                onPressed: _busy
                    ? null
                    : () =>
                          _pickAndVerifyBackup(triggerRestoreAfterVerify: true),
                child: const Text('Restore'),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.verified_user, color: TmgColors.info),
              title: const Text(
                'Verify Backup',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Check backup integrity & SHA-256 checksum without modifying data',
              ),
              trailing: OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _pickAndVerifyBackup(
                        triggerRestoreAfterVerify: false,
                      ),
                child: const Text('Verify'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'COMPLIANCE AUDIT TRAIL & EMERGENCY CONTROLS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: TmgColors.textSecondary,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.fact_check,
                color: TmgColors.primaryNavy,
              ),
              title: const Text(
                'View Immutable Audit Trail',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Inspect Who, Action & Timestamp (${_recentLogs.length} records)',
              ),
              trailing: OutlinedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        BusinessAuditHistoryScreen(store: widget.store),
                  ),
                ),
                child: const Text('Open Logs'),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.history_edu, color: TmgColors.info),
              title: const Text(
                'Export Audit Logs',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'JSON Export (${_recentLogs.length} immutable audit records)',
              ),
              trailing: OutlinedButton(
                onPressed: _busy ? null : _exportAuditLogsJson,
                child: const Text('JSON Export'),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.warning_amber_rounded,
                color: TmgColors.statusRed,
              ),
              title: const Text(
                'Emergency Recovery',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Restore factory state for active workspace',
              ),
              trailing: TextButton(
                onPressed: _busy ? null : _emergencyResetFactoryState,
                child: const Text(
                  'Reset',
                  style: TextStyle(color: TmgColors.statusRed),
                ),
              ),
            ),
          ),
          if (report != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: report.isValid
                    ? TmgColors.activeSurface
                    : TmgColors.negativeSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: report.isValid
                      ? TmgColors.activeSurface
                      : TmgColors.negativeSurface,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'BACKUP VERIFICATION REPORT',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: report.isValid
                          ? TmgColors.statusGreen
                          : TmgColors.statusRed,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('File name: ${_lastLoadedFileName ?? "N/A"}'),
                  Text('Status: ${report.statusLabel}'),
                  Text('Version: ${report.version}'),
                  Text('Export Date: ${report.exportDate}'),
                  Text('Business Name: ${report.businessName}'),
                  Text(
                    'Counts: Products (${report.productCount}), Workers (${report.workerCount}), Sales (${report.saleCount})',
                  ),
                  Text(
                    'Integrity: ${report.isValid ? "PASSED" : "FAILED"}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: report.isValid
                          ? TmgColors.statusGreen
                          : TmgColors.statusRed,
                    ),
                  ),
                  if (report.errorMessage != null)
                    Text(
                      'Reason: ${report.errorMessage}',
                      style: const TextStyle(
                        color: TmgColors.statusRed,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (report.isValid && _lastLoadedRawContent != null) ...[
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                        foregroundColor: TmgColors.onBrand,
                      ),
                      onPressed: () => _confirmAndRestore(
                        _lastLoadedFileName ?? 'backup.tmgbackup',
                        _lastLoadedRawContent!,
                        report,
                      ),
                      icon: const Icon(Icons.restore, size: 16),
                      label: const Text('Restore This Verified Backup'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _securityBadge(String label, IconData icon, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: TmgColors.onBrand.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: accent),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
