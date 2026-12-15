import '../../core/models/money_amount.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/currency_service.dart';

class TmgPlanQuotaSpec {
  final String tierKey;
  final String displayName;
  final double monthlyPrice;
  final double yearlyPrice;
  final String pricingCurrency;
  final int maxDocuments; // -1 = unlimited
  final int maxScansPerMonth; // -1 = unlimited
  final int maxFileSizeMb;
  final bool aiAssistantEnabled;
  final bool workflowsEnabled;
  final bool retentionPoliciesEnabled;
  final bool eSignatureEnabled;
  final String retentionPolicyLevel; // 'none', 'basic', 'full'
  final String auditTrailLevel; // 'none', 'basic', 'immutable'
  final bool legalHoldEnabled;

  const TmgPlanQuotaSpec({
    required this.tierKey,
    required this.displayName,
    double? monthlyPrice,
    double? monthlyPriceUsd,
    double? yearlyPrice,
    double? yearlyPriceUsd,
    this.pricingCurrency = 'USD',
    required this.maxDocuments,
    required this.maxScansPerMonth,
    required this.maxFileSizeMb,
    required this.aiAssistantEnabled,
    required this.workflowsEnabled,
    required this.retentionPoliciesEnabled,
    required this.eSignatureEnabled,
    this.retentionPolicyLevel = 'none',
    this.auditTrailLevel = 'none',
    this.legalHoldEnabled = false,
  })  : monthlyPrice = monthlyPrice ?? monthlyPriceUsd ?? 0.0,
        yearlyPrice = yearlyPrice ?? yearlyPriceUsd ?? 0.0;

  double get monthlyPriceUsd => monthlyPrice;
  double get yearlyPriceUsd => yearlyPrice;

  MoneyAmount get monthlyPriceMoney =>
      MoneyAmount(amount: monthlyPrice, currencyCode: pricingCurrency);
  MoneyAmount get yearlyPriceMoney =>
      MoneyAmount(amount: yearlyPrice, currencyCode: pricingCurrency);

  bool get isUnlimitedDocuments => maxDocuments < 0;
  bool get isUnlimitedScans => maxScansPerMonth < 0;
  bool get hasAuditTrail => auditTrailLevel != 'none';
  bool get hasImmutableAuditLog => auditTrailLevel == 'immutable';

  factory TmgPlanQuotaSpec.fromMap(String key, Map<String, dynamic> m) {
    final wf = (m['workflowApprovals'] as bool?) ??
        (m['workflowsEnabled'] as bool?) ??
        false;
    final esig = (m['esignatures'] as bool?) ??
        (m['eSignatureEnabled'] as bool?) ??
        false;
    final rawRet = m['retentionPolicies'];
    final String retLevel;
    final bool retBool;
    if (rawRet is String) {
      retLevel = rawRet.toLowerCase();
      retBool = retLevel != 'none' && retLevel != 'false';
    } else if (rawRet is bool) {
      retBool = rawRet;
      retLevel = rawRet ? 'full' : 'none';
    } else {
      retBool = (m['retentionPoliciesEnabled'] as bool?) ?? false;
      retLevel = retBool ? 'full' : 'none';
    }
    final rawAudit = m['auditTrail'];
    final String auditLevel;
    if (rawAudit is String) {
      auditLevel = rawAudit.toLowerCase();
    } else if (rawAudit is bool) {
      auditLevel = rawAudit ? 'full' : 'none';
    } else if (m['immutableAuditLog'] == true) {
      auditLevel = 'immutable';
    } else {
      auditLevel = 'none';
    }
    return TmgPlanQuotaSpec(
      tierKey: key,
      displayName: (m['displayName'] as String?) ?? key,
      monthlyPriceUsd: (m['monthlyPriceUsd'] as num?)?.toDouble() ?? 0.0,
      yearlyPriceUsd: (m['yearlyPriceUsd'] as num?)?.toDouble() ?? 0.0,
      maxDocuments: (m['maxDocuments'] as num?)?.toInt() ?? 25,
      maxScansPerMonth: (m['maxScansPerMonth'] as num?)?.toInt() ?? 10,
      maxFileSizeMb: (m['maxFileSizeMb'] as num?)?.toInt() ?? 10,
      aiAssistantEnabled: (m['aiAssistantEnabled'] as bool?) ?? false,
      workflowsEnabled: wf,
      retentionPoliciesEnabled: retBool,
      eSignatureEnabled: esig,
      retentionPolicyLevel: retLevel,
      auditTrailLevel: auditLevel,
      legalHoldEnabled: (m['legalHold'] as bool?) ??
          (m['legalHoldEnabled'] as bool?) ??
          false,
    );
  }

