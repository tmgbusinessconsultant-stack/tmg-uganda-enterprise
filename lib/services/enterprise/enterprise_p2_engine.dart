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

class DocumentComment {
  final String authorName;
  final String authorRole;
  final String message;
  final DateTime timestamp;

  const DocumentComment({
    required this.authorName,
    required this.authorRole,
    required this.message,
    required this.timestamp,
  });
}

class DocumentVersionDiff {
  final int version;
  final String author;
  final String summaryOfChanges;
  final DateTime timestamp;

  const DocumentVersionDiff({
    required this.version,
    required this.author,
    required this.summaryOfChanges,
    required this.timestamp,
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
  final String? workerSignature;
  final String? signedBy;
  final DateTime? signedAt;
  final String guestShareToken;
  final List<String> approvalChain;
  final int currentApproverStep;
  final List<DocumentComment> comments;
  final List<DocumentVersionDiff> versionHistory;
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
    this.workerSignature,
    this.signedBy,
    this.signedAt,
    required this.guestShareToken,
    this.approvalChain = const ['Branch Supervisor', 'Business Owner'],
    this.currentApproverStep = 1,
    this.comments = const [],
    this.versionHistory = const [],
    this.activityTimeline = const [],
  });

  String get currentApproverRole =>
      currentApproverStep < approvalChain.length ? approvalChain[currentApproverStep] : 'Completed';

  EnterpriseDocumentRecord copyWith({
    int? version,
    String? status,
    String? workerSignature,
    String? signedBy,
    DateTime? signedAt,
    int? currentApproverStep,
    List<DocumentComment>? comments,
    List<DocumentVersionDiff>? versionHistory,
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
      workerSignature: workerSignature ?? this.workerSignature,
      signedBy: signedBy ?? this.signedBy,
      signedAt: signedAt ?? this.signedAt,
      guestShareToken: guestShareToken,
      approvalChain: approvalChain,
      currentApproverStep: currentApproverStep ?? this.currentApproverStep,
      comments: comments ?? this.comments,
      versionHistory: versionHistory ?? this.versionHistory,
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
    final now = DateTime.now();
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
        workerSignature: 'Signed: Branch Supervisor (PIN Verified)',
        guestShareToken: 'tmgbusinessconsulting.com',
        approvalChain: const ['Branch Supervisor', 'Business Owner'],
        currentApproverStep: 1,
        comments: [
          DocumentComment(
            authorName: 'Branch Supervisor',
            authorRole: 'WORKER',
            message: 'All branch cash & mobile money totals reconciled for executive sign-off.',
            timestamp: now.subtract(const Duration(hours: 2)),
          ),
        ],
        versionHistory: [
          DocumentVersionDiff(
            version: 1,
            author: 'Branch Supervisor',
            summaryOfChanges: 'Initial shift sales & expense ledger generated',
            timestamp: now.subtract(const Duration(hours: 4)),
          ),
          DocumentVersionDiff(
            version: 2,
            author: 'Branch Supervisor',
            summaryOfChanges: '+FX multi-currency reconciliation & tax summary block added',
            timestamp: now.subtract(const Duration(hours: 2)),
          ),
        ],
        activityTimeline: const [
          'v1 Drafted by Branch Supervisor',
          'v2 Updated with multi-currency FX reconciliation & routed to Business Owner',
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
        workerSignature: 'Signed: Operations Lead',
        signedBy: 'Business Owner',
        signedAt: now.subtract(const Duration(days: 2)),
        guestShareToken: 'tmgbusinessconsulting.com',
        approvalChain: const ['Operations Lead', 'Business Owner'],
        currentApproverStep: 2,
        versionHistory: [
          DocumentVersionDiff(
            version: 1,
            author: 'Operations Lead',
            summaryOfChanges: 'Standard SLA terms, SLA penalty clauses & payment schedule finalized',
            timestamp: now.subtract(const Duration(days: 2)),
          ),
        ],
        activityTimeline: const [
          'v1 Created & watermarked',
          'Digitally signed & approved by Business Owner',
        ],
      ),
    ];
    _documents.addAll(seed);
    return seed;
  }

