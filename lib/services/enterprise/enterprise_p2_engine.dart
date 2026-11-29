import '../monitoring/app_telemetry_service.dart';
import '../security/audit_log_service.dart';

class ActivePlatformSession {
  final String sessionId;
  final String userName;
  final String role;
  final String businessId;
  final String deviceLabel;
  final bool trustedDevice;
  final DateTime lastActive;
  const ActivePlatformSession({
    required this.sessionId,
    required this.userName,
    required this.role,
    required this.businessId,
    required this.deviceLabel,
    required this.trustedDevice,
    required this.lastActive,
  });
}

class EnterpriseDocumentRecord {
  final String docId;
  final String businessId;
  final String title;
  final String category;
  final int version;
  final String status;
  final String watermarkText;
  final int retentionDays;
  final String createdBy;
  final String? signedBy;
  final DateTime? signedAt;
  final String guestShareToken;
  final List<String> activityTimeline;
  const EnterpriseDocumentRecord({
    required this.docId,
    required this.businessId,
    required this.title,
    required this.category,
    this.version = 1,
    this.status = 'PENDING_APPROVAL',
    this.watermarkText = 'CONFIDENTIAL • TMG ENTERPRISE',
    this.retentionDays = 2555,
    required this.createdBy,
    this.signedBy,
    this.signedAt,
    required this.guestShareToken,
    this.activityTimeline = const [],
  });
  EnterpriseDocumentRecord copyWith({
    int? version,
    String? status,
    String? signedBy,
    DateTime? signedAt,
    List<String>? activityTimeline,
  }) {
    return EnterpriseDocumentRecord(
      docId: docId,
      businessId: businessId,
      title: title,
      category: category,
      version: version ?? this.version,
      status: status ?? this.status,
      watermarkText: watermarkText,
      retentionDays: retentionDays,
      createdBy: createdBy,
      signedBy: signedBy ?? this.signedBy,
      signedAt: signedAt ?? this.signedAt,
      guestShareToken: guestShareToken,
      activityTimeline: activityTimeline ?? this.activityTimeline,
    );
  }
}

class EnterpriseForecastSnapshot {
  final double currentPeriodSales;
  final double currentPeriodProfit;
  final double projected30DaySales;
  final double projected30DayProfit;
  final double profitMarginPercent;
  final double avgRevenuePerWorker;
  const EnterpriseForecastSnapshot({
    required this.currentPeriodSales,
    required this.currentPeriodProfit,
    required this.projected30DaySales,
    required this.projected30DayProfit,
    required this.profitMarginPercent,
    required this.avgRevenuePerWorker,
  });
}

class EnterpriseP2Engine {
  static bool enforceGlobalMfa = true;
  static int sessionTimeoutMinutes = 30;
  static bool requireTrustedDevice = true;
  static final List<ActivePlatformSession> _activeSessions = [
    ActivePlatformSession(
      sessionId: 'sess_admin_01',
      userName: 'TMG Super Admin',
      role: 'TMG_ADMIN',
      businessId: 'PLATFORM',
      deviceLabel: 'Windows Workstation • Verified',
      trustedDevice: true,
      lastActive: DateTime.now(),
    ),
    ActivePlatformSession(
      sessionId: 'sess_boss_01',
      userName: 'Managing Director',
      role: 'BOSS',
      businessId: 'BIZ_PRIMARY',
      deviceLabel: 'Android Enterprise • Biometric',
      trustedDevice: true,
      lastActive: DateTime.now().subtract(const Duration(minutes: 4)),
    ),
  ];
  static List<ActivePlatformSession> get activeSessions => List.unmodifiable(_activeSessions);