  Map<String, dynamic> toMap() => {
        'tierKey': tierKey,
        'displayName': displayName,
        'monthlyPriceUsd': monthlyPriceUsd,
        'yearlyPriceUsd': yearlyPriceUsd,
        'maxDocuments': maxDocuments,
        'maxScansPerMonth': maxScansPerMonth,
        'maxFileSizeMb': maxFileSizeMb,
        'aiAssistantEnabled': aiAssistantEnabled,
        'workflowApprovals': workflowsEnabled,
        'workflowsEnabled': workflowsEnabled,
        'retentionPolicies': retentionPolicyLevel,
        'retentionPoliciesEnabled': retentionPoliciesEnabled,
        'esignatures': eSignatureEnabled,
        'eSignatureEnabled': eSignatureEnabled,
        'auditTrail': auditTrailLevel,
        'legalHold': legalHoldEnabled,
      };
}

class TmgQuotaCheckResult {
  final bool allowed;
  final String? blockReason;
  final String recommendedUpgradeTier;
  const TmgQuotaCheckResult({
    required this.allowed,
    this.blockReason,
    this.recommendedUpgradeTier = 'personal_premium',
  });
}

class TmgDynamicQuotaService {
  static final Map<String, TmgPlanQuotaSpec> _defaultSpecs = {
    'personal_free': const TmgPlanQuotaSpec(
      tierKey: 'personal_free',
      displayName: 'Personal Free',
      monthlyPriceUsd: 0,
      yearlyPriceUsd: 0,
      maxDocuments: 25,
      maxScansPerMonth: 10,
      maxFileSizeMb: 10,
      aiAssistantEnabled: false,
      workflowsEnabled: false,
      retentionPoliciesEnabled: false,
      eSignatureEnabled: false,
      retentionPolicyLevel: 'none',
      auditTrailLevel: 'none',
      legalHoldEnabled: false,
    ),
    'personal_premium': const TmgPlanQuotaSpec(
      tierKey: 'personal_premium',
      displayName: 'Personal Premium',
      monthlyPriceUsd: 9,
      yearlyPriceUsd: 90,
      maxDocuments: -1,
      maxScansPerMonth: -1,
      maxFileSizeMb: 100,
      aiAssistantEnabled: true,
      workflowsEnabled: false,
      retentionPoliciesEnabled: true,
      eSignatureEnabled: false,
      retentionPolicyLevel: 'basic',
      auditTrailLevel: 'basic',
      legalHoldEnabled: false,
    ),
    'business_free': const TmgPlanQuotaSpec(
      tierKey: 'business_free',
      displayName: 'Business Free',
      monthlyPriceUsd: 0,
      yearlyPriceUsd: 0,
      maxDocuments: 50,
      maxScansPerMonth: 25,
      maxFileSizeMb: 25,
      aiAssistantEnabled: false,
      workflowsEnabled: false,
      retentionPoliciesEnabled: false,
      eSignatureEnabled: false,
      retentionPolicyLevel: 'none',
      auditTrailLevel: 'none',
      legalHoldEnabled: false,
    ),
    'starter': const TmgPlanQuotaSpec(
      tierKey: 'starter',
      displayName: 'Starter',
      monthlyPriceUsd: 9,
      yearlyPriceUsd: 90,
      maxDocuments: 250,
      maxScansPerMonth: 100,
      maxFileSizeMb: 50,
      aiAssistantEnabled: true,
      workflowsEnabled: true,
      retentionPoliciesEnabled: false,
      eSignatureEnabled: true,
      retentionPolicyLevel: 'basic',
      auditTrailLevel: 'basic',
      legalHoldEnabled: false,
    ),
    'business': const TmgPlanQuotaSpec(
      tierKey: 'business',
      displayName: 'Business',
      monthlyPriceUsd: 19,
      yearlyPriceUsd: 190,
      maxDocuments: -1,
      maxScansPerMonth: -1,
      maxFileSizeMb: 250,
      aiAssistantEnabled: true,
      workflowsEnabled: true,
      retentionPoliciesEnabled: true,
      eSignatureEnabled: true,
      retentionPolicyLevel: 'full',
      auditTrailLevel: 'full',
      legalHoldEnabled: false,
    ),
    'enterprise': const TmgPlanQuotaSpec(
      tierKey: 'enterprise',
      displayName: 'Enterprise',
      monthlyPriceUsd: 49,
      yearlyPriceUsd: 490,
      maxDocuments: -1,
      maxScansPerMonth: -1,
      maxFileSizeMb: 1024,
      aiAssistantEnabled: true,
      workflowsEnabled: true,
      retentionPoliciesEnabled: true,
      eSignatureEnabled: true,
      retentionPolicyLevel: 'full',
      auditTrailLevel: 'immutable',
      legalHoldEnabled: true,
    ),
  };

