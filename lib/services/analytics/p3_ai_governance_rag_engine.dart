import 'dart:convert';
import 'dart:math' as math;

import 'package:hive/hive.dart';

import '../governance/approval_workflow_engine.dart';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';
import 'ai_executive_copilot_engine.dart';
import 'multi_branch_command_engine.dart';

enum AiTaskTier { fast, balanced, reasoning, forecasting }

class TenantAiGovernancePolicy {
  final String businessId;
  final bool consentGranted;
  final bool ragEnabled;
  final bool workflowAutomationEnabled;
  final int retentionDays;
  final List<String> allowedProviders;
  final List<String> allowedModels;
  final String updatedBy;
  final DateTime updatedAt;

  const TenantAiGovernancePolicy({
    required this.businessId,
    this.consentGranted = false,
    this.ragEnabled = true,
    this.workflowAutomationEnabled = true,
    this.retentionDays = 30,
    this.allowedProviders = const ['google'],
    this.allowedModels = const [
      'gemini-2.5-flash',
      'gemini-2.5-flash-lite',
      'gemini-2.5-pro',
      'gemini-2.0-flash',
    ],
    this.updatedBy = 'SYSTEM',
    required this.updatedAt,
  });

  TenantAiGovernancePolicy copyWith({
    bool? consentGranted,
    bool? ragEnabled,
    bool? workflowAutomationEnabled,
    int? retentionDays,
    List<String>? allowedProviders,
    List<String>? allowedModels,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    return TenantAiGovernancePolicy(
      businessId: businessId,
      consentGranted: consentGranted ?? this.consentGranted,
      ragEnabled: ragEnabled ?? this.ragEnabled,
      workflowAutomationEnabled:
          workflowAutomationEnabled ?? this.workflowAutomationEnabled,
      retentionDays: retentionDays ?? this.retentionDays,
      allowedProviders: allowedProviders ?? this.allowedProviders,
      allowedModels: allowedModels ?? this.allowedModels,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'businessId': businessId,
    'consentGranted': consentGranted,
    'ragEnabled': ragEnabled,
    'workflowAutomationEnabled': workflowAutomationEnabled,
    'retentionDays': retentionDays,
    'allowedProviders': allowedProviders,
    'allowedModels': allowedModels,
    'updatedBy': updatedBy,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory TenantAiGovernancePolicy.fromMap(Map<String, dynamic> m) =>
      TenantAiGovernancePolicy(
        businessId: (m['businessId'] ?? '').toString(),
        consentGranted: m['consentGranted'] == true,
        ragEnabled: m['ragEnabled'] != false,
        workflowAutomationEnabled: m['workflowAutomationEnabled'] != false,
        retentionDays: (m['retentionDays'] as num?)?.toInt() ?? 30,
        allowedProviders: List<String>.from(
          (m['allowedProviders'] as List?)?.map((e) => e.toString()) ??
              const ['google'],
        ),
        allowedModels: List<String>.from(
          (m['allowedModels'] as List?)?.map((e) => e.toString()) ??
              const ['gemini-3.5-flash-lite', 'gemini-3.5-pro'],
        ),
        updatedBy: (m['updatedBy'] ?? 'SYSTEM').toString(),
        updatedAt:
            DateTime.tryParse((m['updatedAt'] ?? '').toString()) ??
            DateTime.now().toUtc(),
      );
}

class AiGatewayPolicyCheck {
  final bool allowed;
  final String resolvedProvider;
  final String resolvedModel;
  final String reason;

  const AiGatewayPolicyCheck({
    required this.allowed,
    required this.resolvedProvider,
    required this.resolvedModel,
    required this.reason,
  });
}

class TenantRagDocument {
  final String id;
  final String businessId;
  final String branchId;
  final String domain;
  final String title;
  final String content;
  final DateTime createdAt;

  const TenantRagDocument({
    required this.id,
    required this.businessId,
    this.branchId = 'ALL',
    required this.domain,
    required this.title,
    required this.content,
    required this.createdAt,
  });
}

class RagRetrievalEvaluation {
  final String businessId;
  final String query;
  final List<TenantRagDocument> matchedDocuments;
  final double groundednessScore;
  final bool crossTenantLeakDetected;

  const RagRetrievalEvaluation({
    required this.businessId,
    required this.query,
    required this.matchedDocuments,
    required this.groundednessScore,
    required this.crossTenantLeakDetected,
  });
}

class FinancialForecastReport {
  final String businessId;
  final int horizonDays;
  final double projectedRevenue;
  final double projectedExpenses;
  final double projectedNetCashflow;
  final double confidenceScore;
  final double compositeRiskScore;
  final List<String> riskDrivers;

  const FinancialForecastReport({
    required this.businessId,
    required this.horizonDays,
    required this.projectedRevenue,
    required this.projectedExpenses,
    required this.projectedNetCashflow,
    required this.confidenceScore,
    required this.compositeRiskScore,
    required this.riskDrivers,
  });
}

class AiGovernancePolicyService {
  static const String _boxName = 'tmg_ai_governance_policies_v1';
  static final Map<String, TenantAiGovernancePolicy> _cache =
      <String, TenantAiGovernancePolicy>{};

  static void clearForTest() => _cache.clear();

  static String inferProvider(String model) {
    final m = model.trim().toLowerCase();
    if (m.startsWith('gemini')) return 'google';
    if (m.startsWith('gpt') || m.startsWith('o1') || m.startsWith('o3')) {
      return 'openai';
    }
    if (m.startsWith('claude')) return 'anthropic';
    return 'unknown';
  }

  static Future<TenantAiGovernancePolicy> getPolicy(String businessId) async {
    final cleanId = businessId.trim();
    if (_cache.containsKey(cleanId)) {
      return _cache[cleanId]!;
    }
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final raw = box.get(cleanId);
      if (raw is String && raw.isNotEmpty) {
        final parsed = TenantAiGovernancePolicy.fromMap(
          Map<String, dynamic>.from(jsonDecode(raw) as Map),
        );
        _cache[cleanId] = parsed;
        return parsed;
      }
    } catch (_) {}
    final fallback = TenantAiGovernancePolicy(
      businessId: cleanId,
      updatedAt: DateTime.now().toUtc(),
    );
    _cache[cleanId] = fallback;
    return fallback;
  }

  static Future<TenantAiGovernancePolicy> savePolicy({
    required TenantAiGovernancePolicy policy,
    required String actorRole,
    required String actorName,
  }) async {
    final normalizedRole = actorRole.trim().toUpperCase();
    if (!const {
      'ADMIN',
      'BOSS',
      'OWNER',
      'MANAGER',
      'SYSTEM',
    }.contains(normalizedRole)) {
      throw StateError(
        'Unauthorized role ($actorRole) cannot modify tenant AI governance policy.',
      );
    }
    final cleanId = policy.businessId.trim();
    final normalized = policy.copyWith(
      retentionDays: policy.retentionDays.clamp(1, 3650),
      updatedBy: actorName,
      updatedAt: DateTime.now().toUtc(),
    );
    _cache[cleanId] = normalized;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.put(cleanId, jsonEncode(normalized.toMap()));
    } catch (_) {}
    await AuditLogService.record(
      actorRole: actorRole,
      actorName: actorName,
      businessId: cleanId,
      action: normalized.consentGranted
          ? 'AI_GOVERNANCE_UPDATED'
          : 'AI_CONSENT_REVOKED',
      details:
          'consent=${normalized.consentGranted}, rag=${normalized.ragEnabled}, automation=${normalized.workflowAutomationEnabled}, retentionDays=${normalized.retentionDays}, models=${normalized.allowedModels.join(",")}',
    );
    return normalized;
  }

  static const Map<String, String> legacyModelMigrations = {
    'gemini-3.5-flash-lite': 'gemini-2.5-flash-lite',
    'gemini-3.5-pro': 'gemini-2.5-pro',
  };

  static const Set<String> approvedRegistryModels = {
    'gemini-2.5-flash',
    'gemini-2.5-flash-lite',
    'gemini-2.5-pro',
    'gemini-2.0-flash',
  };

  static List<String> normalizeAllowedModels(List<String> rawModels) {
    final normalized = <String>{};
    for (final raw in rawModels) {
      final clean = raw.trim();
      if (clean.isEmpty) continue;
      final mapped = legacyModelMigrations[clean] ?? clean;
      if (approvedRegistryModels.contains(mapped)) {
        normalized.add(mapped);
      }
    }
    return normalized.toList(growable: false);
  }

  static String selectModelForTier({
    required TenantAiGovernancePolicy policy,
    required AiTaskTier tier,
  }) {
    final preferred = switch (tier) {
      AiTaskTier.fast => 'gemini-2.5-flash-lite',
      AiTaskTier.balanced => 'gemini-2.5-flash',
      AiTaskTier.reasoning => 'gemini-2.5-pro',
      AiTaskTier.forecasting => 'gemini-2.5-pro',
    };
    final effectiveAllowed = normalizeAllowedModels(policy.allowedModels);
    if (effectiveAllowed.contains(preferred)) {
      return preferred;
    }
    return effectiveAllowed.isNotEmpty ? effectiveAllowed.first : preferred;
  }

  static Future<AiGatewayPolicyCheck> evaluateGatewayCall({
    required String businessId,
    required String requestedModel,
    String actorRole = 'SYSTEM',
    String actorName = 'AI Gateway',
    bool enforceConsent = true,
  }) async {
    final cleanId = businessId.trim();
    if (cleanId.isEmpty) {
      return const AiGatewayPolicyCheck(
        allowed: false,
        resolvedProvider: 'none',
        resolvedModel: '',
        reason: 'Missing tenant businessId.',
      );
    }
    final policy = await getPolicy(cleanId);
    final provider = inferProvider(requestedModel);

    if (enforceConsent && !policy.consentGranted) {
      await AuditLogService.record(
        actorRole: actorRole,
        actorName: actorName,
        businessId: cleanId,
        action: 'AI_GATEWAY_BLOCKED',
        details:
            'Blocked model $requestedModel: explicit tenant AI consent not granted.',
      );
      return AiGatewayPolicyCheck(
        allowed: false,
        resolvedProvider: provider,
        resolvedModel: requestedModel,
        reason: 'Explicit tenant AI consent is not granted.',
      );
    }

    if (!policy.allowedProviders
        .map((e) => e.toLowerCase())
        .contains(provider)) {
      await AuditLogService.record(
        actorRole: actorRole,
        actorName: actorName,
        businessId: cleanId,
        action: 'AI_GATEWAY_BLOCKED',
        details:
            'Blocked provider $provider for model $requestedModel by tenant policy.',
      );
      return AiGatewayPolicyCheck(
        allowed: false,
        resolvedProvider: provider,
        resolvedModel: requestedModel,
        reason: 'AI provider "$provider" is restricted by tenant policy.',
      );
    }

    if (!policy.allowedModels.contains(requestedModel)) {
      await AuditLogService.record(
        actorRole: actorRole,
        actorName: actorName,
        businessId: cleanId,
        action: 'AI_GATEWAY_BLOCKED',
        details: 'Blocked disallowed model $requestedModel by tenant policy.',
      );
      return AiGatewayPolicyCheck(
        allowed: false,
        resolvedProvider: provider,
        resolvedModel: requestedModel,
        reason: 'AI model "$requestedModel" is not in tenant allowlist.',
      );
    }
    return AiGatewayPolicyCheck(
      allowed: true,
      resolvedProvider: provider,
      resolvedModel: requestedModel,
      reason: 'Authorized under tenant AI governance policy.',
    );
  }
}

class TenantScopedRagEngine {
  static final List<TenantRagDocument> _corpus = [];
  static void clearForTest() => _corpus.clear();
  static void indexDocument(TenantRagDocument doc) {
    _corpus.removeWhere((d) => d.id == doc.id);
    _corpus.add(doc);
  }

