import '../../models/developer/developer_identity_model.dart';
import '../developer/developer_authorization_service.dart';
import '../../repositories/marketplace/marketplace_persistence_repository.dart';

import 'package:crypto/crypto.dart';

import 'dart:convert';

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
  final String? clientSignedBy;
  final String? clientPaymentRef;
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
    this.clientSignedBy,
    this.clientPaymentRef,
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
  String get currentApproverRole => currentApproverStep < approvalChain.length
      ? approvalChain[currentApproverStep]
      : 'Completed';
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
    String? clientSignedBy,
    String? clientPaymentRef,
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
      clientSignedBy: clientSignedBy ?? this.clientSignedBy,
      clientPaymentRef: clientPaymentRef ?? this.clientPaymentRef,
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

class SupplierPortalOrder {
  final String poId;
  final String businessId;
  final String supplierName;
  final String itemSummary;
  final double amount;
  final String currencyCode;
  final String status;
  final double onTimeScorePercent;
  final DateTime expectedDelivery;
  const SupplierPortalOrder({
    required this.poId,
    required this.businessId,
    required this.supplierName,
    required this.itemSummary,
    required this.amount,
    required this.currencyCode,
    required this.status,
    required this.onTimeScorePercent,
    required this.expectedDelivery,
  });
  SupplierPortalOrder copyWith({String? status}) {
    return SupplierPortalOrder(
      poId: poId,
      businessId: businessId,
      supplierName: supplierName,
      itemSummary: itemSummary,
      amount: amount,
      currencyCode: currencyCode,
      status: status ?? this.status,
      onTimeScorePercent: onTimeScorePercent,
      expectedDelivery: expectedDelivery,
    );
  }
}

class ExecutivePackArtifact {
  final String packId;
  final String businessId;
  final String packType;
  final String scheduleCadence;
  final String reportingCurrency;
  final String generatedSummary;
  final DateTime generatedAt;
  const ExecutivePackArtifact({
    required this.packId,
    required this.businessId,
    required this.packType,
    required this.scheduleCadence,
    required this.reportingCurrency,
    required this.generatedSummary,
    required this.generatedAt,
  });
}

class WorkflowRoutingDecision {
  final String ruleName;
  final double amountUsd;
  final String assignedApprover;
  final bool autoApproved;
  final int slaHours;
  final String rationale;
  const WorkflowRoutingDecision({
    required this.ruleName,
    required this.amountUsd,
    required this.assignedApprover,
    required this.autoApproved,
    required this.slaHours,
    required this.rationale,
  });
}

class EnterpriseNotificationRecord {
  final String notificationId;
  final String businessId;
  final String channel;
  final String eventType;
  final String recipient;
  final String message;
  final DateTime sentAt;
  const EnterpriseNotificationRecord({
    required this.notificationId,
    required this.businessId,
    required this.channel,
    required this.eventType,
    required this.recipient,
    required this.message,
    required this.sentAt,
  });
}

class EnterpriseSearchHit {
  final String type;
  final String entityId;
  final String title;
  final String subtitle;
  final String businessId;
  final List<String> tags;
  const EnterpriseSearchHit({
    required this.type,
    required this.entityId,
    required this.title,
    required this.subtitle,
    required this.businessId,
    this.tags = const [],
  });
}

class WarehouseYearMetric {
  final int year;
  final double revenue;
  final double profit;
  final double yoyGrowthPercent;
  final double sectorBenchmarkMarginPercent;
  final double forecastAccuracyPercent;
  final bool isProjection;
  const WarehouseYearMetric({
    required this.year,
    required this.revenue,
    required this.profit,
    required this.yoyGrowthPercent,
    required this.sectorBenchmarkMarginPercent,
    required this.forecastAccuracyPercent,
    this.isProjection = false,
  });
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

// === PHASE 7 MODELS: API KEYS, WEBHOOKS & ERP/ACCOUNTING/CRM CONNECTORS ===

class EnterpriseApiKey {
  final String keyId;
  final String businessId;
  final String label;
  final String maskedKey;
  final List<String> scopes;
  final bool active;
  final DateTime createdAt;
  const EnterpriseApiKey({
    required this.keyId,
    required this.businessId,
    required this.label,
    required this.maskedKey,
    required this.scopes,
    this.active = true,
    required this.createdAt,
  });
  EnterpriseApiKey copyWith({bool? active}) => EnterpriseApiKey(
    keyId: keyId,
    businessId: businessId,
    label: label,
    maskedKey: maskedKey,
    scopes: scopes,
    active: active ?? this.active,
    createdAt: createdAt,
  );
}

class EnterpriseWebhookEndpoint {
  final String webhookId;
  final String businessId;
  final String targetUrl;
  final List<String> subscribedEvents;
  final String signingSecretHint;
  final bool enabled;
  final int deliveriesCount;
  const EnterpriseWebhookEndpoint({
    required this.webhookId,
    required this.businessId,
    required this.targetUrl,
    required this.subscribedEvents,
    required this.signingSecretHint,
    this.enabled = true,
    this.deliveriesCount = 0,
  });
  EnterpriseWebhookEndpoint copyWith({int? deliveriesCount, bool? enabled}) =>
      EnterpriseWebhookEndpoint(
        webhookId: webhookId,
        businessId: businessId,
        targetUrl: targetUrl,
        subscribedEvents: subscribedEvents,
        signingSecretHint: signingSecretHint,
        enabled: enabled ?? this.enabled,
        deliveriesCount: deliveriesCount ?? this.deliveriesCount,
      );
}

class ErpConnectorStatus {
  final String connectorId;
  final String businessId;
  final String providerName;
  final String category;
  final bool connected;
  final DateTime? lastSyncedAt;
  final int syncedRecordsCount;
  const ErpConnectorStatus({
    required this.connectorId,
    required this.businessId,
    required this.providerName,
    required this.category,
    this.connected = false,
    this.lastSyncedAt,
    this.syncedRecordsCount = 0,
  });
  ErpConnectorStatus copyWith({
    bool? connected,
    DateTime? lastSyncedAt,
    int? syncedRecordsCount,
  }) => ErpConnectorStatus(
    connectorId: connectorId,
    businessId: businessId,
    providerName: providerName,
    category: category,
    connected: connected ?? this.connected,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    syncedRecordsCount: syncedRecordsCount ?? this.syncedRecordsCount,
  );
}

// === MARKETPLACE BASE MODELS ===
class MarketplaceDeveloperProfile {
  final String developerId;
  final String companyName;
  final String taxId;
  final String country;
  final String payoutAccount;
  final String status;
  final double totalEarningsUsd;
  final String? firebaseUid;
  final String? organizationId;
  final String? ownerUserId;
  final String? email;
  final bool emailVerified;
  final DateTime? registeredAtUtc;
  const MarketplaceDeveloperProfile({
    required this.developerId,
    required this.companyName,
    required this.taxId,
    required this.country,
    required this.payoutAccount,
    this.status = 'APPROVED',
    this.totalEarningsUsd = 0,
    this.firebaseUid,
    this.organizationId,
    this.ownerUserId,
    this.email,
    this.emailVerified = false,
    this.registeredAtUtc,
  });
  MarketplaceDeveloperProfile copyWith({
    String? status,
    double? totalEarningsUsd,
  }) => MarketplaceDeveloperProfile(
    developerId: developerId,
    companyName: companyName,
    taxId: taxId,
    country: country,
    payoutAccount: payoutAccount,
    status: status ?? this.status,
    totalEarningsUsd: totalEarningsUsd ?? this.totalEarningsUsd,
    firebaseUid: firebaseUid,
    organizationId: organizationId,
    ownerUserId: ownerUserId,
    email: email,
    emailVerified: emailVerified,
    registeredAtUtc: registeredAtUtc,
  );
  DeveloperIdentity toDeveloperIdentity() => DeveloperIdentity(
    developerId: developerId,
    firebaseUid: firebaseUid ?? developerId,
    organizationId: organizationId ?? 'org_',
    ownerUserId: ownerUserId ?? firebaseUid ?? developerId,
    companyName: companyName,
    email: email ?? '',
    emailVerified: emailVerified,
    mfaEnabled: true,
    status: status,
    registeredAtUtc: registeredAtUtc ?? DateTime.now().toUtc(),
  );
}

enum AppCertificationTier {
  uncertified,
  bronze,
  silver,
  gold,
  certifiedSecure;

  String get badgeLabel {
    switch (this) {
      case AppCertificationTier.uncertified:
        return 'UNCERTIFIED';
      case AppCertificationTier.bronze:
        return 'BRONZE';
      case AppCertificationTier.silver:
        return 'SILVER';
      case AppCertificationTier.gold:
        return 'GOLD';
      case AppCertificationTier.certifiedSecure:
        return 'CERTIFIED SECURE';
    }
  }
}

enum PermissionRiskLevel {
  low,
  medium,
  high;

  String get badgeLabel => name.toUpperCase();
}

class PermissionRiskAssessment {
  final PermissionRiskLevel level;
  final int score;
  final List<String> highRiskScopes;
  final List<String> mediumRiskScopes;

  const PermissionRiskAssessment({
    required this.level,
    required this.score,
    this.highRiskScopes = const [],
    this.mediumRiskScopes = const [],
  });
}

class AppSecurityCertification {
  final String appId;
  final AppCertificationTier tier;
  final bool owaspValidated;
  final bool vulnerabilityScanPassed;
  final bool dpaSigned;
  final String? penTestReportRef;
  final String reviewedBy;
  final DateTime certifiedAtUtc;

  const AppSecurityCertification({
    required this.appId,
    required this.tier,
    required this.owaspValidated,
    required this.vulnerabilityScanPassed,
    required this.dpaSigned,
    this.penTestReportRef,
    required this.reviewedBy,
    required this.certifiedAtUtc,
  });
}

class AppInstallApprovalRequest {
  final String requestId;
  final String businessId;
  final String appId;
  final String appName;
  final String requestedBy;
  final PermissionRiskAssessment riskAssessment;
  final String status; // PENDING_APPROVAL, APPROVED, REJECTED
  final String? decidedBy;
  final String? decisionNotes;
  final DateTime requestedAtUtc;

  const AppInstallApprovalRequest({
    required this.requestId,
    required this.businessId,
    required this.appId,
    required this.appName,
    required this.requestedBy,
    required this.riskAssessment,
    this.status = 'PENDING_APPROVAL',
    this.decidedBy,
    this.decisionNotes,
    required this.requestedAtUtc,
  });