  static EnterpriseDocumentRecord submitSignedDocumentFromWorker({
    required String businessId,
    required String title,
    required String category,
    required String workerName,
    required String signatureText,
  }) {
    return AppTelemetryService.traceSync('document_generate', () {
      final now = DateTime.now();
      final doc = EnterpriseDocumentRecord(
        docId: 'doc_${businessId}_${now.microsecondsSinceEpoch}',
        businessId: businessId,
        title: title,
        category: category,
        version: 1,
        status: 'PENDING_APPROVAL',
        watermarkText: 'WORKER SIGNED • PENDING BOSS APPROVAL',
        retentionDays: 2555,
        createdBy: workerName,
        workerSignature: 'Digitally Signed by $workerName ($signatureText)',
        guestShareToken: 'tmgbusinessconsulting.com/${now.millisecondsSinceEpoch}',
        approvalChain: const ['Branch Worker', 'Business Owner'],
        currentApproverStep: 1,
        versionHistory: [
          DocumentVersionDiff(
            version: 1,
            author: workerName,
            summaryOfChanges: 'Created & digitally signed at Worker Terminal ($signatureText)',
            timestamp: now,
          ),
        ],
        activityTimeline: [
          'v1 Signed by $workerName and routed to Business Owner for approval',
        ],
      );
      _documents.insert(0, doc);
      AuditLogService.record(
        actorRole: 'WORKER',
        actorName: workerName,
        businessId: businessId,
        action: 'DOCUMENT_SUBMITTED_FOR_APPROVAL',
        details: 'Submitted signed document "$title"',
      );
      return doc;
    });
  }

  static EnterpriseDocumentRecord addDocumentComment({
    required String docId,
    required String authorName,
    required String authorRole,
    required String message,
  }) {
    final idx = _documents.indexWhere((d) => d.docId == docId);
    if (idx == -1) throw StateError('Document $docId not found');
    final current = _documents[idx];
    final updated = current.copyWith(
      comments: [
        ...current.comments,
        DocumentComment(
          authorName: authorName,
          authorRole: authorRole,
          message: message,
          timestamp: DateTime.now(),
        ),
      ],
      activityTimeline: [
        ...current.activityTimeline,
        'Comment added by $authorName ($authorRole)',
      ],
    );
    _documents[idx] = updated;
    return updated;
  }

  static void recordExternalGuestShare({
    required String businessId,
    required String actorName,
    required String docTitle,
    required String guestUrl,
  }) {
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: actorName,
      businessId: businessId,
      action: 'EXTERNAL_SHARE_CREATED',
      details: 'Generated watermarked guest portal link for "$docTitle": $guestUrl',
    );
  }

  static EnterpriseDocumentRecord approveAndSignDocument({
    required String docId,
    required String signerName,
  }) {
    return AppTelemetryService.traceSync('document_approve', () {
      final idx = _documents.indexWhere((d) => d.docId == docId);
      if (idx == -1) {
        throw StateError('Document $docId not found');
      }
      final current = _documents[idx];
      final now = DateTime.now();
      final nextStep = (current.currentApproverStep + 1).clamp(0, current.approvalChain.length);
      final isFinalApproval = nextStep >= current.approvalChain.length;
      final updated = current.copyWith(
        version: current.version + 1,
        status: isFinalApproval ? 'APPROVED' : 'PENDING_APPROVAL',
        signedBy: signerName,
        signedAt: now,
        currentApproverStep: nextStep,
        versionHistory: [
          ...current.versionHistory,
          DocumentVersionDiff(
            version: current.version + 1,
            author: signerName,
            summaryOfChanges: 'Executive approval & digital signature block stamped (Step $nextStep/${current.approvalChain.length})',
            timestamp: now,
          ),
        ],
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