  static int purgeExpiredDocuments({
    required String businessId,
    required int retentionDays,
    DateTime? nowUtc,
  }) {
    final cutoff = (nowUtc ?? DateTime.now().toUtc()).subtract(
      Duration(days: retentionDays),
    );
    final before = _corpus.length;
    _corpus.removeWhere(
      (d) => d.businessId == businessId && d.createdAt.toUtc().isBefore(cutoff),
    );
    return before - _corpus.length;
  }

  static Future<RagRetrievalEvaluation> retrieveAndEvaluate({
    required String businessId,
    required String query,
    String? branchId,
    int topK = 5,
  }) async {
    final cleanBiz = businessId.trim();
    final policy = await AiGovernancePolicyService.getPolicy(cleanBiz);
    if (!policy.consentGranted || !policy.ragEnabled) {
      return RagRetrievalEvaluation(
        businessId: cleanBiz,
        query: query,
        matchedDocuments: const [],
        groundednessScore: 0.0,
        crossTenantLeakDetected: false,
      );
    }
    purgeExpiredDocuments(
      businessId: cleanBiz,
      retentionDays: policy.retentionDays,
    );
    final tokens = query
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length >= 2)
        .toSet();
    final scoped = _corpus.where((doc) {
      if (doc.businessId != cleanBiz) return false;
      if (branchId != null &&
          branchId.isNotEmpty &&
          doc.branchId != 'ALL' &&
          doc.branchId != branchId) {
        return false;
      }
      return true;
    }).toList();
    final scored = <MapEntry<TenantRagDocument, double>>[];
    for (final doc in scoped) {
      final haystack = '${doc.title} ${doc.domain} ${doc.content}'
          .toLowerCase();
      if (tokens.isEmpty) {
        scored.add(MapEntry(doc, 0.5));
        continue;
      }
      int hits = 0;
      for (final tok in tokens) {
        if (haystack.contains(tok)) hits++;
      }
      if (hits > 0) {
        scored.add(MapEntry(doc, hits / tokens.length));
      }
    }
    scored.sort((a, b) => b.value.compareTo(a.value));
    final top = scored.take(topK).toList();
    final matchedDocs = top.map((e) => e.key).toList();
    final leakDetected = matchedDocs.any((d) => d.businessId != cleanBiz);
    final avgScore = top.isEmpty
        ? 0.0
        : double.parse(
            (top.fold(0.0, (s, e) => s + e.value) / top.length)
                .clamp(0.0, 1.0)
                .toStringAsFixed(3),
          );
    return RagRetrievalEvaluation(
      businessId: cleanBiz,
      query: query,
      matchedDocuments: matchedDocs,
      groundednessScore: leakDetected ? 0.0 : avgScore,
      crossTenantLeakDetected: leakDetected,
    );
  }
}

