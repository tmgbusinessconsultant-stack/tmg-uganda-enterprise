import 'dart:convert';

import 'package:hive/hive.dart';

import '../security/audit_log_service.dart';
import '../security/enterprise_rbac_engine.dart';

class AttendanceLogEntry {
  final String id;
  final String businessId;
  final String branchId;
  final String workerId;
  final String workerName;
  final DateTime clockInUtc;
  DateTime? clockOutUtc;
  double standardShiftHours;

  AttendanceLogEntry({
    required this.id,
    required this.businessId,
    this.branchId = 'MAIN',
    required this.workerId,
    required this.workerName,
    required this.clockInUtc,
    this.clockOutUtc,
    this.standardShiftHours = 8.0,
  });

  double get workedHours {
    if (clockOutUtc == null) return 0.0;
    final mins = clockOutUtc!.difference(clockInUtc).inMinutes;
    return double.parse((mins / 60.0).toStringAsFixed(2));
  }

  double get overtimeHours {
    final ot = workedHours - standardShiftHours;
    return ot > 0 ? double.parse(ot.toStringAsFixed(2)) : 0.0;
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'workerId': workerId,
    'workerName': workerName,
    'clockInUtc': clockInUtc.toIso8601String(),
    'clockOutUtc': clockOutUtc?.toIso8601String(),
    'standardShiftHours': standardShiftHours,
  };

  factory AttendanceLogEntry.fromMap(Map<String, dynamic> m) =>
      AttendanceLogEntry(
        id: (m['id'] ?? '').toString(),
        businessId: (m['businessId'] ?? '').toString(),
        branchId: (m['branchId'] ?? 'MAIN').toString(),
        workerId: (m['workerId'] ?? '').toString(),
        workerName: (m['workerName'] ?? '').toString(),
        clockInUtc:
            DateTime.tryParse((m['clockInUtc'] ?? '').toString()) ??
            DateTime.now().toUtc(),
        clockOutUtc: m['clockOutUtc'] == null
            ? null
            : DateTime.tryParse(m['clockOutUtc'].toString()),
        standardShiftHours:
            (m['standardShiftHours'] as num?)?.toDouble() ?? 8.0,
      );
}

class EmployeeLeaveRequest {
  final String id;
  final String businessId;
  final String workerId;
  final String workerName;
  final String leaveType; // ANNUAL | SICK | EMERGENCY
  final int daysRequested;
  final String reason;
  String status; // PENDING | APPROVED | REJECTED
  String? decidedBy;
  final DateTime createdAtUtc;

  EmployeeLeaveRequest({
    required this.id,
    required this.businessId,
    required this.workerId,
    required this.workerName,
    required this.leaveType,
    required this.daysRequested,
    this.reason = '',
    this.status = 'PENDING',
    this.decidedBy,
    DateTime? createdAtUtc,
  }) : createdAtUtc = (createdAtUtc ?? DateTime.now()).toUtc();

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'workerId': workerId,
    'workerName': workerName,
    'leaveType': leaveType,
    'daysRequested': daysRequested,
    'reason': reason,
    'status': status,
    'decidedBy': decidedBy,
    'createdAtUtc': createdAtUtc.toIso8601String(),
  };

  factory EmployeeLeaveRequest.fromMap(Map<String, dynamic> m) =>
      EmployeeLeaveRequest(
        id: (m['id'] ?? '').toString(),
        businessId: (m['businessId'] ?? '').toString(),
        workerId: (m['workerId'] ?? '').toString(),
        workerName: (m['workerName'] ?? '').toString(),
        leaveType: (m['leaveType'] ?? 'ANNUAL').toString(),
        daysRequested: (m['daysRequested'] as num?)?.toInt() ?? 1,
        reason: (m['reason'] ?? '').toString(),
        status: (m['status'] ?? 'PENDING').toString(),
        decidedBy: m['decidedBy']?.toString(),
        createdAtUtc:
            DateTime.tryParse((m['createdAtUtc'] ?? '').toString()) ??
            DateTime.now().toUtc(),
      );
}

class WorkforceComplianceRecord {
  final String id;
  final String businessId;
  final String workerId;
  final String workerName;
  final String recordType; // PERFORMANCE_REVIEW | TRAINING_CERT | DISCIPLINARY
  final String title;
  final double ratingOutOfFive; // 1.0 - 5.0
  final String notes;
  final DateTime recordedAtUtc;