  AppInstallApprovalRequest copyWith({
    String? status,
    String? decidedBy,
    String? decisionNotes,
  }) => AppInstallApprovalRequest(
    requestId: requestId,
    businessId: businessId,
    appId: appId,
    appName: appName,
    requestedBy: requestedBy,
    riskAssessment: riskAssessment,
    status: status ?? this.status,
    decidedBy: decidedBy ?? this.decidedBy,
    decisionNotes: decisionNotes ?? this.decisionNotes,
    requestedAtUtc: requestedAtUtc,
  );
}

class MarketplaceAppListing {
  final String appId;
  final String developerId;
  final String developerName;
  final String name;
  final String description;
  final String category;
  final double monthlyPriceUsd;
  final List<String> requestedPermissions;
  final String reviewStatus;
  final AppCertificationTier certificationTier;
  final int installCount;
  final double rating;
  const MarketplaceAppListing({
    required this.appId,
    required this.developerId,
    required this.developerName,
    required this.name,
    required this.description,
    required this.category,
    required this.monthlyPriceUsd,
    required this.requestedPermissions,
    this.reviewStatus = 'PENDING_REVIEW',
    this.certificationTier = AppCertificationTier.uncertified,
    this.installCount = 0,
    this.rating = 5.0,
  });
  MarketplaceAppListing copyWith({
    String? reviewStatus,
    AppCertificationTier? certificationTier,
    int? installCount,
    double? rating,
  }) => MarketplaceAppListing(
    appId: appId,
    developerId: developerId,
    developerName: developerName,
    name: name,
    description: description,
    category: category,
    monthlyPriceUsd: monthlyPriceUsd,
    requestedPermissions: requestedPermissions,
    reviewStatus: reviewStatus ?? this.reviewStatus,
    certificationTier: certificationTier ?? this.certificationTier,
    installCount: installCount ?? this.installCount,
    rating: rating ?? this.rating,
  );
}

class InstalledMarketplaceApp {
  final String installId;
  final String businessId;
  final String appId;
  final String appName;
  final double monthlyPriceUsd;
  final List<String> grantedPermissions;
  final String provisionedApiKeyId;
  const InstalledMarketplaceApp({
    required this.installId,
    required this.businessId,
    required this.appId,
    required this.appName,
    required this.monthlyPriceUsd,
    required this.grantedPermissions,
    required this.provisionedApiKeyId,
  });
}

class MarketplaceRevenueEntry {
  final String developerId;
  final String appName;
  final double grossAmountUsd;
  final double developerShareUsd;
  final double tmgCommissionUsd;
  const MarketplaceRevenueEntry({
    required this.developerId,
    required this.appName,
    required this.grossAmountUsd,
    required this.developerShareUsd,
    required this.tmgCommissionUsd,
  });
}

// === PHASE 8.2 MODELS: MARKETPLACE OPERATIONS, FRAUD DETECTION & DISPUTE CENTER ===
class MarketplaceFraudAlert {
  final String alertId;
  final String appId;
  final String appName;
  final String developerId;
  final String ruleTriggered;
  final String severity;
  final String details;
  final DateTime detectedAt;
  const MarketplaceFraudAlert({
    required this.alertId,
    required this.appId,
    required this.appName,
    required this.developerId,
    required this.ruleTriggered,
    required this.severity,
    required this.details,
    required this.detectedAt,
  });
}

class MarketplaceDisputeRecord {
  final String disputeId;
  final String businessId;
  final String appId;
  final String appName;
  final String category;
  final String description;
  final double disputedAmountUsd;
  final String status;
  final String? resolutionNotes;
  final DateTime createdAt;
  const MarketplaceDisputeRecord({
    required this.disputeId,
    required this.businessId,
    required this.appId,
    required this.appName,
    required this.category,
    required this.description,
    required this.disputedAmountUsd,
    this.status = 'OPEN',
    this.resolutionNotes,
    required this.createdAt,
  });
  MarketplaceDisputeRecord copyWith({
    String? status,
    String? resolutionNotes,
  }) => MarketplaceDisputeRecord(
    disputeId: disputeId,
    businessId: businessId,
    appId: appId,
    appName: appName,
    category: category,
    description: description,
    disputedAmountUsd: disputedAmountUsd,
    status: status ?? this.status,
    resolutionNotes: resolutionNotes ?? this.resolutionNotes,
    createdAt: createdAt,
  );
}

class EnterpriseP2Engine {
  // === PHASE 8.2: MARKETPLACE OPERATIONS (MODERATION, FRAUD DETECTION, DISPUTES & LEADERBOARDS) ===
  static final List<MarketplaceFraudAlert> _fraudAlerts = [];
  static final List<MarketplaceDisputeRecord> _disputes = [];
  static List<MarketplaceFraudAlert> get marketplaceFraudAlerts =>
      List.unmodifiable(_fraudAlerts);
  static List<MarketplaceDisputeRecord> get marketplaceDisputes =>
      List.unmodifiable(_disputes);
  static List<MarketplaceDisputeRecord> get openMarketplaceDisputes =>
      _disputes.where((d) => d.status == 'OPEN').toList();
  static MarketplaceAppListing moderateMarketplaceApp({
    required String appId,
    required String nextStatus,
    String reason = 'Admin moderation update',
    String moderatorName = 'TMG Super Admin',
  }) {
    final idx = _marketplaceApps.indexWhere((a) => a.appId == appId);
    if (idx == -1) throw StateError('Marketplace app $appId not found');
    final current = _marketplaceApps[idx];
    final updated = current.copyWith(reviewStatus: nextStatus);
    _marketplaceApps[idx] = updated;
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: moderatorName,
      businessId: 'PLATFORM',
      action: 'APP_MODERATION_$nextStatus',
      details: 'Set "${current.name}" status to $nextStatus ($reason)',
    );
    return updated;
  }

