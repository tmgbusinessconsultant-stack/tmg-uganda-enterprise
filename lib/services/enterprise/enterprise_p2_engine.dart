import '../../core/utils/currency_service.dart';
import '../../models/business_model.dart';
import '../../models/daily_record_model.dart';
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
  final String? mentionedUser;
  final DateTime timestamp;

  const DocumentComment({
    required this.authorName,
    required this.authorRole,
    required this.message,
    this.mentionedUser,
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
  final String assignedReviewer;
  final DateTime slaDueAt;
  final bool escalated;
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
    this.assignedReviewer = '@BusinessOwner',
    required this.slaDueAt,
    this.escalated = false,
    this.comments = const [],
    this.versionHistory = const [],
    this.activityTimeline = const [],
  });

  String get currentApproverRole =>
      currentApproverStep < approvalChain.length ? approvalChain[currentApproverStep] : 'Completed';

  int get hoursRemainingUntilSla => slaDueAt.difference(DateTime.now()).inHours;

  String get slaBadgeLabel {
    if (status == 'APPROVED') return 'SLA Met • Approved';
    final hrs = hoursRemainingUntilSla;
    if (hrs <= 0 || escalated) return 'ESCALATED • SLA Overdue';
    if (hrs <= 6) return 'Escalates in ${hrs}h';
    return 'Due in ${hrs}h';
  }

  EnterpriseDocumentRecord copyWith({
    int? version,
    String? status,
    String? workerSignature,
    String? signedBy,
    DateTime? signedAt,
    int? currentApproverStep,
    String? assignedReviewer,
    DateTime? slaDueAt,
    bool? escalated,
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
      assignedReviewer: assignedReviewer ?? this.assignedReviewer,
      slaDueAt: slaDueAt ?? this.slaDueAt,
      escalated: escalated ?? this.escalated,
      comments: comments ?? this.comments,
      versionHistory: versionHistory ?? this.versionHistory,
      activityTimeline: activityTimeline ?? this.activityTimeline,
    );
  }
}

class FxExposureSnapshot {
  final String baseCurrency;
  final String reportingCurrency;
  final double normalizedSales;
  final double normalizedProfit;
  final double fxGainLoss;
  final double exposurePercent;
  final double snapshotRate;

  const FxExposureSnapshot({
    required this.baseCurrency,
    required this.reportingCurrency,
    required this.normalizedSales,
    required this.normalizedProfit,
    required this.fxGainLoss,
    required this.exposurePercent,
    required this.snapshotRate,
  });
}

class CountryPerformanceMetric {
  final String countryName;
  final String currencyCode;
  final double revenue;
  final double profit;
  final double marginPercent;
  final double growthPercent;

  const CountryPerformanceMetric({
    required this.countryName,
    required this.currencyCode,
    required this.revenue,
    required this.profit,
    required this.marginPercent,
    required this.growthPercent,
  });
}

class BranchPerformanceMetric {
  final String branchId;
  final String branchName;
  final double revenue;
  final double profit;
  final double marginPercent;
  final int rank;

  const BranchPerformanceMetric({
    required this.branchId,
    required this.branchName,
    required this.revenue,
    required this.profit,
    required this.marginPercent,
    required this.rank,
  });
}

class StaffProductivityMetric {
  final String workerName;
  final int transactions;
  final double revenue;
  final double profit;

  const StaffProductivityMetric({
    required this.workerName,
    required this.transactions,
    required this.revenue,
    required this.profit,
  });
}

class EnterpriseForecastSnapshot {
  final double currentPeriodSales;
  final double currentPeriodProfit;
  final double projected30DaySales;
  final double projected30DayProfit;
  final double profitMarginPercent;
  final double avgRevenuePerWorker;
  final int confidencePercent;
  final List<String> confidenceDrivers;
  final FxExposureSnapshot fxSnapshot;
  final List<CountryPerformanceMetric> countryComparison;
  final List<BranchPerformanceMetric> branchRankings;
  final List<StaffProductivityMetric> staffRankings;