  const WorkforceComplianceRecord({
    required this.id,
    required this.businessId,
    required this.workerId,
    required this.workerName,
    required this.recordType,
    required this.title,
    required this.ratingOutOfFive,
    this.notes = '',
    required this.recordedAtUtc,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'workerId': workerId,
    'workerName': workerName,
    'recordType': recordType,
    'title': title,
    'ratingOutOfFive': ratingOutOfFive,
    'notes': notes,
    'recordedAtUtc': recordedAtUtc.toIso8601String(),
  };

  factory WorkforceComplianceRecord.fromMap(Map<String, dynamic> m) =>
      WorkforceComplianceRecord(
        id: (m['id'] ?? '').toString(),
        businessId: (m['businessId'] ?? '').toString(),
        workerId: (m['workerId'] ?? '').toString(),
        workerName: (m['workerName'] ?? '').toString(),
        recordType: (m['recordType'] ?? 'TRAINING_CERT').toString(),
        title: (m['title'] ?? '').toString(),
        ratingOutOfFive: (m['ratingOutOfFive'] as num?)?.toDouble() ?? 5.0,
        notes: (m['notes'] ?? '').toString(),
        recordedAtUtc:
            DateTime.tryParse((m['recordedAtUtc'] ?? '').toString()) ??
            DateTime.now().toUtc(),
      );
}

class EnterpriseHrSummary {
  final int attendanceLogsCount;
  final double totalOvertimeHours;
  final int pendingLeavesCount;
  final int certifiedTrainingsCount;
  final double averagePerformanceRating;

  const EnterpriseHrSummary({
    required this.attendanceLogsCount,
    required this.totalOvertimeHours,
    required this.pendingLeavesCount,
    required this.certifiedTrainingsCount,
    required this.averagePerformanceRating,
  });
}

/// Phase 10.5 (v3.75.0): Advanced HR Suite (Attendance, Overtime, Leave Approvals, Performance & Training)
class EnterpriseHrWorkforceEngine {
  static const String _boxName = 'enterprise_hr_workforce_v1';
  static final List<AttendanceLogEntry> _attendance = <AttendanceLogEntry>[];
  static final List<EmployeeLeaveRequest> _leaves = <EmployeeLeaveRequest>[];
  static final List<WorkforceComplianceRecord> _records =
      <WorkforceComplianceRecord>[];

  static List<AttendanceLogEntry> attendanceFor(String businessId) =>
      _attendance.where((a) => a.businessId == businessId.trim()).toList();

  static List<EmployeeLeaveRequest> leavesFor(String businessId) =>
      _leaves.where((l) => l.businessId == businessId.trim()).toList();

  static List<WorkforceComplianceRecord> recordsFor(String businessId) =>
      _records.where((r) => r.businessId == businessId.trim()).toList();