  static Map<String, TmgPlanQuotaSpec> _activeSpecs =
      Map<String, TmgPlanQuotaSpec>.from(_defaultSpecs);
  static Map<String, TmgPlanQuotaSpec> get activeSpecs =>
      Map.unmodifiable(_activeSpecs);

  static void applyPlatformPricingConfig(Map<String, dynamic> docData) {
    final rawTiers = docData['tiers'];
    if (rawTiers is Map) {
      final updated = Map<String, TmgPlanQuotaSpec>.from(_defaultSpecs);
      rawTiers.forEach((key, value) {
        if (value is Map) {
          final k = key.toString().trim().toLowerCase();
          updated[k] = TmgPlanQuotaSpec.fromMap(
            k,
            Map<String, dynamic>.from(value),
          );
        }
      });
      _activeSpecs = updated;
    }
  }

  static void resetToDefaults() {
    _activeSpecs = Map<String, TmgPlanQuotaSpec>.from(_defaultSpecs);
  }

  static Future<void> syncFromFirestore({FirebaseFirestore? firestore}) async {
    try {
      final db = firestore ?? FirebaseFirestore.instance;
      final snap =
          await db.collection('platform_config').doc('pricing_v2').get();
      if (snap.exists && snap.data() != null) {
        applyPlatformPricingConfig(snap.data()!);
      }
    } catch (_) {
      // Offline-first fallback to cached/default specs
    }
  }

  static TmgPlanQuotaSpec resolveTier(String tierKey) {
    final normalized = tierKey.trim().toLowerCase();
    return _activeSpecs[normalized] ?? _defaultSpecs['personal_free']!;
  }

  static TmgQuotaCheckResult checkDocumentAddition({
    required String tierKey,
    required int currentDocCount,
    required int currentMonthScanCount,
    required bool isScan,
    required int fileSizeBytes,
  }) {
    final spec = resolveTier(tierKey);
    final recommended = tierKey.startsWith('personal')
        ? 'personal_premium'
        : 'business';
    final maxBytes = spec.maxFileSizeMb * 1024 * 1024;
    if (fileSizeBytes > maxBytes) {
      return TmgQuotaCheckResult(
        allowed: false,
        blockReason:
            'File size exceeds ${spec.displayName} limit (${spec.maxFileSizeMb} MB).',
        recommendedUpgradeTier: recommended,
      );
    }
    if (!spec.isUnlimitedDocuments && currentDocCount >= spec.maxDocuments) {
      return TmgQuotaCheckResult(
        allowed: false,
        blockReason:
            'Document quota reached (${spec.maxDocuments} documents on ${spec.displayName}).',
        recommendedUpgradeTier: recommended,
      );
    }
    if (isScan &&
        !spec.isUnlimitedScans &&
        currentMonthScanCount >= spec.maxScansPerMonth) {
      return TmgQuotaCheckResult(
        allowed: false,
        blockReason:
            'Monthly OCR scan quota reached (${spec.maxScansPerMonth} scans/month on ${spec.displayName}).',
        recommendedUpgradeTier: recommended,
      );
    }
    return const TmgQuotaCheckResult(allowed: true);
  }
}
