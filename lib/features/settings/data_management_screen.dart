import 'business_audit_history_screen.dart';
import '../../services/security/update_service.dart';
import 'dart:typed_data';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../services/backup/backup_models.dart';
import '../../services/backup/backup_service.dart';
import '../../services/backup/encrypted_backup_service.dart';
import '../../services/backup/restore_service.dart';
import '../../services/backup/restore_validation_service.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/security/audit_log_service.dart';
import '../../services/security/permission_service.dart';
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
  List _recentLogs = [];
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _loadAuditLogs();
  }
  Future<void> _loadAuditLogs() async {
    final logs = await AuditLogService.all(businessId: widget.store.activeBusiness.id);
    if (!mounted) return;
    setState(() => _recentLogs = logs);
  }
  Future<void> _createEncryptedBackup() async {
    if (!PermissionService.canManageBackups(widget.store.currentUserRole)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Only Owner or Admin accounts can create workspace backups.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final sealedContent = await BackupService.createEncryptedBackupFileContent(widget.store);
      final fileName = EncryptedBackupService.defaultFileName();
      final bytes = Uint8List.fromList(utf8.encode(sealedContent));
      final xFile = XFile.fromData(bytes, mimeType: 'application/octet-stream', name: fileName);
      await SharePlus.instance.share(ShareParams(files: [xFile], text: 'TMG Encrypted Workspace Backup ($fileName)', subject: fileName));
      await _loadAuditLogs();
      if (!mounted) return;
      setState(() {
        _lastLoadedFileName = fileName;
        _lastLoadedRawContent = sealedContent;
        _verificationReport = RestoreValidationService.inspectBackup(sealedContent);
        _busy = false;
      });
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),title: const Text('Backup Encrypted & Saved'), content: const Text('Your workspace backup has been encrypted and saved successfully.'), actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))]),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup error: $e')));
    }
  }
  Future<void> _pickAndVerifyBackup({required bool triggerRestoreAfterVerify}) async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = await file.xFile.readAsBytes();
    final rawContent = utf8.decode(bytes, allowMalformed: true);
    final report = RestoreValidationService.inspectBackup(rawContent);
    await AuditLogService.record(actorRole: widget.store.currentUserRole ?? 'BOSS', actorName: widget.store.loggedInUserName.isEmpty ? widget.store.activeBusiness.bossName : widget.store.loggedInUserName, businessId: widget.store.activeBusiness.id, action: AuditEvents.backupVerified, details: 'Verified backup "${file.name}": ${report.statusLabel} (${report.errorMessage ?? report.version}).');
    await _loadAuditLogs();
    if (!mounted) return;
    setState(() {
      _lastLoadedFileName = file.name;
      _lastLoadedRawContent = rawContent;
      _verificationReport = report;
    });
    if (triggerRestoreAfterVerify) {
      if (!report.isValid) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: TmgColors.statusRed, content: Text('Cannot restore: ${report.errorMessage ?? "Invalid backup"}')));
        return;
      }
      await _confirmAndRestore(file.name, rawContent, report);
    }
  }
  Future<void> _confirmAndRestore(String fileName, String rawContent, BackupVerificationReport report) async {
    final confirmed = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: const Text('Confirm Workspace Restore'),
        content: Text('Restore "${report.businessName}" from $fileName?\n\n\u2022 Products: ${report.productCount}\n\u2022 Workers: ${report.workerCount}\n\u2022 Sales Records: ${report.saleCount}\n\nThis replaces current workspace data with the verified backup snapshot.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white), onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Confirm & Restore')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final err = await RestoreService.restoreFromBackup(store: widget.store, rawBackupContent: rawContent);
    await _loadAuditLogs();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: err == null ? TmgColors.statusGreen : TmgColors.statusRed, content: Text(err ?? 'Workspace restored successfully from $fileName!')));
  }
  Future<void> _exportAuditLogsJson() async {
    final jsonStr = await AuditLogService.exportAuditJson(businessId: widget.store.activeBusiness.id);
    final fileName = 'TMG_AUDIT_LOGS_${DateTime.now().millisecondsSinceEpoch}.json';
    final xFile = XFile.fromData(Uint8List.fromList(utf8.encode(jsonStr)), mimeType: 'application/json', name: fileName);
    await SharePlus.instance.share(ShareParams(files: [xFile], text: 'TMG Audit & Compliance Logs', subject: fileName));
  }
  Future<void> _emergencyResetFactoryState() async {
    final confirmed = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: const Text('Emergency Recovery \u2014 Clear Workspace'),
        content: const Text('This will clear local products, sales, and logs for the active workspace so you can restore from a clean backup. Continue?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusRed, foregroundColor: Colors.white), onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Reset Workspace')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    widget.store.clearWorkspace();
    await AuditLogService.record(actorRole: widget.store.currentUserRole ?? 'BOSS', actorName: widget.store.loggedInUserName.isEmpty ? widget.store.activeBusiness.bossName : widget.store.loggedInUserName, businessId: widget.store.activeBusiness.id, action: AuditEvents.businessUpdated, details: 'Emergency recovery workspace reset executed.');
    await _loadAuditLogs();
  }
  @override
  Widget build(BuildContext context) {
    final report = _verificationReport;
    return Scaffold(
      appBar: AppBar(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, title: const Text('Data Management & Security', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('DATA MANAGEMENT', style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 4),
          const Text('Protect your business data with AES-256 encrypted backups, SHA-256 verification, and immutable audit logs.', style: TextStyle(color: Colors.black54, fontSize: 12.5)),
          const SizedBox(height: 16),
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('SYSTEM HEALTH & INTEGRITY MONITOR', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: TmgColors.primaryNavy)),
                          TextButton.icon(
                            onPressed: () async {
                              await widget.store.runSystemHealthDiagnostics();
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.health_and_safety, size: 16),
                            label: const Text('Run Check', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                      Text(
                        'Version: v${UpdateService.appVersion}+${UpdateService.appBuildNumber} \u2022 Schema: v${snap?.schemaVersion ?? 2} \u2022 Sync Queue: ${widget.store.pendingSyncCount} \u2022 Audit Logs: ${_recentLogs.length}',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        snap?.summaryLabel ?? 'Storage & Encryption Verified \u2022 Ready',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: isOk ? TmgColors.executiveGreen : Colors.deepOrange.shade900),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          Card(child: ListTile(leading: const Icon(Icons.fact_check, color: TmgColors.primaryNavy), title: const Text('View Immutable Audit Trail', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Inspect Who, Action & Timestamp (${_recentLogs.length} records)'), trailing: OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BusinessAuditHistoryScreen(store: widget.store))), child: const Text('Open Logs')))),
          Card(child: ListTile(leading: const Icon(Icons.enhanced_encryption, color: TmgColors.statusGreen), title: const Text('Create Encrypted Backup', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: const Text('Creates secure backup of: Sales, Inventory, Workers, Payroll, Audit Logs'), trailing: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white), onPressed: _busy ? null : _createEncryptedBackup, child: const Text('Backup')))),
          Card(child: ListTile(leading: const Icon(Icons.restore_page, color: TmgColors.primaryNavy), title: const Text('Restore Backup', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: const Text('Recover from previous .tmgbackup file (Decrypt -> Validate -> Verify Hash)'), trailing: OutlinedButton(onPressed: _busy ? null : () => _pickAndVerifyBackup(triggerRestoreAfterVerify: true), child: const Text('Restore')))),
          Card(child: ListTile(leading: const Icon(Icons.verified_user, color: Colors.blue), title: const Text('Verify Backup', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: const Text('Check backup integrity & SHA-256 checksum without modifying data'), trailing: OutlinedButton(onPressed: _busy ? null : () => _pickAndVerifyBackup(triggerRestoreAfterVerify: false), child: const Text('Verify')))),
          Card(child: ListTile(leading: const Icon(Icons.history_edu, color: Colors.deepPurple), title: const Text('Export Audit Logs', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('JSON Export (${_recentLogs.length} immutable audit records)'), trailing: OutlinedButton(onPressed: _busy ? null : _exportAuditLogsJson, child: const Text('JSON Export')))),
          Card(child: ListTile(leading: const Icon(Icons.warning_amber_rounded, color: TmgColors.statusRed), title: const Text('Emergency Recovery', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: const Text('Restore factory state for active workspace'), trailing: TextButton(onPressed: _busy ? null : _emergencyResetFactoryState, child: const Text('Reset', style: TextStyle(color: TmgColors.statusRed))))),
          if (report != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: report.isValid ? Colors.green.shade50 : Colors.red.shade50, borderRadius: BorderRadius.circular(12), border: Border.all(color: report.isValid ? Colors.green.shade300 : Colors.red.shade300)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('BACKUP VERIFICATION REPORT', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: report.isValid ? TmgColors.statusGreen : TmgColors.statusRed)),
                  const SizedBox(height: 8),
                  Text('File name: ${_lastLoadedFileName ?? "N/A"}'),
                  Text('Status: ${report.statusLabel}'),
                  Text('Version: ${report.version}'),
                  Text('Export Date: ${report.exportDate}'),
                  Text('Business Name: ${report.businessName}'),
                  Text('Counts: Products (${report.productCount}), Workers (${report.workerCount}), Sales (${report.saleCount})'),
                  Text('Integrity: ${report.isValid ? "PASSED" : "FAILED"}', style: TextStyle(fontWeight: FontWeight.bold, color: report.isValid ? TmgColors.statusGreen : TmgColors.statusRed)),
                  if (report.errorMessage != null) Text('Reason: ${report.errorMessage}', style: const TextStyle(color: TmgColors.statusRed, fontWeight: FontWeight.bold)),
                  if (report.isValid && _lastLoadedRawContent != null) ...[
                    const SizedBox(height: 10),
                    ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white), onPressed: () => _confirmAndRestore(_lastLoadedFileName ?? 'backup.tmgbackup', _lastLoadedRawContent!, report), icon: const Icon(Icons.restore, size: 16), label: const Text('Restore This Verified Backup')),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}