  static void updateGlobalSecurityPolicy({
    bool? mfaRequired,
    int? timeoutMinutes,
    bool? trustedDeviceOnly,
    String actorName = 'TMG Super Admin',
  }) {
    if (mfaRequired != null) enforceGlobalMfa = mfaRequired;
    if (timeoutMinutes != null) sessionTimeoutMinutes = timeoutMinutes;
    if (trustedDeviceOnly != null) requireTrustedDevice = trustedDeviceOnly;
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actorName,
      businessId: 'PLATFORM',
      action: AuditEvents.mfaPolicyUpdated,
      details: 'MFA=$enforceGlobalMfa, Timeout=${sessionTimeoutMinutes}m, TrustedDevice=$requireTrustedDevice',
    );
  }

  static void revokeSession(String sessionId, {String actorName = 'TMG Super Admin'}) {
    _activeSessions.removeWhere((s) => s.sessionId == sessionId);
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actorName,
      businessId: 'PLATFORM',
      action: AuditEvents.sessionRevoked,
      details: 'Revoked active session $sessionId',
    );
  }

  static final List<EnterpriseDocumentRecord> _documents = [];

  static List<EnterpriseDocumentRecord> documentsForBusiness(String businessId) {
    final existing = _documents.where((d) => d.businessId == businessId).toList();
    if (existing.isNotEmpty) return existing;
    final seed = [
      EnterpriseDocumentRecord(
        docId: 'doc_${businessId}01',
        businessId: businessId,
        title: 'Monthly Executive P&L Statement',
        category: 'Financial Statement',
        version: 2,
        status: 'PENDING_APPROVAL',
        watermarkText: 'CONFIDENTIAL • EXECUTED IN TMG',
        retentionDays: 2555,
        createdBy: 'Branch Supervisor',
        guestShareToken: 'tmgbusinessconsulting.com',
        activityTimeline: const [
          'v1 Drafted by Branch Supervisor',
          'v2 Updated with multi-currency FX reconciliation',
        ],
      ),
      EnterpriseDocumentRecord(
        docId: 'doc${businessId}_02',
        businessId: businessId,
        title: 'Enterprise Supplier Framework Agreement',
        category: 'Contract & Signature',
        version: 1,
        status: 'APPROVED',
        watermarkText: 'SIGNED & ARCHIVED • 7Y RETENTION',
        retentionDays: 2555,
        createdBy: 'Operations Lead',
        signedBy: 'Business Owner',
        signedAt: DateTime.now().subtract(const Duration(days: 2)),
        guestShareToken: 'tmgbusinessconsulting.com',
        activityTimeline: const [
          'v1 Created & watermarked',
          'Digitally signed & approved by Business Owner',
        ],
      ),
    ];
    _documents.addAll(seed);
    return seed;
  }

  static EnterpriseDocumentRecord approveAndSignDocument({
    required String docId,
    required String signerName,
  }) {
    return AppTelemetryService.traceSync('document_generate', () {
      final idx = _documents.indexWhere((d) => d.docId == docId);
      if (idx == -1) {
        throw StateError('Document $docId not found');
      }
      final current = _documents[idx];
      final now = DateTime.now();
      final updated = current.copyWith(
        version: current.version + 1,
        status: 'APPROVED',
        signedBy: signerName,
        signedAt: now,
        activityTimeline: [
          ...current.activityTimeline,
          'v${current.version + 1} Approved & digitally signed by $signerName',
        ],
      );
      _documents[idx] = updated;
      AuditLogService.record(
        actorRole: 'BOSS',
        actorName: signerName,
        businessId: current.businessId,
        action: AuditEvents.documentApproved,
        details: 'Approved & signed "${current.title}" (v${updated.version})',
      );
      return updated;
    });
  }

  static EnterpriseForecastSnapshot buildForecast({
    required double totalSales,
    required double totalExpenses,
    required int recordCount,
    required int workerCount,
  }) {
    final profit = totalSales - totalExpenses;
    final margin = totalSales > 0 ? (profit / totalSales) * 100.0 : 0.0;
    final activeDays = recordCount > 0 ? recordCount.clamp(1, 30) : 1;
    final dailySalesRunRate = totalSales / activeDays;
    final dailyProfitRunRate = profit / activeDays;
    final perWorker = workerCount > 0 ? totalSales / workerCount : totalSales;
    return EnterpriseForecastSnapshot(
      currentPeriodSales: totalSales,
      currentPeriodProfit: profit,
      projected30DaySales: dailySalesRunRate * 30.0,
      projected30DayProfit: dailyProfitRunRate * 30.0,
      profitMarginPercent: margin,
      avgRevenuePerWorker: perWorker,
    );
  }
}