class AiForecastingAndAutomationEngine {
  static FinancialForecastReport forecastFinancials({
    required TmgStore store,
    int horizonDays = 30,
  }) {
    final biz = store.activeBusiness;
    final matrix = MultiBranchCommandEngine.buildBranchMatrix(store);
    final totalSales = matrix.fold<double>(0.0, (s, b) => s + b.totalSales);
    final totalExpenses = matrix.fold<double>(
      0.0,
      (s, b) => s + b.totalExpenses,
    );
    final lowStockCount = matrix.fold(0, (s, b) => s + b.lowStockCount);
    final dailySales = totalSales / 30.0;
    final dailyExpenses = totalExpenses / 30.0;
    final scale = math.max(1, horizonDays);
    final projectedRev = double.parse((dailySales * scale).toStringAsFixed(2));
    final projectedExp = double.parse(
      (dailyExpenses * scale).toStringAsFixed(2),
    );
    final projectedNet = double.parse(
      (projectedRev - projectedExp).toStringAsFixed(2),
    );
    final drivers = <String>[];
    double risk = 15.0;
    if (projectedNet < 0) {
      risk += 35.0;
      drivers.add('Projected net cashflow deficit over ${scale}d horizon.');
    }
    if (totalSales > 0 && (totalExpenses / totalSales) > 0.8) {
      risk += 20.0;
      drivers.add('Expense-to-revenue ratio exceeds 80%.');
    }
    if (lowStockCount > 0) {
      risk += math.min(25.0, lowStockCount * 5.0);
      drivers.add(
        '$lowStockCount low-stock SKU(s) threaten fulfillment continuity.',
      );
    }
    if (totalSales == 0) {
      risk += 15.0;
      drivers.add(
        'Insufficient historical sales volume; baseline confidence reduced.',
      );
    }
    final confidence = totalSales > 0 ? 0.82 : 0.45;
    return FinancialForecastReport(
      businessId: biz.id,
      horizonDays: scale,
      projectedRevenue: projectedRev,
      projectedExpenses: projectedExp,
      projectedNetCashflow: projectedNet,
      confidenceScore: confidence,
      compositeRiskScore: risk.clamp(0.0, 100.0),
      riskDrivers: drivers,
    );
  }