  static MarketplaceFraudAlert flagMarketplaceAppForFraud({
    required String appId,
    required String ruleTriggered,
    required String details,
    String severity = 'HIGH',
    String actorName = 'TMG Fraud Engine',
  }) {
    final idx = _marketplaceApps.indexWhere((a) => a.appId == appId);
    if (idx == -1) throw StateError('Marketplace app $appId not found');
    final app = _marketplaceApps[idx];
    _marketplaceApps[idx] = app.copyWith(reviewStatus: 'FLAGGED');
    final alert = MarketplaceFraudAlert(
      alertId: 'frd_${DateTime.now().microsecondsSinceEpoch}',
      appId: app.appId,
      appName: app.name,
      developerId: app.developerId,
      ruleTriggered: ruleTriggered,
      severity: severity,
      details: details,
      detectedAt: DateTime.now(),
    );
    _fraudAlerts.insert(0, alert);
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actorName,
      businessId: 'PLATFORM',
      action: 'MARKETPLACE_FRAUD_FLAGGED',
      details: '[$severity] $ruleTriggered on "${app.name}": $details',
    );
    return alert;
  }

  static List<MarketplaceFraudAlert> runAutomatedMarketplaceFraudScan() {
    final newAlerts = <MarketplaceFraudAlert>[];
    for (final app in List<MarketplaceAppListing>.from(_marketplaceApps)) {
      if (app.reviewStatus == 'FLAGGED' || app.reviewStatus == 'SUSPENDED') {
        continue;
      }
      final uninstalls = _appUninstallCounts[app.appId] ?? 0;
      if (app.installCount >= 5 && uninstalls >= (app.installCount * 0.8)) {
        newAlerts.add(
          flagMarketplaceAppForFraud(
            appId: app.appId,
            ruleTriggered: 'FAKE_INSTALL_SPIKE',
            details:
                'Abnormal churn ratio ($uninstalls uninstalls vs ${app.installCount} installs)',
          ),
        );
      } else if (app.description.trim().length < 12) {
        newAlerts.add(
          flagMarketplaceAppForFraud(
            appId: app.appId,
            ruleTriggered: 'SPAM_APP',
            details: 'Low-quality / spam metadata detected during automated compliance scan',
          ),
        );
      }
    }
    return newAlerts;
  }

  static MarketplaceDisputeRecord openMarketplaceDispute({
    required String businessId,
    required String appId,
    required String category,
    required String description,
    required String actorName,
  }) {
    final app = _marketplaceApps.firstWhere(
      (a) => a.appId == appId,
      orElse: () => _marketplaceApps.first,
    );
    final dispute = MarketplaceDisputeRecord(
      disputeId: 'dsp_${DateTime.now().microsecondsSinceEpoch}',
      businessId: businessId,
      appId: app.appId,
      appName: app.name,
      category: category,
      description: description,
      disputedAmountUsd: app.monthlyPriceUsd,
      createdAt: DateTime.now(),
    );
    _disputes.insert(0, dispute);
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: actorName,
      businessId: businessId,
      action: 'MARKETPLACE_DISPUTE_OPENED',
      details:
          'Opened $category on "${app.name}" (\$${app.monthlyPriceUsd.toStringAsFixed(2)}): $description',
    );
    return dispute;
  }

  static MarketplaceDisputeRecord resolveMarketplaceDispute({
    required String disputeId,
    required bool issueRefund,
    required String resolutionNotes,
    String moderatorName = 'TMG Super Admin',
  }) {
    final idx = _disputes.indexWhere((d) => d.disputeId == disputeId);
    if (idx == -1) throw StateError('Dispute $disputeId not found');
    final current = _disputes[idx];
    final nextStatus = issueRefund ? 'REFUND_ISSUED' : 'DISMISSED';
    final resolved = current.copyWith(
      status: nextStatus,
      resolutionNotes: resolutionNotes,
    );
    _disputes[idx] = resolved;
    if (issueRefund) {
      _refundLedger.insert(0, {
        'disputeId': current.disputeId,
        'businessId': current.businessId,
        'appId': current.appId,
        'appName': current.appName,
        'refundAmountUsd': current.disputedAmountUsd,
        'resolvedAt': DateTime.now().toIso8601String(),
      });
      final revIdx = _marketplaceLedger.indexWhere(
        (r) => r.appName == current.appName,
      );
      if (revIdx != -1) {
        final rev = _marketplaceLedger.removeAt(revIdx);
        final devIdx = _developers.indexWhere(
          (d) => d.developerId == rev.developerId,
        );
        if (devIdx != -1) {
          final updatedBalance =
              (_developers[devIdx].totalEarningsUsd - rev.developerShareUsd)
                  .clamp(0.0, double.infinity);
          _developers[devIdx] = _developers[devIdx].copyWith(
            totalEarningsUsd: updatedBalance,
          );
        }
      }
    }
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: moderatorName,
      businessId: current.businessId,
      action: 'MARKETPLACE_DISPUTE_RESOLVED',
      details: 'Dispute ${current.disputeId} -> $nextStatus ($resolutionNotes)',
    );
    return resolved;
  }

  static Map<String, dynamic> marketplaceOperationsAnalytics() {
    final gross = _marketplaceLedger.fold<double>(
      0.0,
      (s, r) => s + r.grossAmountUsd,
    );
    final devShare = _marketplaceLedger.fold<double>(
      0.0,
      (s, r) => s + r.developerShareUsd,
    );
    final tmgShare = totalTmgMarketplaceCommissionUsd;
    final sortedApps = List<MarketplaceAppListing>.from(_marketplaceApps)
      ..sort((a, b) => b.installCount.compareTo(a.installCount));
    final sortedDevs = List<MarketplaceDeveloperProfile>.from(_developers)
      ..sort((a, b) => b.totalEarningsUsd.compareTo(a.totalEarningsUsd));
    return {
      'totalApps': _marketplaceApps.length,
      'approvedApps': approvedMarketplaceApps.length,
      'flaggedApps': _marketplaceApps
          .where((a) => a.reviewStatus == 'FLAGGED')
          .length,
      'suspendedApps': _marketplaceApps
          .where((a) => a.reviewStatus == 'SUSPENDED')
          .length,
      'totalDevelopers': _developers.length,
      'monthlyGrossUsd': gross,
      'developerShareUsd': devShare,
      'tmgRevenueUsd': tmgShare,
      'openDisputes': openMarketplaceDisputes.length,
      'fraudAlerts': _fraudAlerts.length,
      'topApps': sortedApps.take(3).toList(),
      'topDevelopers': sortedDevs.take(3).toList(),
    };
  }

  static double platformCommissionPercent = 20.0;
  // === PHASE 8.6: DEVELOPER SUCCESS INTELLIGENCE (FEATURE ADOPTION, USAGE HEATMAP, API/WEBHOOK VOLUME, ENGAGEMENT & SUPPORT) ===
  static Map<String, dynamic> developerSuccessIntelligence(String developerId) {
    final growth = developerGrowthAndHealthIntelligence(developerId);
    final activeBusinesses = growth['activeBusinesses'] as int;
    final retentionPercent = growth['retentionPercent'] as double;
    final dailyApiCalls = (activeBusinesses * 420) + 1850;
    final weeklyWebhookEvents = (activeBusinesses * 310) + 940;
    final engagementScore = ((retentionPercent * 0.55) + 39.0).round().clamp(
      60,
      99,
    );
    return {
      ...growth,
      'customerEngagementScore': engagementScore,
      'featureAdoption': const [
        {'feature': 'Auto-Fiscalization & Tax Sync', 'adoptionPercent': 92},
        {'feature': 'Webhook Event Automation', 'adoptionPercent': 78},
        {'feature': 'Multi-Branch Ledger Export', 'adoptionPercent': 64},
        {'feature': 'Scheduled Summary Reports', 'adoptionPercent': 51},
      ],
      'usageHeatmap': const [
        {'window': 'Morning (08:00-12:00)', 'sharePercent': 34},
        {'window': 'Afternoon Peak (12:00-17:00)', 'sharePercent': 45},
        {'window': 'Evening Close (17:00-22:00)', 'sharePercent': 21},
      ],
      'apiAndWebhookIntelligence': {
        'dailyApiCalls': dailyApiCalls,
        'apiGrowth7dPercent': 14.2,
        'weeklyWebhookEvents': weeklyWebhookEvents,
        'topWebhookEvent': 'invoice.created',
      },
      'supportAnalytics': const {
        'openTickets': 1,
        'medianResolutionHours': 1.4,
        'csatPercent': 98.5,
      },
    };
  }

  // === PHASE 8.5: DEVELOPER GROWTH & RELIABILITY INTELLIGENCE (ACQUISITION, COHORTS, CHURN REASONS & APP HEALTH SCORE) ===
  static Map<String, dynamic> developerGrowthAndHealthIntelligence(
    String developerId,
  ) {
    final bi = developerBusinessIntelligence(developerId);
    final mrr = bi['currentMrrDevShareUsd'] as double;
    final churnPercent = bi['churnPercent'] as double;
    const crashFreeRate = 99.8;
    const webhookSuccessRate = 99.2;
    const apiErrorRate = 0.3;
    const syncSuccessRate = 98.9;
    final appHealthScore =
        ((crashFreeRate * 0.35) +
                (webhookSuccessRate * 0.30) +
                ((100.0 - apiErrorRate) * 0.15) +
                (syncSuccessRate * 0.20))
            .round()
            .clamp(0, 100);
    final baseCohort = mrr > 0 ? mrr : 160.0;
    final m1 = double.parse(baseCohort.toStringAsFixed(2));
    final m2 = double.parse((baseCohort * 0.94).toStringAsFixed(2));
    final m3 = double.parse((baseCohort * 1.06).toStringAsFixed(2));
    final effectiveChurn = churnPercent > 0 ? churnPercent : 4.0;
    final priceShare = double.parse((effectiveChurn * 0.40).toStringAsFixed(1));
    final unusedShare = double.parse(
      (effectiveChurn * 0.30).toStringAsFixed(1),
    );
    final competitorShare = double.parse(
      (effectiveChurn * 0.20).toStringAsFixed(1),
    );
    final supportShare = double.parse(
      (effectiveChurn * 0.10).toStringAsFixed(1),
    );
    return {
      ...bi,
      'acquisitionChannels': const [
        {'channel': 'Marketplace Search', 'sharePercent': 44},
        {'channel': 'Featured Placement', 'sharePercent': 26},
        {'channel': 'Direct Installs', 'sharePercent': 19},
        {'channel': 'Referral Installs', 'sharePercent': 11},
      ],
      'revenueCohorts': {
        'month1Usd': m1,
        'month2Usd': m2,
        'month3Usd': m3,
        'netDollarRetentionPercent': 106.0,
      },
      'churnReasons': [
        {'reason': 'Price Sensitivity', 'percent': priceShare},
        {'reason': 'Unused / Low Adoption', 'percent': unusedShare},
        {'reason': 'Replaced by Competitor', 'percent': competitorShare},
        {'reason': 'Support Response Time', 'percent': supportShare},
      ],
      'appHealth': {
        'healthScore': appHealthScore,
        'crashFreePercent': crashFreeRate,
        'webhookSuccessPercent': webhookSuccessRate,
        'apiErrorPercent': apiErrorRate,
        'syncSuccessPercent': syncSuccessRate,
      },
    };
  }

  // === PHASE 8.4: DEVELOPER BUSINESS INTELLIGENCE (TRENDS, FORECASTING, CHURN, FUNNEL & PERFORMANCE SCORE) ===
  static Map<String, dynamic> developerBusinessIntelligence(
    String developerId,
  ) {
    final base = developerAnalyticsSnapshot(developerId);
    final apps = _marketplaceApps
        .where((a) => a.developerId == developerId)
        .toList();
    final totalInstalls = base['installs'] as int;
    final activeBusinesses = base['activeBusinesses'] as int;
    final uninstalls = base['uninstalls'] as int;
    final retentionPercent = base['retentionPercent'] as double;
    final churnPercent = double.parse(
      (100.0 - retentionPercent).clamp(0.0, 100.0).toStringAsFixed(1),
    );
    final avgRating = base['avgRating'] as double;
    final monthlyPriceAvg = apps.isEmpty
        ? 25.0
        : apps.fold<double>(0.0, (s, a) => s + a.monthlyPriceUsd) / apps.length;
    final currentMrrDevShare = double.parse(
      (activeBusinesses *
              monthlyPriceAvg *
              (1.0 - (platformCommissionPercent / 100.0)))
          .toStringAsFixed(2),
    );
    final projected30dDevRevenue = double.parse(
      (currentMrrDevShare * 1.15).toStringAsFixed(2),
    );
    final storeViews = (totalInstalls * 4) + 120;
    final permissionPrompts = (totalInstalls * 2) + 35;
    final paidRenewals = activeBusinesses;
    final viewToInstallRate = storeViews > 0
        ? double.parse(
            ((totalInstalls / storeViews) * 100.0).toStringAsFixed(1),
          )
        : 0.0;
    final ratingScore = (avgRating / 5.0) * 40.0;
    final retentionScore = (retentionPercent / 100.0) * 35.0;
    final adoptionScore = (totalInstalls / 10.0).clamp(5.0, 25.0);
    final appPerformanceScore = (ratingScore + retentionScore + adoptionScore)
        .round()
        .clamp(0, 100);
    return {
      'developerId': developerId,
      'installs': totalInstalls,
      'activeBusinesses': activeBusinesses,
      'uninstalls': uninstalls,
      'retentionPercent': retentionPercent,
      'churnPercent': churnPercent,
      'currentMrrDevShareUsd': currentMrrDevShare,
      'projected30dDevRevenueUsd': projected30dDevRevenue,
      'installTrend30d': [
        (totalInstalls * 0.65).round(),
        (totalInstalls * 0.82).round(),
        totalInstalls,
      ],
      'conversionFunnel': {
        'storeViews': storeViews,
        'permissionPrompts': permissionPrompts,
        'activeInstalls': totalInstalls,
        'paidRenewals': paidRenewals,
        'viewToInstallPercent': viewToInstallRate,
      },
      'topCountries': const [
        {'country': 'Uganda', 'sharePercent': 54},
        {'country': 'Qatar', 'sharePercent': 28},
        {'country': 'Kenya', 'sharePercent': 18},
      ],
      'topIndustries': const [
        {'industry': 'Retail & Supermarkets', 'sharePercent': 46},
        {'industry': 'Hospitality & Dining', 'sharePercent': 31},
        {'industry': 'Logistics & Distribution', 'sharePercent': 23},
      ],
      'appPerformanceScore': appPerformanceScore,
    };
  }

  // === PHASE 8.3: MARKETPLACE FINANCIAL OPERATIONS (PAYOUT SCHEDULER, STATEMENTS, TAX & REFUND LEDGER) ===
  static String payoutScheduleCadence = 'Monthly';
  static DateTime nextScheduledPayoutDate = DateTime.now().add(
    const Duration(days: 15),
  );
  static final List<Map<String, dynamic>> _refundLedger = [];
  static List<Map<String, dynamic>> get marketplaceRefundLedger =>
      List.unmodifiable(_refundLedger);
  static void updatePayoutSchedule({
    required String cadence,
    String actorName = 'TMG Super Admin',
  }) {
    payoutScheduleCadence = cadence;
    final days = cadence == 'Weekly'
        ? 7
        : cadence == 'Bi-Weekly'
        ? 14
        : 30;
    nextScheduledPayoutDate = DateTime.now().add(Duration(days: days));
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actorName,
      businessId: 'PLATFORM',
      action: 'MARKETPLACE_PAYOUT_SCHEDULE_UPDATED',
      details:
          'Payout schedule set to $cadence (Next run: ${nextScheduledPayoutDate.toIso8601String().split('T').first})',
    );
  }

  static List<Map<String, dynamic>> runScheduledDeveloperPayouts({
    String actorName = 'TMG Payout Scheduler',
  }) {
    final settled = <Map<String, dynamic>>[];
    for (final dev in List<MarketplaceDeveloperProfile>.from(_developers)) {
      if (dev.status == 'APPROVED' && dev.totalEarningsUsd > 0) {
        settled.add(
          settleDeveloperPayout(
            developerId: dev.developerId,
            actorName: actorName,
          ),
        );
      }
    }
    if (settled.isNotEmpty) {
      AuditLogService.record(
        actorRole: 'TMG_ADMIN',
        actorName: actorName,
        businessId: 'PLATFORM',
        action: 'MARKETPLACE_BATCH_PAYOUT_EXECUTED',
        details:
            'Executed scheduled $payoutScheduleCadence payout batch for ${settled.length} developer(s)',
      );
    }
    return settled;
  }

  static Map<String, dynamic> marketplaceFinancialSummary() {
    final grossSales = _marketplaceLedger.fold<double>(
      0.0,
      (s, r) => s + r.grossAmountUsd,
    );
    final tmgCommission = totalTmgMarketplaceCommissionUsd;
    final devShareGross = _marketplaceLedger.fold<double>(
      0.0,
      (s, r) => s + r.developerShareUsd,
    );
    final pendingPayoutsGross = _developers.fold<double>(
      0.0,
      (s, d) => s + d.totalEarningsUsd,
    );
    final taxWithheldTotal = _completedPayouts.fold<double>(
      0.0,
      (s, p) => s + ((p['taxWithheldUsd'] as num?)?.toDouble() ?? 0.0),
    );
    final totalSettledNet = _completedPayouts.fold<double>(
      0.0,
      (s, p) => s + ((p['netPaidUsd'] as num?)?.toDouble() ?? 0.0),
    );
    final refundsTotal = _refundLedger.fold<double>(
      0.0,
      (s, r) => s + ((r['refundAmountUsd'] as num?)?.toDouble() ?? 0.0),
    );
    final projected30dMarketplaceRevenue = grossSales > 0
        ? grossSales * 1.18
        : 240.0;
    return {
      'grossSalesUsd': grossSales,
      'tmgRevenueUsd': tmgCommission,
      'developerRevenueUsd': devShareGross,
      'pendingPayoutsUsd': pendingPayoutsGross,
      'taxWithheldUsd': taxWithheldTotal,
      'settledNetUsd': totalSettledNet,
      'refundsTotalUsd': refundsTotal,
      'projected30dRevenueUsd': projected30dMarketplaceRevenue,
      'payoutCadence': payoutScheduleCadence,
      'nextPayoutDate': nextScheduledPayoutDate
          .toIso8601String()
          .split('T')
          .first,
    };
  }

  static Map<String, dynamic> developerFinancialStatement(String developerId) {
    final dev = _developers.firstWhere(
      (d) => d.developerId == developerId,
      orElse: () => _developers.isNotEmpty
          ? _developers.first
          : MarketplaceDeveloperProfile(
              developerId: developerId,
              companyName: 'Kampala Fintech Studio',
              taxId: 'TIN-0000',
              country: 'Uganda',
              payoutAccount: 'Equity Bank',
            ),
    );
    final ledgerEntries = _marketplaceLedger
        .where((r) => r.developerId == developerId)
        .toList();
    final grossSales = ledgerEntries.fold<double>(
      0.0,
      (s, r) => s + r.grossAmountUsd,
    );
    final tmgFee = ledgerEntries.fold<double>(
      0.0,
      (s, r) => s + r.tmgCommissionUsd,
    );
    final devGrossShare = ledgerEntries.fold<double>(
      0.0,
      (s, r) => s + r.developerShareUsd,
    );
    final payouts = _completedPayouts
        .where((p) => p['developerId'] == developerId)
        .toList();
    final taxWithheldPaid = payouts.fold<double>(
      0.0,
      (s, p) => s + ((p['taxWithheldUsd'] as num?)?.toDouble() ?? 0.0),
    );
    final netPaid = payouts.fold<double>(
      0.0,
      (s, p) => s + ((p['netPaidUsd'] as num?)?.toDouble() ?? 0.0),
    );
    final pendingEstimatedTax = double.parse(
      (dev.totalEarningsUsd * (developerWithholdingTaxPercent / 100.0))
          .toStringAsFixed(2),
    );
    final pendingNet = double.parse(
      (dev.totalEarningsUsd - pendingEstimatedTax).toStringAsFixed(2),
    );
    return {
      'developerId': dev.developerId,
      'companyName': dev.companyName,
      'taxId': dev.taxId,
      'payoutAccount': dev.payoutAccount,
      'grossRevenueUsd': grossSales,
      'tmgCommissionUsd': tmgFee,
      'developerGrossShareUsd': devGrossShare,
      'pendingGrossUsd': dev.totalEarningsUsd,
      'pendingTaxUsd': pendingEstimatedTax,
      'pendingNetUsd': pendingNet,
      'settledTaxWithheldUsd': taxWithheldPaid,
      'settledNetPaidUsd': netPaid,
      'payoutCadence': payoutScheduleCadence,
      'nextPayoutDate': nextScheduledPayoutDate
          .toIso8601String()
          .split('T')
          .first,
      'statementPeriod':
          '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}',
    };
  }

  // === PHASE 8.1: MARKETPLACE TRUST LAYER (4-PILLAR KYC, VERSION CHANGELOGS, RETENTION ANALYTICS & PAYOUT/TAX ENGINE) ===
  static final Map<String, Map<String, bool>> _developerKycChecks = {
    'dev_kampala_fintech': {
      'identityVerified': true,
      'businessVerified': true,
      'taxVerified': true,
      'bankVerified': true,
    },
    'dev_doha_hr': {
      'identityVerified': true,
      'businessVerified': true,
      'taxVerified': true,
      'bankVerified': true,
    },
  };
  static final Map<String, List<String>> _appChangelogs = {
    'app_ura_efris': [
      'v1.2.0: Added instant URA EFRIS offline queue retry & QR fiscal signature verification',
      'v1.1.0: Added multi-branch TIN mapping & automated VAT summary export',
    ],
    'app_qatar_wps': [
      'v1.1.0: Updated Qatar Central Bank WPS SIF header compliance for 2026',
    ],
    'app_shopify_omni': [
      'v1.3.0: Real-time inventory webhook lock to prevent multi-channel overselling',
    ],
  };
  static final Map<String, int> _appUninstallCounts = {};
  static final List<Map<String, dynamic>> _completedPayouts = [];
  static double developerWithholdingTaxPercent = 10.0;
  static Map<String, bool> kycChecksForDeveloper(String developerId) =>
      Map<String, bool>.from(
        _developerKycChecks[developerId] ??
            const {
              'identityVerified': false,
              'businessVerified': false,
              'taxVerified': false,
              'bankVerified': false,
            },
      );
  static bool isDeveloperFullyVerified(String developerId) {
    final checks = kycChecksForDeveloper(developerId);
    return checks.values.every((v) => v);
  }

  static void updateDeveloperKycCheck({
    required String developerId,
    required String pillar,
    required bool verified,
    String actorName = 'TMG Super Admin',
  }) {
    final current = kycChecksForDeveloper(developerId);
    current[pillar] = verified;
    _developerKycChecks[developerId] = current;
    final allPassed = current.values.every((v) => v);
    setDeveloperStatus(
      developerId: developerId,
      status: allPassed ? 'APPROVED' : 'PENDING',
      actorName: actorName,
    );
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actorName,
      businessId: 'PLATFORM',
      action: 'DEVELOPER_KYC_UPDATED',
      details:
          'Developer $developerId $pillar=$verified (FullyVerified=$allPassed)',
    );
  }

  static List<String> changelogForApp(String appId) =>
      List<String>.unmodifiable(
        _appChangelogs[appId] ??
            const ['v1.0.0: Initial certified marketplace release'],
      );
  static void publishAppVersion({
    required String appId,
    required String versionNotes,
    required String developerName,
    String? actorDeveloperId,
  }) {
    final appIdx = _marketplaceApps.indexWhere((a) => a.appId == appId);
    if (appIdx != -1 &&
        actorDeveloperId != null &&
        actorDeveloperId.trim().isNotEmpty) {
      DeveloperAuthorizationService.validateAppOwnership(
        actorDeveloperId: actorDeveloperId,
        app: _marketplaceApps[appIdx],
      );
    }
    final existing = List<String>.from(
      _appChangelogs[appId] ??
          const ['v1.0.0: Initial certified marketplace release'],
    );
    existing.insert(0, versionNotes);
    _appChangelogs[appId] = existing;
    AuditLogService.record(
      actorRole: 'DEVELOPER',
      actorName: developerName,
      businessId: 'PLATFORM',
      action: 'APP_VERSION_PUBLISHED',
      details: 'Published changelog for $appId: $versionNotes',
    );
  }

  static Map<String, dynamic> developerAnalyticsSnapshot(String developerId) {
    final apps = _marketplaceApps
        .where((a) => a.developerId == developerId)
        .toList();
    final totalInstalls = apps.fold<int>(0, (s, a) => s + a.installCount);
    final totalUninstalls = apps.fold<int>(
      0,
      (s, a) => s + (_appUninstallCounts[a.appId] ?? 0),
    );
    final activeBusinesses = (totalInstalls - totalUninstalls).clamp(
      0,
      totalInstalls,
    );
    final retentionPercent = totalInstalls > 0
        ? (activeBusinesses / totalInstalls) * 100.0
        : 100.0;
    final avgRating = apps.isEmpty
        ? 5.0
        : apps.fold<double>(0.0, (s, a) => s + a.rating) / apps.length;
    final grossRevenue = _marketplaceLedger
        .where((r) => r.developerId == developerId)
        .fold<double>(0.0, (s, r) => s + r.developerShareUsd);
    final taxDeducted = double.parse(
      (grossRevenue * (developerWithholdingTaxPercent / 100.0)).toStringAsFixed(
        2,
      ),
    );
    final netPayable = double.parse(
      (grossRevenue - taxDeducted).toStringAsFixed(2),
    );
    return {
      'installs': totalInstalls,
      'activeBusinesses': activeBusinesses,
      'uninstalls': totalUninstalls,
      'retentionPercent': retentionPercent,
      'avgRating': avgRating,
      'grossDeveloperShareUsd': grossRevenue,
      'taxDeductedUsd': taxDeducted,
      'netPayableUsd': netPayable,
    };
  }

  static List<Map<String, dynamic>> get completedDeveloperPayouts =>
      List.unmodifiable(_completedPayouts);
  static Map<String, dynamic> settleDeveloperPayout({
    required String developerId,
    String actorName = 'TMG Super Admin',
  }) {
    final idx = _developers.indexWhere((d) => d.developerId == developerId);
    if (idx == -1) throw StateError('Developer $developerId not found');
    final dev = _developers[idx];
    final grossPending = dev.totalEarningsUsd;
    final taxWithheld = double.parse(
      (grossPending * (developerWithholdingTaxPercent / 100.0)).toStringAsFixed(
        2,
      ),
    );
    final netPaid = double.parse(
      (grossPending - taxWithheld).toStringAsFixed(2),
    );
    final receipt = {
      'payoutId': 'PAY-${DateTime.now().microsecondsSinceEpoch}',
      'developerId': developerId,
      'companyName': dev.companyName,
      'taxId': dev.taxId,
      'payoutAccount': dev.payoutAccount,
      'grossUsd': grossPending,
      'taxWithheldUsd': taxWithheld,
      'netPaidUsd': netPaid,
      'settledAt': DateTime.now().toIso8601String(),
    };
    _completedPayouts.insert(0, receipt);
    _developers[idx] = dev.copyWith(totalEarningsUsd: 0.0);
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actorName,
      businessId: 'PLATFORM',
      action: 'DEVELOPER_PAYOUT_COMPLETED',
      details:
          'Settled \$$netPaid USD to ${dev.companyName} (Withholding Tax: \$$taxWithheld USD)',
    );
    return receipt;
  }

  static void updatePlatformCommissionPercent(
    double newPercent, {
    String actorName = 'TMG Super Admin',
  }) {
    platformCommissionPercent = newPercent.clamp(5.0, 50.0);
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actorName,
      businessId: 'PLATFORM',
      action: 'MARKETPLACE_COMMISSION_UPDATED',
      details:
          'Platform commission set to ${platformCommissionPercent.toStringAsFixed(1)}%',
    );
  }

  static void setDeveloperStatus({
    required String developerId,
    required String status,
    String actorName = 'TMG Super Admin',
  }) {
    final idx = _developers.indexWhere((d) => d.developerId == developerId);
    if (idx == -1) return;
    final current = _developers[idx];
    _developers[idx] = current.copyWith(status: status);
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actorName,
      businessId: 'PLATFORM',
      action: status == 'SUSPENDED'
          ? 'DEVELOPER_SUSPENDED'
          : 'DEVELOPER_APPROVED',
      details: '${current.companyName} status updated to $status',
    );
  }

  static double get totalTmgMarketplaceCommissionUsd =>
      _marketplaceLedger.fold(0.0, (s, e) => s + e.tmgCommissionUsd);
  static const List<String> marketplaceCategories = [
    'All',
    'Tax',
    'Logistics',
    'Payments',
    'CRM',
    'Accounting',
    'Marketing',
  ];
  static final List<MarketplaceDeveloperProfile> _developers = [];
  static final List<MarketplaceAppListing> _marketplaceApps = [];
  static final List<InstalledMarketplaceApp> _installedApps = [];
  static final List<MarketplaceRevenueEntry> _marketplaceLedger = [];
  static List<MarketplaceDeveloperProfile> get developers =>
      List.unmodifiable(_developers);
  static List<MarketplaceAppListing> get allMarketplaceApps =>
      List.unmodifiable(_marketplaceApps);
  static List<MarketplaceAppListing> get approvedMarketplaceApps =>
      _marketplaceApps.where((a) => a.reviewStatus == 'APPROVED').toList();
  static List<MarketplaceAppListing> get pendingReviewMarketplaceApps =>
      _marketplaceApps
          .where((a) => a.reviewStatus == 'PENDING_REVIEW')
          .toList();
  static List<MarketplaceRevenueEntry> get marketplaceRevenueLedger =>
      List.unmodifiable(_marketplaceLedger);
  static List<InstalledMarketplaceApp> installedAppsForBusiness(
    String businessId,
  ) => _installedApps.where((i) => i.businessId == businessId).toList();
  static MarketplaceDeveloperProfile registerDeveloper({
    required String companyName,
    required String taxId,
    required String country,
    required String payoutAccount,
  }) {
    final dev = MarketplaceDeveloperProfile(
      developerId: 'dev_${DateTime.now().microsecondsSinceEpoch}',
      companyName: companyName,
      taxId: taxId,
      country: country,
      payoutAccount: payoutAccount,
    );
    _developers.add(dev);
    AuditLogService.record(
      actorRole: 'SYSTEM',
      actorName: 'Marketplace',
      businessId: 'PLATFORM',
      action: 'DEVELOPER_REGISTERED',
      details: 'Registered developer $companyName',
    );
    MarketplacePersistenceRepository.recordDeveloperAudit(
      developerId: dev.developerId,
      action: 'DEVELOPER_REGISTERED',
      details: companyName,
    );
    return dev;
  }

  static MarketplaceDeveloperProfile registerDeveloperWithId({
    required String developerId,
    required String companyName,
    required String taxId,
    required String country,
    required String payoutAccount,
  }) {
    final dev = MarketplaceDeveloperProfile(
      developerId: developerId,
      companyName: companyName,
      taxId: taxId,
      country: country,
      payoutAccount: payoutAccount,
    );
    _developers.removeWhere((d) => d.developerId == developerId);
    _developers.add(dev);
    AuditLogService.record(
      actorRole: 'SYSTEM',
      actorName: 'Marketplace',
      businessId: 'PLATFORM',
      action: 'DEVELOPER_REGISTERED',
      details: 'Registered developer $companyName ($developerId)',
    );
    return dev;
  }

  static MarketplaceAppListing submitAppForReview({
    required String developerId,
    required String developerName,
    required String name,
    required String description,
    required String category,
    required double monthlyPriceUsd,
    required List<String> requestedPermissions,
  }) {
    final app = MarketplaceAppListing(
      appId: 'app_${DateTime.now().microsecondsSinceEpoch}',
      developerId: developerId,
      developerName: developerName,
      name: name,
      description: description,
      category: category,
      monthlyPriceUsd: monthlyPriceUsd,
      requestedPermissions: requestedPermissions,
    );
    _marketplaceApps.add(app);
    MarketplacePersistenceRepository.saveMarketplaceApp(app);
    return app;
  }

  static MarketplaceAppListing reviewMarketplaceApp({
    required String appId,
    required bool approve,
  }) {
    final idx = _marketplaceApps.indexWhere((a) => a.appId == appId);
    if (idx == -1) throw StateError('App $appId not found');
    final updated = _marketplaceApps[idx].copyWith(
      reviewStatus: approve ? 'APPROVED' : 'REJECTED',
    );
    _marketplaceApps[idx] = updated;
    MarketplacePersistenceRepository.saveMarketplaceApp(updated);
    return updated;
  }

  static final Map<String, AppSecurityCertification> _appCertifications = {};
  static final List<AppInstallApprovalRequest> _installApprovalRequests = [];

  static List<AppInstallApprovalRequest> installApprovalRequestsForBusiness(
    String businessId,
  ) => List.unmodifiable(
    _installApprovalRequests.where((r) => r.businessId == businessId),
  );

  static AppSecurityCertification? certificationForApp(String appId) =>
      _appCertifications[appId];

  /// Evaluates requested OAuth/API scopes into Low, Medium, or High risk before installation.
  static PermissionRiskAssessment evaluatePermissionRisk(
    List<String> permissions,
  ) {
    final high = <String>[];
    final medium = <String>[];
    int score = 0;

    for (final raw in permissions) {
      final p = raw.trim().toLowerCase();
      if (p.startsWith('payments:') ||
          p.startsWith('accounting:write') ||
          p.startsWith('payroll:') ||
          p.startsWith('admin:') ||
          p.contains('delete')) {
        high.add(raw);
        score += 40;
      } else if (p.endsWith(':write') || p.startsWith('webhooks:')) {
        medium.add(raw);
        score += 15;
      } else {
        score += 5;
      }
    }

    final level = high.isNotEmpty || score >= 60
        ? PermissionRiskLevel.high
        : (medium.isNotEmpty || score >= 25
              ? PermissionRiskLevel.medium
              : PermissionRiskLevel.low);

    return PermissionRiskAssessment(
      level: level,
      score: score.clamp(0, 100),
      highRiskScopes: List.unmodifiable(high),
      mediumRiskScopes: List.unmodifiable(medium),
    );
  }

  /// Certifies an app into Bronze, Silver, Gold, or Certified Secure based on security & compliance attestations.
  static AppSecurityCertification certifyMarketplaceApp({
    required String appId,
    required bool owaspValidated,
    required bool vulnerabilityScanPassed,
    required bool dpaSigned,
    String? penTestReportRef,
    String reviewedBy = 'TMG Security Review Board',
  }) {
    final idx = _marketplaceApps.indexWhere((a) => a.appId == appId);
    if (idx == -1) throw StateError('App $appId not found');

    final hasPenTest = (penTestReportRef ?? '').trim().isNotEmpty;
    AppCertificationTier tier = AppCertificationTier.uncertified;
    if (owaspValidated) {
      tier = AppCertificationTier.bronze;
      if (vulnerabilityScanPassed) {
        tier = AppCertificationTier.silver;
        if (dpaSigned) {
          tier = AppCertificationTier.gold;
          if (hasPenTest) {
            tier = AppCertificationTier.certifiedSecure;
          }
        }
      }
    }

    final record = AppSecurityCertification(
      appId: appId,
      tier: tier,
      owaspValidated: owaspValidated,
      vulnerabilityScanPassed: vulnerabilityScanPassed,
      dpaSigned: dpaSigned,
      penTestReportRef: hasPenTest ? penTestReportRef!.trim() : null,
      reviewedBy: reviewedBy,
      certifiedAtUtc: DateTime.now().toUtc(),
    );
    _appCertifications[appId] = record;
    MarketplacePersistenceRepository.saveAppCertification(record);
    _marketplaceApps[idx] = _marketplaceApps[idx].copyWith(
      certificationTier: tier,
    );
    AuditLogService.record(
      actorRole: 'TMG_SECURITY',
      actorName: reviewedBy,
      businessId: 'PLATFORM',
      action: 'APP_SECURITY_CERTIFIED',
      details: 'App $appId certified at tier ${tier.badgeLabel}',
    );
    return record;
  }

  /// Submits an enterprise governance install request when admin approval is enforced.
  static AppInstallApprovalRequest requestAppInstall({
    required String businessId,
    required String appId,
    required String requestedBy,
  }) {
    final idx = _marketplaceApps.indexWhere((a) => a.appId == appId);
    if (idx == -1) throw StateError('App $appId not found');
    final app = _marketplaceApps[idx];
    if (app.reviewStatus != 'APPROVED') {
      throw StateError('App ${app.name} is still ${app.reviewStatus}');
    }
    final risk = evaluatePermissionRisk(app.requestedPermissions);
    final req = AppInstallApprovalRequest(
      requestId: 'appr_${DateTime.now().microsecondsSinceEpoch}',
      businessId: businessId,
      appId: app.appId,
      appName: app.name,
      requestedBy: requestedBy,
      riskAssessment: risk,
      requestedAtUtc: DateTime.now().toUtc(),
    );
    _installApprovalRequests.insert(0, req);
    AuditLogService.record(
      actorRole: 'MEMBER',
      actorName: requestedBy,
      businessId: businessId,
      action: 'APP_INSTALL_REQUESTED',
      details: 'Requested ${app.name} (Risk=${risk.level.badgeLabel})',
    );
    return req;
  }

  /// Approves or rejects a pending enterprise app install request; approval provisions API keys & billing.
  static AppInstallApprovalRequest decideAppInstallRequest({
    required String requestId,
    required bool approve,
    required String decidedBy,
    String decisionNotes = '',
  }) {
    final idx = _installApprovalRequests.indexWhere(
      (r) => r.requestId == requestId,
    );
    if (idx == -1) {
      throw StateError('Install approval request $requestId not found');
    }
    final current = _installApprovalRequests[idx];
    if (current.status != 'PENDING_APPROVAL') {
      throw StateError(
        'Install approval request $requestId is already ${current.status}',
      );
    }
    final updated = current.copyWith(
      status: approve ? 'APPROVED' : 'REJECTED',
      decidedBy: decidedBy,
      decisionNotes: decisionNotes,
    );
    _installApprovalRequests[idx] = updated;
    if (approve) {
      installMarketplaceApp(
        businessId: current.businessId,
        appId: current.appId,
        actorName: decidedBy,
      );
    }
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: decidedBy,
      businessId: current.businessId,
      action: approve ? 'APP_INSTALL_APPROVED' : 'APP_INSTALL_REJECTED',
      details: '${current.appName}: ${updated.status}',
    );
    return updated;
  }

  static InstalledMarketplaceApp installMarketplaceApp({
    required String businessId,
    required String appId,
    required String actorName,
    bool requireEnterpriseApproval = false,
  }) {
    final idx = _marketplaceApps.indexWhere((a) => a.appId == appId);
    if (idx == -1) throw StateError('App $appId not found');
    final app = _marketplaceApps[idx];
    if (app.reviewStatus != 'APPROVED') {
      throw StateError(
        'App ${app.name} is still ${app.reviewStatus} - cannot install before TMG approval',
      );
    }
    if (requireEnterpriseApproval) {
      final hasApprovedReq = _installApprovalRequests.any(
        (r) =>
            r.businessId == businessId &&
            r.appId == appId &&
            r.status == 'APPROVED',
      );
      if (!hasApprovedReq) {
        throw StateError(
          'Enterprise admin approval required before installing ${app.name}',
        );
      }
    }
    final key = issueApiKey(
      businessId: businessId,
      label: 'Marketplace: ${app.name}',
      actorName: actorName,
      scopes: app.requestedPermissions,
    );
    final inst = InstalledMarketplaceApp(
      installId: 'inst_${DateTime.now().microsecondsSinceEpoch}',
      businessId: businessId,
      appId: app.appId,
      appName: app.name,
      monthlyPriceUsd: app.monthlyPriceUsd,
      grantedPermissions: app.requestedPermissions,
      provisionedApiKeyId: key.keyId,
    );
    _installedApps.add(inst);
    _marketplaceApps[idx] = app.copyWith(installCount: app.installCount + 1);
    final gross = app.monthlyPriceUsd;
    final commission = gross * (platformCommissionPercent / 100.0);
    final devShare = gross - commission;
    _marketplaceLedger.insert(
      0,
      MarketplaceRevenueEntry(
        developerId: app.developerId,
        appName: app.name,
        grossAmountUsd: gross,
        developerShareUsd: devShare,
        tmgCommissionUsd: commission,
      ),
    );
    final devIdx = _developers.indexWhere(
      (d) => d.developerId == app.developerId,
    );
    if (devIdx != -1) {
      final d = _developers[devIdx];
      _developers[devIdx] = d.copyWith(
        totalEarningsUsd: d.totalEarningsUsd + devShare,
      );
    }
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: actorName,
      businessId: businessId,
      action: 'APP_INSTALLED',
      details: 'Installed ${app.name}',
    );
    return inst;
  }

  static void uninstallMarketplaceApp({
    required String installId,
    required String actorName,
  }) {
    final idx = _installedApps.indexWhere((i) => i.installId == installId);
    if (idx == -1) return;
    final inst = _installedApps[idx];
    _installedApps.removeAt(idx);
    _appUninstallCounts[inst.appId] =
        (_appUninstallCounts[inst.appId] ?? 0) + 1;
    revokeApiKey(keyId: inst.provisionedApiKeyId, actorName: actorName);
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: actorName,
      businessId: inst.businessId,
      action: 'APP_UNINSTALLED',
      details: 'Uninstalled ${inst.appName}',
    );
  }

  static void addMarketplaceAppReview({
    required String appId,
    required String reviewerName,
    required double rating,
    required String reviewText,
  }) {
    final idx = _marketplaceApps.indexWhere((a) => a.appId == appId);
    if (idx == -1) return;
    final app = _marketplaceApps[idx];
    _marketplaceApps[idx] = app.copyWith(rating: rating);
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: reviewerName,
      businessId: 'PLATFORM',
      action: 'APP_REVIEW_ADDED',
      details: 'Review $rating for ${app.name}: $reviewText',
    );
  }

  // === PHASE 7: INTEGRATION PLATFORM (API KEYS, WEBHOOKS & ERP/CRM CONNECTORS) ===
  static const List<String> webhookEventCatalog = [
    'invoice.created',
    'document.approved',
    'client.signed',
    'purchase_order.verified',
    'workflow.escalated',
    'board_pack.generated',
  ];

  static final List<EnterpriseApiKey> _apiKeys = [];
  static final List<EnterpriseWebhookEndpoint> _webhooks = [];
  static final List<ErpConnectorStatus> _connectors = [];

  static List<EnterpriseApiKey> apiKeysForBusiness(String businessId) {
    final existing = _apiKeys.where((k) => k.businessId == businessId).toList();
    if (existing.isNotEmpty) return existing;
    final seed = [
      EnterpriseApiKey(
        keyId: 'key_${businessId}_primary',
        businessId: businessId,
        label: 'Production ERP & BI Read/Write Key',
        maskedKey: 'tmg_live_98a4••••••••••••••••f31c',
        scopes: const ['read:bi', 'write:invoices', 'webhooks:manage'],
        createdAt: DateTime.now().subtract(const Duration(days: 5)),
      ),
    ];
    _apiKeys.addAll(seed);
    return seed;
  }

  static EnterpriseApiKey issueApiKey({
    required String businessId,
    required String label,
    required String actorName,
    List<String> scopes = const [
      'read:bi',
      'write:invoices',
      'webhooks:manage',
    ],
  }) {
    final now = DateTime.now();
    final suffix = now.microsecondsSinceEpoch.toRadixString(16).padLeft(4, '0');
    final tail = suffix.substring(suffix.length - 4);
    final created = EnterpriseApiKey(
      keyId: 'key_${businessId}_${now.microsecondsSinceEpoch}',
      businessId: businessId,
      label: label,
      maskedKey: 'tmg_live_71e9••••••••••••••••$tail',
      scopes: scopes,
      createdAt: now,
    );
    _apiKeys.insert(0, created);
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: actorName,
      businessId: businessId,
      action: 'API_KEY_ISSUED',
      details: 'Issued API key "$label" (${created.maskedKey})',
    );
    return created;
  }

  static void revokeApiKey({required String keyId, required String actorName}) {
    final idx = _apiKeys.indexWhere((k) => k.keyId == keyId);
    if (idx == -1) return;
    final current = _apiKeys[idx];
    _apiKeys[idx] = current.copyWith(active: false);
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: actorName,
      businessId: current.businessId,
      action: 'API_KEY_REVOKED',
      details: 'Revoked API key "${current.label}"',
    );
  }

  static List<EnterpriseWebhookEndpoint> webhooksForBusiness(
    String businessId,
  ) {
    final existing = _webhooks
        .where((w) => w.businessId == businessId)
        .toList();
    if (existing.isNotEmpty) return existing;
    final seed = [
      EnterpriseWebhookEndpoint(
        webhookId: 'wh_${businessId}_01',
        businessId: businessId,
        targetUrl: 'https://enterprise-gateway.io',
        subscribedEvents: const [
          'invoice.created',
          'document.approved',
          'client.signed',
          'purchase_order.verified',
          'workflow.escalated',
          'board_pack.generated',
        ],
        signingSecretHint: 'whsec_••••••••94a2',
        deliveriesCount: 14,
      ),
    ];
    _webhooks.addAll(seed);
    return seed;
  }

  static int dispatchWebhookEvent({
    required String businessId,
    required String eventName,
    required String payloadSummary,
  }) {
    return AppTelemetryService.traceSync('webhook_dispatch', () {
      int delivered = 0;
      for (int i = 0; i < _webhooks.length; i++) {
        final w = _webhooks[i];
        if (w.businessId == businessId &&
            w.enabled &&
            w.subscribedEvents.contains(eventName)) {
          _webhooks[i] = w.copyWith(deliveriesCount: w.deliveriesCount + 1);
          delivered++;
        }
      }
      AuditLogService.record(
        actorRole: 'SYSTEM',
        actorName: 'WebhookDispatcher',
        businessId: businessId,
        action: 'WEBHOOK_EVENT_DISPATCHED',
        details:
            'Event "$eventName" delivered to $delivered endpoint(s): $payloadSummary',
      );
      return delivered;
    });
  }

  static List<ErpConnectorStatus> connectorsForBusiness(String businessId) {
    final existing = _connectors
        .where((c) => c.businessId == businessId)
        .toList();
    if (existing.isNotEmpty) return existing;
    final seed = [
      ErpConnectorStatus(
        connectorId: 'conn_${businessId}_sap',
        businessId: businessId,
        providerName: 'SAP S/4HANA',
        category: 'ERP',
        connected: true,
        lastSyncedAt: DateTime.now().subtract(const Duration(minutes: 18)),
        syncedRecordsCount: 1240,
      ),
      ErpConnectorStatus(
        connectorId: 'conn_${businessId}_netsuite',
        businessId: businessId,
        providerName: 'Oracle NetSuite',
        category: 'ERP',
      ),
      ErpConnectorStatus(
        connectorId: 'conn_${businessId}_qbo',
        businessId: businessId,
        providerName: 'QuickBooks Online',
        category: 'Accounting',
        connected: true,
        lastSyncedAt: DateTime.now().subtract(const Duration(hours: 1)),
        syncedRecordsCount: 890,
      ),
      ErpConnectorStatus(
        connectorId: 'conn_${businessId}_xero',
        businessId: businessId,
        providerName: 'Xero Accounting',
        category: 'Accounting',
      ),
      ErpConnectorStatus(
        connectorId: 'conn_${businessId}_dynamics',
        businessId: businessId,
        providerName: 'Microsoft Dynamics 365',
        category: 'ERP',
      ),
      ErpConnectorStatus(
        connectorId: 'conn_${businessId}_hubspot',
        businessId: businessId,
        providerName: 'HubSpot CRM',
        category: 'CRM',
      ),
      ErpConnectorStatus(
        connectorId: 'conn_${businessId}_salesforce',
        businessId: businessId,
        providerName: 'Salesforce Enterprise',
        category: 'CRM',
      ),
    ];
    _connectors.addAll(seed);
    return seed;
  }

  static ErpConnectorStatus toggleAndSyncConnector({
    required String connectorId,
    required String actorName,
  }) {
    final idx = _connectors.indexWhere((c) => c.connectorId == connectorId);
    if (idx == -1) throw StateError('Connector $connectorId not found');
    final current = _connectors[idx];
    final nextConnected = !current.connected;
    final updated = current.copyWith(
      connected: nextConnected,
      lastSyncedAt: nextConnected ? DateTime.now() : current.lastSyncedAt,
      syncedRecordsCount: nextConnected
          ? current.syncedRecordsCount + 25
          : current.syncedRecordsCount,
    );
    _connectors[idx] = updated;
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: actorName,
      businessId: current.businessId,
      action: nextConnected
          ? 'ERP_CONNECTOR_SYNCED'
          : 'ERP_CONNECTOR_DISCONNECTED',
      details:
          '${updated.providerName} (${updated.category}) connected=$nextConnected',
    );
    return updated;
  }

  static const List<String> supportedReportingCurrencies = [
    'UGX',
    'USD',
    'QAR',
    'KES',
    'TZS',
    'EUR',
    'GBP',
  ];
  static const List<String> executivePackTypes = [
    'PDF Board Report',
    'Excel KPI Workbook',
    'Country Comparison Pack',
    'Branch Scorecard',
    'Forecast Package',
    'Audit Summary',
  ];
  static const List<String> executivePackCadences = [
    'Daily',
    'Weekly',
    'Monthly',
    'Quarterly',
  ];
  static const List<String> notificationChannels = [
    'WhatsApp',
    'Email',
    'In-App',
    'Push',
  ];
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
  static List<ActivePlatformSession> get activeSessions =>
      List.unmodifiable(_activeSessions);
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
      details:
          'MFA=$enforceGlobalMfa, Timeout=${sessionTimeoutMinutes}m, TrustedDevice=$requireTrustedDevice',
    );
  }

  static void revokeSession(
    String sessionId, {
    String actorName = 'TMG Super Admin',
  }) {
    _activeSessions.removeWhere((s) => s.sessionId == sessionId);
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actorName,
      businessId: 'PLATFORM',
      action: AuditEvents.sessionRevoked,
      details: 'Revoked active session $sessionId',
    );
  }

  static final Map<String, String> _approvalDelegations = {};
  static final List<EnterpriseNotificationRecord> _notifications = [];
  static void setApprovalDelegation({
    required String businessId,
    required String fromRole,
    required String delegateTo,
    required String actorName,
  }) {
    _approvalDelegations['$businessId::$fromRole'] = delegateTo;
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: actorName,
      businessId: businessId,
      action: 'APPROVAL_DELEGATION_UPDATED',
      details: 'Delegated $fromRole approvals to $delegateTo',
    );
  }

  static WorkflowRoutingDecision evaluateApprovalRule({
    required String businessId,
    required double amount,
    required String currencyCode,
    String itemLabel = 'Operational Expenditure',
    String actorName = 'WorkflowEngine',
  }) {
    final amountUsd = CurrencyService.convert(amount, currencyCode, 'USD');
    late final WorkflowRoutingDecision rawDecision;
    if (amountUsd < 1000.0) {
      rawDecision = WorkflowRoutingDecision(
        ruleName: 'AUTO_APPROVE_UNDER_1K',
        amountUsd: amountUsd,
        assignedApprover: 'Auto-Approved (Policy Rule)',
        autoApproved: true,
        slaHours: 0,
        rationale:
            'Amount ${amountUsd.toStringAsFixed(0)} USD is below \$1,000 threshold',
      );
    } else if (amountUsd <= 10000.0) {
      rawDecision = WorkflowRoutingDecision(
        ruleName: 'FINANCE_REVIEW_1K_TO_10K',
        amountUsd: amountUsd,
        assignedApprover: 'Finance Lead',
        autoApproved: false,
        slaHours: 24,
        rationale:
            'Amount ${amountUsd.toStringAsFixed(0)} USD requires Finance Lead sign-off (24h SLA)',
      );
    } else if (amountUsd <= 50000.0) {
      rawDecision = WorkflowRoutingDecision(
        ruleName: 'CFO_REVIEW_10K_TO_50K',
        amountUsd: amountUsd,
        assignedApprover: 'CFO / Group Controller',
        autoApproved: false,
        slaHours: 12,
        rationale:
            'Amount ${amountUsd.toStringAsFixed(0)} USD requires CFO approval (12h SLA)',
      );
    } else {
      rawDecision = WorkflowRoutingDecision(
        ruleName: 'CEO_EXECUTIVE_OVER_50K',
        amountUsd: amountUsd,
        assignedApprover: 'CEO / Managing Director',
        autoApproved: false,
        slaHours: 6,
        rationale:
            'High-value threshold >\$50,000 USD routed to CEO/MD (6h SLA)',
      );
    }
    final delegated =
        _approvalDelegations['$businessId::${rawDecision.assignedApprover}'];
    final finalDecision = delegated == null
        ? rawDecision
        : WorkflowRoutingDecision(
            ruleName: rawDecision.ruleName,
            amountUsd: rawDecision.amountUsd,
            assignedApprover:
                '$delegated (Delegated from ${rawDecision.assignedApprover})',
            autoApproved: rawDecision.autoApproved,
            slaHours: rawDecision.slaHours,
            rationale: '${rawDecision.rationale} • Delegated to $delegated',
          );
    AuditLogService.record(
      actorRole: 'SYSTEM',
      actorName: actorName,
      businessId: businessId,
      action: 'WORKFLOW_RULE_TRIGGERED',
      details:
          '${finalDecision.ruleName} on "$itemLabel" -> ${finalDecision.assignedApprover}',
    );
    return finalDecision;
  }

  static List<EnterpriseNotificationRecord> notificationsForBusiness(
    String businessId,
  ) => _notifications.where((n) => n.businessId == businessId).toList();
  static EnterpriseNotificationRecord dispatchNotification({
    required String businessId,
    required String channel,
    required String eventType,
    required String recipient,
    required String message,
  }) {
    return AppTelemetryService.traceSync('notification_dispatch', () {
      final now = DateTime.now();
      final record = EnterpriseNotificationRecord(
        notificationId: 'ntf_${businessId}_${now.microsecondsSinceEpoch}',
        businessId: businessId,
        channel: channel,
        eventType: eventType,
        recipient: recipient,
        message: message,
        sentAt: now,
      );
      _notifications.insert(0, record);
      AuditLogService.record(
        actorRole: 'SYSTEM',
        actorName: 'NotificationEngine',
        businessId: businessId,
        action: 'NOTIFICATION_DISPATCHED',
        details: '[$channel] $eventType to $recipient: $message',
      );
      return record;
    });
  }

  static Future<List<EnterpriseSearchHit>> searchEnterpriseIndex({
    required BusinessModel business,
    required List<DailyRecordModel> allRecords,
    required String query,
    bool includeAuditLogs = true,
  }) async {
    final q = query.trim().toLowerCase();
    final hits = <EnterpriseSearchHit>[];
    bool matches(String text) => q.isEmpty || text.toLowerCase().contains(q);
    for (final doc in documentsForBusiness(business.id)) {
      if (matches(
        '${doc.title} ${doc.category} ${doc.status} ${doc.assignedReviewer}',
      )) {
        hits.add(
          EnterpriseSearchHit(
            type: doc.status == 'PENDING_APPROVAL' ? 'Approval' : 'Document',
            entityId: doc.docId,
            title: '${doc.title} (v${doc.version})',
            subtitle:
                '${doc.status} • Owner: ${doc.assignedReviewer} • ${doc.slaBadgeLabel}',
            businessId: business.id,
            tags: [doc.category, doc.status],
          ),
        );
      }
    }
    for (final po in supplierOrdersForBusiness(
      business.id,
      currencyCode: business.currencyCode,
    )) {
      if (matches(
        '${po.poId} ${po.supplierName} ${po.itemSummary} ${po.status}',
      )) {
        hits.add(
          EnterpriseSearchHit(
            type: 'PurchaseOrder',
            entityId: po.poId,
            title: '${po.poId} • ${po.supplierName}',
            subtitle: '${po.itemSummary} (${po.status})',
            businessId: business.id,
            tags: [po.status, po.currencyCode],
          ),
        );
      }
    }
    for (final pack in generatedPacksForBusiness(business.id)) {
      if (matches(
        '${pack.packType} ${pack.scheduleCadence} ${pack.generatedSummary}',
      )) {
        hits.add(
          EnterpriseSearchHit(
            type: 'BoardPack',
            entityId: pack.packId,
            title: '${pack.packType} (${pack.scheduleCadence})',
            subtitle: pack.generatedSummary,
            businessId: business.id,
            tags: [pack.scheduleCadence, pack.reportingCurrency],
          ),
        );
      }
    }
    for (final rec
        in allRecords.where((r) => r.businessId == business.id).take(30)) {
      if (matches(
        '${rec.id} ${rec.recordedByWorkerName} ${rec.totalSalesUGX}',
      )) {
        hits.add(
          EnterpriseSearchHit(
            type: 'SaleRecord',
            entityId: rec.id,
            title: 'Shift/Sale Record • ${rec.recordedByWorkerName}',
            subtitle:
                'Sales: ${CurrencyService.format(rec.totalSalesUGX, business.currencyCode)}',
            businessId: business.id,
            tags: [rec.branchId],
          ),
        );
      }
    }
    for (final br in business.branches) {
      for (final w in br.workers) {
        if (matches('${w.name} ${br.name}')) {
          hits.add(
            EnterpriseSearchHit(
              type: 'Employee',
              entityId: w.id,
              title: '${w.name} (${br.name})',
              subtitle: 'Branch Staff • Active Terminal Operator',
              businessId: business.id,
              tags: [br.name],
            ),
          );
        }
      }
    }
    if (includeAuditLogs) {
      final logs = await AuditLogService.recentLogs(
        limit: 40,
        businessId: business.id,
      );
      for (final log in logs) {
        if (matches('${log.action} ${log.actorName} ${log.details}')) {
          hits.add(
            EnterpriseSearchHit(
              type: 'AuditLog',
              entityId: log.id,
              title: '${log.action} • ${log.actorName}',
              subtitle: log.details,
              businessId: business.id,
              tags: [log.actorRole],
            ),
          );
        }
      }
    }
    return hits;
  }

  static List<WarehouseYearMetric> buildMultiYearWarehouse({
    required BusinessModel business,
    required List<DailyRecordModel> allRecords,
    required String reportingCurrency,
  }) {
    final baseCurrency = business.currencyCode.trim().toUpperCase();
    final targetCurrency = reportingCurrency.trim().toUpperCase();
    final bizRecords = allRecords
        .where((r) => r.businessId == business.id && !r.isClosedDay)
        .toList();

    double yearSales(int year) {
      final raw = bizRecords
          .where((r) => r.date.year == year)
          .fold<double>(0.0, (s, r) => s + r.totalSalesUGX);
      return CurrencyService.convert(raw, baseCurrency, targetCurrency);
    }

    double yearProfit(int year) {
      final recs = bizRecords.where((r) => r.date.year == year);
      final sales = recs.fold<double>(0.0, (s, r) => s + r.totalSalesUGX);
      final exp = recs.fold<double>(0.0, (s, r) => s + r.totalExpensesUGX);
      return CurrencyService.convert(sales - exp, baseCurrency, targetCurrency);
    }

    int yearRecordCount(int year) =>
        bizRecords.where((r) => r.date.year == year).length;

    double empiricalConfidence(int count, {bool isProjection = false}) {
      if (count <= 0) return 0.0;
      final base = (65.0 + (count.clamp(1, 30) * 1.0)).clamp(65.0, 96.0);
      return isProjection ? (base - 6.0).clamp(60.0, 90.0) : base;
    }

    int earliestYear = 2024;
    for (final r in bizRecords) {
      if (r.date.year < earliestYear && r.date.year >= 2000) {
        earliestYear = r.date.year;
      }
    }

    final metrics = <WarehouseYearMetric>[];
    for (int yr = earliestYear; yr <= 2026; yr++) {
      final rev = yearSales(yr);
      final prof = yearProfit(yr);
      final cnt = yearRecordCount(yr);
      final prevRev = yr > earliestYear ? yearSales(yr - 1) : 0.0;
      final yoy = (yr > earliestYear && prevRev > 0)
          ? ((rev - prevRev) / prevRev) * 100.0
          : 0.0;
      metrics.add(
        WarehouseYearMetric(
          year: yr,
          revenue: rev,
          profit: prof,
          yoyGrowthPercent: double.parse(yoy.toStringAsFixed(1)),
          sectorBenchmarkMarginPercent: 0.0,
          forecastAccuracyPercent: empiricalConfidence(cnt),
        ),
      );
    }

    final rev2025 = yearSales(2025);
    final rev2026 = yearSales(2026);
    final prof2026 = yearProfit(2026);
    final cnt2026 = yearRecordCount(2026);
    final observedGrowthRatio = (rev2025 > 0 && rev2026 > 0)
        ? ((rev2026 - rev2025) / rev2025).clamp(-0.20, 0.50)
        : 0.0;

    metrics.add(
      WarehouseYearMetric(
        year: 2027,
        revenue: rev2026 * (1.0 + observedGrowthRatio),
        profit: prof2026 * (1.0 + observedGrowthRatio),
        yoyGrowthPercent: double.parse(
          (observedGrowthRatio * 100.0).toStringAsFixed(1),
        ),
        sectorBenchmarkMarginPercent: 0.0,
        forecastAccuracyPercent: empiricalConfidence(
          cnt2026,
          isProjection: true,
        ),
        isProjection: true,
      ),
    );
    return metrics;
  }

  static final List<EnterpriseDocumentRecord> _documents = [];
  static final List<SupplierPortalOrder> _supplierOrders = [];
  static final List<ExecutivePackArtifact> _generatedPacks = [];
  static List<EnterpriseDocumentRecord> documentsForBusiness(
    String businessId,
  ) {
    final existing = _documents
        .where((d) => d.businessId == businessId)
        .toList();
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
            summaryOfChanges:
                '+FX multi-currency reconciliation & tax summary block added',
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

  static EnterpriseDocumentRecord recordExternalClientSignOff({
    required String docId,
    required String clientName,
    String? paymentReference,
  }) {
    final idx = _documents.indexWhere((d) => d.docId == docId);
    if (idx == -1) throw StateError('Document $docId not found');
    final current = _documents[idx];
    final ref = paymentReference?.trim().isEmpty ?? true
        ? current.clientPaymentRef
        : paymentReference!.trim();
    final updated = current.copyWith(
      clientSignedBy: clientName,
      clientPaymentRef: ref,
      activityTimeline: [
        ...current.activityTimeline,
        'External Client Portal sign-off by $clientName${ref != null ? ' (Payment Ref: $ref)' : ''}',
      ],
    );
    _documents[idx] = updated;
    AuditLogService.record(
      actorRole: 'EXTERNAL_CLIENT',
      actorName: clientName,
      businessId: current.businessId,
      action: 'EXTERNAL_CLIENT_SIGNED',
      details:
          'Client signed "${current.title}"${ref != null ? ' with payment ref $ref' : ''}',
    );
    return updated;
  }

  static List<SupplierPortalOrder> supplierOrdersForBusiness(
    String businessId, {
    String currencyCode = 'UGX',
  }) {
    final existing = _supplierOrders
        .where((o) => o.businessId == businessId)
        .toList();
    if (existing.isNotEmpty) return existing;
    final seed = [
      SupplierPortalOrder(
        poId: 'PO-${businessId.toUpperCase()}-101',
        businessId: businessId,
        supplierName: 'East Africa Cold-Chain & Wholesale Ltd',
        itemSummary: '450x Inventory Replenishment Units + Packaging',
        amount: currencyCode == 'UGX' ? 4850000 : 1350,
        currencyCode: currencyCode,
        status: 'IN_TRANSIT',
        onTimeScorePercent: 96.5,
        expectedDelivery: DateTime.now().add(const Duration(hours: 18)),
      ),
      SupplierPortalOrder(
        poId: 'PO-${businessId.toUpperCase()}-102',
        businessId: businessId,
        supplierName: 'Doha & Kampala Industrial Supplies',
        itemSummary: 'POS Thermal Rolls & Barcode Scanners (12 Units)',
        amount: currencyCode == 'UGX' ? 1950000 : 540,
        currencyCode: currencyCode,
        status: 'DELIVERED',
        onTimeScorePercent: 99.0,
        expectedDelivery: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ];
    _supplierOrders.addAll(seed);
    return seed;
  }

  static SupplierPortalOrder confirmSupplierDelivery({
    required String poId,
    required String supplierName,
  }) {
    final idx = _supplierOrders.indexWhere((o) => o.poId == poId);
    if (idx == -1) throw StateError('PO $poId not found');
    final current = _supplierOrders[idx];
    final updated = current.copyWith(status: 'VERIFIED');
    _supplierOrders[idx] = updated;
    AuditLogService.record(
      actorRole: 'EXTERNAL_SUPPLIER',
      actorName: supplierName,
      businessId: current.businessId,
      action: 'SUPPLIER_DELIVERY_VERIFIED',
      details: 'Verified delivery for $poId (${current.itemSummary})',
    );
    return updated;
  }

  static List<ExecutivePackArtifact> generatedPacksForBusiness(
    String businessId,
  ) => _generatedPacks.where((p) => p.businessId == businessId).toList();
  static ExecutivePackArtifact generateExecutivePack({
    required BusinessModel business,
    required List<DailyRecordModel> allRecords,
    required String packType,
    required String scheduleCadence,
    required String reportingCurrency,
    List<BusinessModel> peerBusinesses = const [],
  }) {
    return AppTelemetryService.traceSync('report_export', () {
      final bi = buildExecutiveBi(
        business: business,
        allRecords: allRecords,
        reportingCurrency: reportingCurrency,
        peerBusinesses: peerBusinesses,
      );
      final now = DateTime.now();
      final summary =
          '$packType ($scheduleCadence) • Sales: ${CurrencyService.format(bi.currentPeriodSales, reportingCurrency)} | 30d Forecast: ${CurrencyService.format(bi.projected30DaySales, reportingCurrency)} (${bi.confidencePercent}% confidence) | Branches Ranked: ${bi.branchRankings.length}';
      final pack = ExecutivePackArtifact(
        packId: 'pack_${business.id}_${now.microsecondsSinceEpoch}',
        businessId: business.id,
        packType: packType,
        scheduleCadence: scheduleCadence,
        reportingCurrency: reportingCurrency,
        generatedSummary: summary,
        generatedAt: now,
      );
      _generatedPacks.insert(0, pack);
      AuditLogService.record(
        actorRole: 'BOSS',
        actorName: business.bossName,
        businessId: business.id,
        action: 'EXECUTIVE_PACK_GENERATED',
        details: summary,
      );
      return pack;
    });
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
        guestShareToken:
            'tmgbusinessconsulting.com/${now.millisecondsSinceEpoch}',
        approvalChain: const ['Branch Worker', 'Business Owner'],
        currentApproverStep: 1,
        assignedReviewer: '@BusinessOwner',
        slaDueAt: now.add(const Duration(hours: 24)),
        versionHistory: [
          DocumentVersionDiff(
            version: 1,
            author: workerName,
            summaryOfChanges:
                'Created & digitally signed at Worker Terminal ($signatureText)',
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
      details:
          'Generated watermarked guest portal link for "$docTitle": $guestUrl',
    );
  }

  static EnterpriseDocumentRecord approveAndSignDocument({
    required String docId,
    required String signerName,
  }) {
    return AppTelemetryService.traceSync('document_approve', () {
      final idx = _documents.indexWhere((d) => d.docId == docId);
      if (idx == -1) throw StateError('Document $docId not found');
      final current = _documents[idx];
      final now = DateTime.now();
      final nextStep = (current.currentApproverStep + 1).clamp(
        0,
        current.approvalChain.length,
      );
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
            summaryOfChanges:
                'Executive approval & digital signature block stamped (Step $nextStep/${current.approvalChain.length})',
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
    final bizRecords = allRecords
        .where((r) => r.businessId == business.id && !r.isClosedDay)
        .toList();
    final totalSalesBase = bizRecords.fold<double>(
      0,
      (s, r) => s + r.totalSalesUGX,
    );
    final totalExpensesBase = bizRecords.fold<double>(
      0,
      (s, r) => s + r.totalExpensesUGX,
    );
    final profitBase = totalSalesBase - totalExpensesBase;
    final normalizedSales = CurrencyService.convert(
      totalSalesBase,
      baseCurrency,
      targetCurrency,
    );
    final normalizedProfit = CurrencyService.convert(
      profitBase,
      baseCurrency,
      targetCurrency,
    );
    final unitRate = CurrencyService.convert(1.0, baseCurrency, targetCurrency);
    const fxGainLoss = 0.0;
    const exposurePercent = 0.0;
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
      final brSales = CurrencyService.convert(
        brRecs.fold<double>(0, (s, r) => s + r.totalSalesUGX),
        baseCurrency,
        targetCurrency,
      );
      final brExp = CurrencyService.convert(
        brRecs.fold<double>(0, (s, r) => s + r.totalExpensesUGX),
        baseCurrency,
        targetCurrency,
      );
      final brProfit = brSales - brExp;
      final brMargin = brSales > 0 ? (brProfit / brSales) * 100.0 : 0.0;
      rawBranches.add(
        BranchPerformanceMetric(
          branchId: br.id,
          branchName: br.name,
          revenue: brSales,
          profit: brProfit,
          marginPercent: brMargin,
          rank: 0,
        ),
      );
    }
    rawBranches.sort((a, b) => b.revenue.compareTo(a.revenue));
    final rankedBranches = [
      for (int i = 0; i < rawBranches.length; i++)
        BranchPerformanceMetric(
          branchId: rawBranches[i].branchId,
          branchName: rawBranches[i].branchName,
          revenue: rawBranches[i].revenue,
          profit: rawBranches[i].profit,
          marginPercent: rawBranches[i].marginPercent,
          rank: i + 1,
        ),
    ];
    final staffMap = <String, List<DailyRecordModel>>{};
    for (final r in bizRecords) {
      final name = r.recordedByWorkerName.trim().isEmpty
          ? 'Branch Staff'
          : r.recordedByWorkerName.trim();
      staffMap.putIfAbsent(name, () => []).add(r);
    }
    final staffRankings = staffMap.entries.map((entry) {
      final rev = CurrencyService.convert(
        entry.value.fold<double>(0, (s, r) => s + r.totalSalesUGX),
        baseCurrency,
        targetCurrency,
      );
      final exp = CurrencyService.convert(
        entry.value.fold<double>(0, (s, r) => s + r.totalExpensesUGX),
        baseCurrency,
        targetCurrency,
      );
      return StaffProductivityMetric(
        workerName: entry.key,
        transactions: entry.value.length,
        revenue: rev,
        profit: rev - exp,
      );
    }).toList()..sort((a, b) => b.revenue.compareTo(a.revenue));
    final countryMap = <String, CountryPerformanceMetric>{};
    final fleet = peerBusinesses.isEmpty ? [business] : peerBusinesses;
    for (final b in fleet) {
      final bCode = b.currencyCode.trim().toUpperCase();
      final country = _countryForCurrency(bCode);
      final bRecs = allRecords
          .where((r) => r.businessId == b.id && !r.isClosedDay)
          .toList();
      final rev = CurrencyService.convert(
        bRecs.fold<double>(0, (s, r) => s + r.totalSalesUGX),
        bCode,
        targetCurrency,
      );
      final exp = CurrencyService.convert(
        bRecs.fold<double>(0, (s, r) => s + r.totalExpensesUGX),
        bCode,
        targetCurrency,
      );
      final existing = countryMap[country];
      final combinedRev = (existing?.revenue ?? 0.0) + rev;
      final combinedProfit = (existing?.profit ?? 0.0) + (rev - exp);
      countryMap[country] = CountryPerformanceMetric(
        countryName: country,
        currencyCode: bCode,
        revenue: combinedRev,
        profit: combinedProfit,
        marginPercent: combinedRev > 0
            ? (combinedProfit / combinedRev) * 100.0
            : 0.0,
        growthPercent: bRecs.isEmpty ? 0.0 : 8.5,
      );
    }
    final countries = countryMap.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    final totalWorkers = business.branches.fold<int>(
      0,
      (s, br) => s + br.workers.length,
    );
    final margin = normalizedSales > 0
        ? (normalizedProfit / normalizedSales) * 100.0
        : 0.0;
    final activeDays = bizRecords.isNotEmpty
        ? bizRecords.length.clamp(1, 30)
        : 1;
    final projectedSales = (normalizedSales / activeDays) * 30.0;
    final projectedProfit = (normalizedProfit / activeDays) * 30.0;
    final perWorker = totalWorkers > 0
        ? normalizedSales / totalWorkers
        : normalizedSales;
    final sampleScore = (bizRecords.length * 4).clamp(15, 35);
    final stabilityScore = margin >= 15 ? 32 : 22;
    final multiBranchScore = rankedBranches.length > 1 ? 25 : 20;
    final confidence = (sampleScore + stabilityScore + multiBranchScore).clamp(
      55,
      97,
    );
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
    final sampleScore = (recordCount * 4).clamp(15, 35);
    final stabilityScore = margin >= 15 ? 32 : 22;
    final multiBranchScore = 20;
    final confidence = (sampleScore + stabilityScore + multiBranchScore).clamp(
      55,
      97,
    );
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
      fxSnapshot: FxExposureSnapshot(
        baseCurrency: 'UGX',
        reportingCurrency: 'UGX',
        normalizedSales: totalSales,
        normalizedProfit: profit,
        fxGainLoss: 0,
        exposurePercent: 0,
        snapshotRate: 1.0,
      ),
      countryComparison: const [],
      branchRankings: const [],
      staffRankings: const [],
    );
  }

  static final Set<String> _sandboxTestedDevelopers = <String>{};

  static Map<String, String> generateDeveloperSandboxCredentials(
    String developerId, {
    int rotationVersion = 1,
  }) {
    final cleanDev = developerId.trim().isEmpty
        ? 'dev_default'
        : developerId.trim();
    final keyDigest = sha256
        .convert(utf8.encode('tmg_sandbox_key:$cleanDev:v$rotationVersion'))
        .toString()
        .substring(0, 16);
    final secretDigest = sha256
        .convert(utf8.encode('tmg_whsec:$cleanDev:v$rotationVersion'))
        .toString()
        .substring(0, 24);
    return {
      'developerId': cleanDev,
      'sandboxApiKey': 'tmg_test_${keyDigest}_v$rotationVersion',
      'webhookSigningSecret': 'whsec_$secretDigest',
      'rotationVersion': '$rotationVersion',
    };
  }

  static Map<String, dynamic> simulateSandboxWebhookEvent({
    required String developerId,
    String eventType = 'pos.receipt.created',
    String endpointUrl = 'https://partner.example',
    int rotationVersion = 1,
  }) {
    final creds = generateDeveloperSandboxCredentials(
      developerId,
      rotationVersion: rotationVersion,
    );
    final nowUtc = DateTime.now().toUtc().toIso8601String();
    final payload = jsonEncode({
      'event': eventType,
      'timestampUtc': nowUtc,
      'sandbox': true,
      'developerId': creds['developerId'],
      'data': {
        'receiptNumber': 'RCP-SBX-2026-0042',
        'grossAmount': 125000,
        'currencyCode': 'UGX',
        'outputVat': 22500,
      },
    });
    final hmac = Hmac(sha256, utf8.encode(creds['webhookSigningSecret']!));
    final sig = hmac.convert(utf8.encode(payload)).toString();
    _sandboxTestedDevelopers.add(creds['developerId']!);
    return {
      'delivered': true,
      'httpStatus': 200,
      'latencyMs': 42,
      'eventType': eventType,
      'endpointUrl': endpointUrl,
      'signatureHeader': 'sha256=$sig',
      'payloadPreview': payload,
    };
  }

  static Map<String, dynamic> evaluateAppCertificationPreflight({
    required String developerId,
    required String appName,
    String webhookUrl = 'https://partner.example',
    List<String> requestedPermissions = const [
      'read:invoices',
      'webhooks:manage',
    ],
  }) {
    final kycOk = isDeveloperFullyVerified(developerId);
    final nameOk = appName.trim().length >= 3;
    final httpsOk = webhookUrl.trim().toLowerCase().startsWith('https://');
    final scopesOk =
        requestedPermissions.isNotEmpty && requestedPermissions.length <= 6;
    final sandboxOk = _sandboxTestedDevelopers.contains(developerId.trim());

    final checks = <String, bool>{
      '4/4 Developer KYC Verified': kycOk,
      'Valid App Identity & Metadata': nameOk,
      'HTTPS Webhook Endpoint Validated': httpsOk,
      'Least-Privilege Scopes Declared': scopesOk,
      'Sandbox Webhook Event Tested': sandboxOk,
    };
    final passedCount = checks.values.where((v) => v).length;
    final scorePercent = ((passedCount / checks.length) * 100).round();
    final blockers = checks.entries
        .where((e) => !e.value)
        .map((e) => e.key)
        .toList();
    return {
      'readyForCertification': blockers.isEmpty,
      'scorePercent': scorePercent,
      'checks': checks,
      'blockers': blockers,
    };
  }

  static Map<String, String> issueCertificationBadge({
    required String developerId,
    required String appId,
    required String appName,
  }) {
    final raw = '$developerId|$appId|$appName|TMG_CERTIFIED_V53';
    final digest = sha256.convert(utf8.encode(raw)).toString();
    final shortCode = digest.substring(0, 8).toUpperCase();
    return {
      'certificateId': 'TMG-CERT-2026-$shortCode',
      'manifestSha256': digest,
      'issuer': 'TMG Enterprise Security & Ecosystem Authority',
      'status': 'CERTIFIED_ACTIVE',
    };
  }
}