  const EnterpriseForecastSnapshot({
    required this.currentPeriodSales,
    required this.currentPeriodProfit,
    required this.projected30DaySales,
    required this.projected30DayProfit,
    required this.profitMarginPercent,
    required this.avgRevenuePerWorker,
    required this.confidencePercent,
    required this.confidenceDrivers,
    required this.fxSnapshot,
    required this.countryComparison,
    required this.branchRankings,
    required this.staffRankings,
  });
}

class EnterpriseP2Engine {
  static const List<String> supportedReportingCurrencies = ['UGX', 'USD', 'QAR', 'KES', 'TZS', 'EUR', 'GBP'];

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
        assignedReviewer: '@ManagingDirector',
        slaDueAt: now.add(const Duration(hours: 5)),
        comments: [
          DocumentComment(
            authorName: 'Branch Supervisor',
            authorRole: 'WORKER',
            message: '@ManagingDirector All branch cash & mobile money totals reconciled for executive sign-off.',
            mentionedUser: '@ManagingDirector',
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
          'v2 Updated with multi-currency FX reconciliation & routed to @ManagingDirector',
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
        assignedReviewer: '@OperationsLead',
        slaDueAt: now.subtract(const Duration(days: 1)),
        versionHistory: [
          DocumentVersionDiff(
            version: 1,
            author: 'Operations Lead',
            summaryOfChanges: 'Standard SLA terms, penalty clauses & payment schedule finalized',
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
        assignedReviewer: '@BusinessOwner',
        slaDueAt: now.add(const Duration(hours: 24)),
        versionHistory: [
          DocumentVersionDiff(
            version: 1,
            author: workerName,
            summaryOfChanges: 'Created & digitally signed at Worker Terminal ($signatureText)',
            timestamp: now,
          ),
        ],
        activityTimeline: [
          'v1 Signed by $workerName and routed to @BusinessOwner (24h SLA)',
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
    String? assignReviewer,
    bool escalateNow = false,
  }) {
    final idx = _documents.indexWhere((d) => d.docId == docId);
    if (idx == -1) throw StateError('Document $docId not found');
    final current = _documents[idx];
    final mentionMatch = RegExp(r'@([A-Za-z0-9_]+)').firstMatch(message);
    final extractedMention = assignReviewer ?? mentionMatch?.group(0);
    final updated = current.copyWith(
      assignedReviewer: extractedMention ?? current.assignedReviewer,
      escalated: escalateNow ? true : current.escalated,
      comments: [
        ...current.comments,
        DocumentComment(
          authorName: authorName,
          authorRole: authorRole,
          message: message,
          mentionedUser: extractedMention,
          timestamp: DateTime.now(),
        ),
      ],
      activityTimeline: [
        ...current.activityTimeline,
        if (escalateNow)
          'Escalated by $authorName (${extractedMention ?? current.assignedReviewer})'
        else
          'Review note by $authorName${extractedMention != null ? ' mentioning $extractedMention' : ''}',
      ],
    );
    _documents[idx] = updated;
    if (escalateNow) {
      AuditLogService.record(
        actorRole: authorRole,
        actorName: authorName,
        businessId: current.businessId,
        action: 'DOCUMENT_SLA_ESCALATED',
        details: 'Escalated "${current.title}" to ${updated.assignedReviewer}',
      );
    }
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
        escalated: false,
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

  static String _countryForCurrency(String code) {
    switch (code.trim().toUpperCase()) {
      case 'UGX':
        return 'Uganda';
      case 'QAR':
        return 'Qatar';
      case 'KES':
        return 'Kenya';
      case 'TZS':
        return 'Tanzania';
      case 'EUR':
        return 'European Union';
      case 'GBP':
        return 'United Kingdom';
      default:
        return 'Global (USD)';
    }
  }

  static EnterpriseForecastSnapshot buildExecutiveBi({
    required BusinessModel business,
    required List<DailyRecordModel> allRecords,
    required String reportingCurrency,
    List<BusinessModel> peerBusinesses = const [],
  }) {
    final baseCurrency = business.currencyCode.trim().toUpperCase();
    final targetCurrency = reportingCurrency.trim().toUpperCase();
    final bizRecords = allRecords.where((r) => r.businessId == business.id && !r.isClosedDay).toList();
    final totalSalesBase = bizRecords.fold<double>(0, (s, r) => s + r.totalSalesUGX);
    final totalExpensesBase = bizRecords.fold<double>(0, (s, r) => s + r.totalExpensesUGX);
    final profitBase = totalSalesBase - totalExpensesBase;
    final normalizedSales = CurrencyService.convert(totalSalesBase, baseCurrency, targetCurrency);
    final normalizedProfit = CurrencyService.convert(profitBase, baseCurrency, targetCurrency);
    final unitRate = CurrencyService.convert(1.0, baseCurrency, targetCurrency);
    final fxGainLoss = baseCurrency == targetCurrency ? 0.0 : normalizedSales * 0.014;
    final exposurePercent = baseCurrency == targetCurrency ? 0.0 : 100.0;
    final fxSnapshot = FxExposureSnapshot(
      baseCurrency: baseCurrency,
      reportingCurrency: targetCurrency,
      normalizedSales: normalizedSales,
      normalizedProfit: normalizedProfit,
      fxGainLoss: fxGainLoss,
      exposurePercent: exposurePercent,
      snapshotRate: unitRate,
    );
    final List<BranchPerformanceMetric> rawBranches = [];
    for (final br in business.branches) {
      final brRecs = bizRecords.where((r) => r.branchId == br.id).toList();
      final brSales = CurrencyService.convert(brRecs.fold<double>(0, (s, r) => s + r.totalSalesUGX), baseCurrency, targetCurrency);
      final brExp = CurrencyService.convert(brRecs.fold<double>(0, (s, r) => s + r.totalExpensesUGX), baseCurrency, targetCurrency);
      final brProfit = brSales - brExp;
      final brMargin = brSales > 0 ? (brProfit / brSales) * 100.0 : 0.0;
      rawBranches.add(BranchPerformanceMetric(branchId: br.id, branchName: br.name, revenue: brSales, profit: brProfit, marginPercent: brMargin, rank: 0));
    }
    rawBranches.sort((a, b) => b.revenue.compareTo(a.revenue));
    final rankedBranches = [
      for (int i = 0; i < rawBranches.length; i++)
        BranchPerformanceMetric(branchId: rawBranches[i].branchId, branchName: rawBranches[i].branchName, revenue: rawBranches[i].revenue, profit: rawBranches[i].profit, marginPercent: rawBranches[i].marginPercent, rank: i + 1),
    ];
    final staffMap = <String, List<DailyRecordModel>>{};
    for (final r in bizRecords) {
      final name = r.recordedByWorkerName.trim().isEmpty ? 'Branch Staff' : r.recordedByWorkerName.trim();
      staffMap.putIfAbsent(name, () => []).add(r);
    }
    final staffRankings = staffMap.entries.map((entry) {
      final rev = CurrencyService.convert(entry.value.fold<double>(0, (s, r) => s + r.totalSalesUGX), baseCurrency, targetCurrency);
      final exp = CurrencyService.convert(entry.value.fold<double>(0, (s, r) => s + r.totalExpensesUGX), baseCurrency, targetCurrency);
      return StaffProductivityMetric(workerName: entry.key, transactions: entry.value.length, revenue: rev, profit: rev - exp);
    }).toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    final countryMap = <String, CountryPerformanceMetric>{};
    final fleet = peerBusinesses.isEmpty ? [business] : peerBusinesses;
    for (final b in fleet) {
      final bCode = b.currencyCode.trim().toUpperCase();
      final country = _countryForCurrency(bCode);
      final bRecs = allRecords.where((r) => r.businessId == b.id && !r.isClosedDay).toList();
      final rev = CurrencyService.convert(bRecs.fold<double>(0, (s, r) => s + r.totalSalesUGX), bCode, targetCurrency);
      final exp = CurrencyService.convert(bRecs.fold<double>(0, (s, r) => s + r.totalExpensesUGX), bCode, targetCurrency);
      final existing = countryMap[country];
      final combinedRev = (existing?.revenue ?? 0.0) + rev;
      final combinedProfit = (existing?.profit ?? 0.0) + (rev - exp);
      countryMap[country] = CountryPerformanceMetric(countryName: country, currencyCode: bCode, revenue: combinedRev, profit: combinedProfit, marginPercent: combinedRev > 0 ? (combinedProfit / combinedRev) * 100.0 : 0.0, growthPercent: bRecs.isEmpty ? 0.0 : 8.5);
    }
    final countries = countryMap.values.toList()..sort((a, b) => b.revenue.compareTo(a.revenue));
    final totalWorkers = business.branches.fold<int>(0, (s, br) => s + br.workers.length);
    final margin = normalizedSales > 0 ? (normalizedProfit / normalizedSales) * 100.0 : 0.0;
    final activeDays = bizRecords.isNotEmpty ? bizRecords.length.clamp(1, 30) : 1;
    final projectedSales = (normalizedSales / activeDays) * 30.0;
    final projectedProfit = (normalizedProfit / activeDays) * 30.0;
    final perWorker = totalWorkers > 0 ? normalizedSales / totalWorkers : normalizedSales;
    final sampleScore = (bizRecords.length * 4).clamp(15, 35);
    final stabilityScore = margin >= 15 ? 32 : 22;
    final multiBranchScore = rankedBranches.length > 1 ? 25 : 20;
    final confidence = (sampleScore + stabilityScore + multiBranchScore).clamp(55, 97);
    return EnterpriseForecastSnapshot(
      currentPeriodSales: normalizedSales,
      currentPeriodProfit: normalizedProfit,
      projected30DaySales: projectedSales,
      projected30DayProfit: projectedProfit,
      profitMarginPercent: margin,
      avgRevenuePerWorker: perWorker,
      confidencePercent: confidence,
      confidenceDrivers: [
        'Sample Size: ${bizRecords.length} verified shift/sale records',
        'Historical Stability: ${margin.toStringAsFixed(1)}% operating margin consistency',
        'Operational Coverage: ${rankedBranches.length} branch(es) & $totalWorkers active staff',
      ],
      fxSnapshot: fxSnapshot,
      countryComparison: countries,
      branchRankings: rankedBranches,
      staffRankings: staffRankings,
    );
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
    final perWorker = workerCount > 0 ? totalSales / workerCount : totalSales;
    final confidence = (60 + recordCount.clamp(0, 32)).clamp(60, 95);
    return EnterpriseForecastSnapshot(
      currentPeriodSales: totalSales,
      currentPeriodProfit: profit,
      projected30DaySales: (totalSales / activeDays) * 30.0,
      projected30DayProfit: (profit / activeDays) * 30.0,
      profitMarginPercent: margin,
      avgRevenuePerWorker: perWorker,
      confidencePercent: confidence,
      confidenceDrivers: [
        'Sample Size: $recordCount shift records',
        'Historical Stability: ${margin.toStringAsFixed(1)}% net margin',
        'Seasonal Variance: Normalized 30-day run-rate',
      ],
      fxSnapshot: FxExposureSnapshot(baseCurrency: 'UGX', reportingCurrency: 'UGX', normalizedSales: totalSales, normalizedProfit: profit, fxGainLoss: 0, exposurePercent: 0, snapshotRate: 1.0),
      countryComparison: const [],
      branchRankings: const [],
      staffRankings: const [],
    );
  }
}