  /// Stages an AI-recommended workflow action into ApprovalWorkflowEngine only when
  /// explicit tenant AI consent + workflowAutomationEnabled are active.
  static Future<GovernanceApprovalRequest?> stageApprovedWorkflowAction({
    required TmgStore store,
    required String branchId,
    required ExecutiveInsight insight,
    required double estimatedAmount,
  }) async {
    final biz = store.activeBusiness;
    final policy = await AiGovernancePolicyService.getPolicy(biz.id);
    if (!policy.consentGranted || !policy.workflowAutomationEnabled) {
      await AuditLogService.record(
        actorRole: store.currentUserRole ?? 'SYSTEM',
        actorName: 'AI Workflow Automation',
        businessId: biz.id,
        action: 'AI_WORKFLOW_BLOCKED',
        details:
            'Blocked automated staging for "${insight.title}" due to tenant AI governance policy.',
      );
      return null;
    }
    final domain = switch (insight.actionType) {
      ExecutiveActionType.createReplenishmentPo => ApprovalDomain.purchaseOrder,
      ExecutiveActionType.scheduleAssetMaintenance => ApprovalDomain.expense,
      ExecutiveActionType.approvePendingQueue => ApprovalDomain.purchaseOrder,
      ExecutiveActionType.expediteCrmFollowUps =>
        ApprovalDomain.discountOverride,
    };
    final req = ApprovalWorkflowEngine.submitApprovalRequest(
      store: store,
      branchId: branchId,
      domain: domain,
      title: '[AI Proposed] ${insight.title}',
      amount: estimatedAmount,
      requiredRole: 'BOSS',
    );
    await AuditLogService.record(
      actorRole: store.currentUserRole ?? 'SYSTEM',
      actorName: 'AI Workflow Automation',
      businessId: biz.id,
      action: 'AI_WORKFLOW_STAGED',
      details:
          'Staged approval request ${req.id} for "${insight.title}" (${insight.actionType.name}).',
    );
    return req;
  }
}