  static Future<void> hydrateFromDisk() async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      _attendance.clear();
      _leaves.clear();
      _records.clear();
      for (final raw in box.values) {
        if (raw.trim().isEmpty) continue;
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        for (final item
            in (decoded['attendance'] as List<dynamic>? ?? const [])) {
          _attendance.add(
            AttendanceLogEntry.fromMap(Map<String, dynamic>.from(item as Map)),
          );
        }
        for (final item in (decoded['leaves'] as List<dynamic>? ?? const [])) {
          _leaves.add(
            EmployeeLeaveRequest.fromMap(
              Map<String, dynamic>.from(item as Map),
            ),
          );
        }
        for (final item in (decoded['records'] as List<dynamic>? ?? const [])) {
          _records.add(
            WorkforceComplianceRecord.fromMap(
              Map<String, dynamic>.from(item as Map),
            ),
          );
        }
      }
    } catch (_) {
      // Safe offline fallback
    }
  }

  static Future<void> _persist(String businessId) async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      final clean = businessId.trim();
      await box.put(
        clean,
        jsonEncode({
          'attendance': attendanceFor(clean).map((a) => a.toMap()).toList(),
          'leaves': leavesFor(clean).map((l) => l.toMap()).toList(),
          'records': recordsFor(clean).map((r) => r.toMap()).toList(),
        }),
      );
    } catch (e) {
      // Safe offline/test fallback
    }
  }

  static Future<AttendanceLogEntry> clockIn({
    required String businessId,
    String branchId = 'MAIN',
    required String workerId,
    required String workerName,
    DateTime? atUtc,
  }) async {
    final now = (atUtc ?? DateTime.now()).toUtc();
    final entry = AttendanceLogEntry(
      id: 'ATT-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      branchId: branchId.trim(),
      workerId: workerId.trim(),
      workerName: workerName.trim(),
      clockInUtc: now,
    );
    _attendance.insert(0, entry);
    await _persist(businessId);
    return entry;
  }

  static Future<AttendanceLogEntry?> clockOut({
    required String businessId,
    required String attendanceId,
    DateTime? atUtc,
  }) async {
    final idx = _attendance.indexWhere(
      (a) => a.businessId == businessId.trim() && a.id == attendanceId,
    );
    if (idx < 0) return null;
    final entry = _attendance[idx];
    entry.clockOutUtc = (atUtc ?? DateTime.now()).toUtc();
    await AuditLogService.record(
      businessId: businessId,
      actorName: entry.workerName,
      actorRole: 'WORKER',
      action: 'SHIFT_CLOCK_OUT',
      details:
          '${entry.workerName} worked ${entry.workedHours}h (OT: ${entry.overtimeHours}h)',
    );
    await _persist(businessId);
    return entry;
  }

  static Future<EmployeeLeaveRequest> submitLeaveRequest({
    required String businessId,
    required String workerId,
    required String workerName,
    required String leaveType,
    required int daysRequested,
    String reason = '',
  }) async {
    final now = DateTime.now().toUtc();
    final req = EmployeeLeaveRequest(
      id: 'LV-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      workerId: workerId.trim(),
      workerName: workerName.trim(),
      leaveType: leaveType.trim().toUpperCase(),
      daysRequested: daysRequested,
      reason: reason.trim(),
      createdAtUtc: now,
    );
    _leaves.insert(0, req);
    await _persist(businessId);
    return req;
  }

  static Future<bool> decideLeaveRequest({
    required String businessId,
    required String leaveId,
    required bool approve,
    required String decidedBy,
    String actorRole = 'HR_MANAGER',
  }) async {
    final resolvedRole = EnterpriseRole.fromCode(actorRole);
    await EnterpriseRbacEngine.enforceOrThrow(
      businessId: businessId,
      actorName: decidedBy,
      role: resolvedRole,
      module: EnterpriseModule.hrWorkforce,
      action: PermissionAction.approve,
    );
    final idx = _leaves.indexWhere(
      (l) => l.businessId == businessId.trim() && l.id == leaveId,
    );
    if (idx < 0) return false;
    final req = _leaves[idx];
    req.status = approve ? 'APPROVED' : 'REJECTED';
    req.decidedBy = decidedBy;
    await AuditLogService.record(
      businessId: businessId,
      actorName: decidedBy,
      actorRole: resolvedRole.code,
      action: approve ? 'LEAVE_APPROVED' : 'LEAVE_REJECTED',
      details:
          '${req.workerName} (${req.leaveType} ${req.daysRequested}d) -> ${req.status}',
    );
    await _persist(businessId);
    return true;
  }

  static Future<WorkforceComplianceRecord> recordWorkforceEvent({
    required String businessId,
    required String workerId,
    required String workerName,
    required String recordType,
    required String title,
    double ratingOutOfFive = 5.0,
    String notes = '',
    String actorName = 'HR Management',
    String actorRole = 'HR_MANAGER',
  }) async {
    final resolvedRole = EnterpriseRole.fromCode(actorRole);
    await EnterpriseRbacEngine.enforceOrThrow(
      businessId: businessId,
      actorName: actorName,
      role: resolvedRole,
      module: EnterpriseModule.hrWorkforce,
      action: PermissionAction.create,
    );
    final now = DateTime.now().toUtc();
    final rec = WorkforceComplianceRecord(
      id: 'HR-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      workerId: workerId.trim(),
      workerName: workerName.trim(),
      recordType: recordType.trim().toUpperCase(),
      title: title.trim(),
      ratingOutOfFive: ratingOutOfFive.clamp(1.0, 5.0),
      notes: notes.trim(),
      recordedAtUtc: now,
    );
    _records.insert(0, rec);
    await AuditLogService.record(
      businessId: businessId,
      actorName: actorName,
      actorRole: resolvedRole.code,
      action: 'HR_${rec.recordType}',
      details: '${rec.workerName}: ${rec.title} (${rec.ratingOutOfFive}/5.0)',
    );
    await _persist(businessId);
    return rec;
  }

  static EnterpriseHrSummary summarize(String businessId) {
    final att = attendanceFor(businessId);
    final lvs = leavesFor(businessId);
    final recs = recordsFor(businessId);

    final totalOt = att.fold<double>(0.0, (s, a) => s + a.overtimeHours);
    final pendingLeaves = lvs.where((l) => l.status == 'PENDING').length;
    final trainings = recs.where((r) => r.recordType == 'TRAINING_CERT').length;
    final reviews = recs
        .where((r) => r.recordType == 'PERFORMANCE_REVIEW')
        .toList();
    final avgRating = reviews.isEmpty
        ? 5.0
        : double.parse(
            (reviews.fold(0.0, (s, r) => s + r.ratingOutOfFive) /
                    reviews.length)
                .toStringAsFixed(1),
          );
    return EnterpriseHrSummary(
      attendanceLogsCount: att.length,
      totalOvertimeHours: double.parse(totalOt.toStringAsFixed(2)),
      pendingLeavesCount: pendingLeaves,
      certifiedTrainingsCount: trainings,
      averagePerformanceRating: avgRating,
    );
  }

  static void resetForTesting() {
    _attendance.clear();
    _leaves.clear();
    _records.clear();
  }
}
