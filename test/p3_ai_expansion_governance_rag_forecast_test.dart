import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/services/analytics/ai_executive_copilot_engine.dart';
import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p3_hive_');
    Hive.init(dir.path);
  });

  setUp(() {
    AiGovernancePolicyService.clearForTest();
    TenantScopedRagEngine.clearForTest();
    ApprovalWorkflowEngine.clearForTest();
  });
  test('P3: Default-deny AI gateway check until explicit tenant consent & allowlist verification', () async {
    const bizId = 'biz_p3_alpha';
    // 1. Default policy blocks gateway calls until explicit tenant consent is granted
    final blockedDefault = await AiGovernancePolicyService.evaluateGatewayCall(
      businessId: bizId,
      requestedModel: 'gemini-2.5-flash',
    );
    expect(blockedDefault.allowed, isFalse);
    // 2. Grant consent with strict Google Gemini allowlist
    await AiGovernancePolicyService.savePolicy(
      policy: TenantAiGovernancePolicy(
        businessId: bizId,
        consentGranted: true,
        ragEnabled: true,
        workflowAutomationEnabled: true,
        retentionDays: 14,
        allowedProviders: const ['google'],
        allowedModels: const ['gemini-2.5-flash'],
        updatedAt: DateTime.now().toUtc(),
      ),
      actorRole: 'BOSS',
      actorName: 'Owner Alpha',
    );
    final allowed = await AiGovernancePolicyService.evaluateGatewayCall(
      businessId: bizId,
      requestedModel: 'gemini-2.5-flash',
    );
    expect(allowed.allowed, isTrue);
    expect(allowed.resolvedProvider, 'google');
    // 3. Disallowed provider/model is rejected and audited
    final blockedProvider = await AiGovernancePolicyService.evaluateGatewayCall(
      businessId: bizId,
      requestedModel: 'gpt-4o',
    );
    expect(blockedProvider.allowed, isFalse);
    final logs = await AuditLogService.all(businessId: bizId);
    expect(logs.any((l) => l.action == 'AI_GATEWAY_BLOCKED'), isTrue);
  });
  test('P3: Tenant-scoped RAG enforces strict tenant isolation and retention expiry', () async {
    const tenantA = 'biz_rag_a';
    const tenantB = 'biz_rag_b';
    await AiGovernancePolicyService.savePolicy(
      policy: TenantAiGovernancePolicy(
        businessId: tenantA,
        consentGranted: true,
        ragEnabled: true,
        retentionDays: 7,
        updatedAt: DateTime.now().toUtc(),
      ),
      actorRole: 'BOSS',
      actorName: 'Owner A',
    );
    final now = DateTime.now().toUtc();
    TenantScopedRagEngine.indexDocument(
      TenantRagDocument(
        id: 'doc_a_fresh',
        businessId: tenantA,
        domain: 'procurement',
        title: 'Supplier Contract Terms',
        content: 'Net 30 payment terms for Kampala warehouse stock.',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    );
    TenantScopedRagEngine.indexDocument(
      TenantRagDocument(
        id: 'doc_a_expired',
        businessId: tenantA,
        domain: 'procurement',
        title: 'Expired Supplier Quote',
        content: 'Old supplier pricing from last quarter.',
        createdAt: now.subtract(const Duration(days: 20)),
      ),
    );
    TenantScopedRagEngine.indexDocument(
      TenantRagDocument(
        id: 'doc_b_secret',
        businessId: tenantB,
        domain: 'procurement',
        title: 'Tenant B Confidential Supplier',
        content: 'Secret pricing for Tenant B only.',
        createdAt: now,
      ),
    );
    final eval = await TenantScopedRagEngine.retrieveAndEvaluate(
      businessId: tenantA,
      query: 'supplier pricing terms',
    );
    expect(eval.crossTenantLeakDetected, isFalse);
    expect(eval.matchedDocuments.map((d) => d.id), ['doc_a_fresh']);
    expect(eval.groundednessScore, greaterThan(0.0));
  });
  test(
    'P3: Forecasting, risk analysis & human-in-the-loop workflow automation',
    () async {
      final store = TmgStore();
      final bizId = store.activeBusiness.id;
      const insight = ExecutiveInsight(
        category: 'Inventory & Supply',
        severity: InsightSeverity.critical,
        title: 'Low-Stock Reorder Trigger',
        finding: '3 core SKUs below safety stock.',
        recommendedAction: 'Stage replenishment purchase order.',
        estimatedImpact: 'Prevent stockout',
        actionType: ExecutiveActionType.createReplenishmentPo,
        actionLabel: 'Stage PO',
      );
      // Blocked before consent
      final blockedReq =
          await AiForecastingAndAutomationEngine.stageApprovedWorkflowAction(
            store: store,
            branchId: 'MAIN',
            insight: insight,
            estimatedAmount: 450000,
          );
      expect(blockedReq, isNull);
      // Enable tenant AI consent + workflow automation
      await AiGovernancePolicyService.savePolicy(
        policy: TenantAiGovernancePolicy(
          businessId: bizId,
          consentGranted: true,
          workflowAutomationEnabled: true,
          updatedAt: DateTime.now().toUtc(),
        ),
        actorRole: 'BOSS',
        actorName: 'Owner',
      );
      final stagedReq =
          await AiForecastingAndAutomationEngine.stageApprovedWorkflowAction(
            store: store,
            branchId: 'MAIN',
            insight: insight,
            estimatedAmount: 450000,
          );
      expect(stagedReq, isNotNull);
      expect(stagedReq!.status, ApprovalDecisionStatus.pending);
      expect(stagedReq.requiredRole, 'BOSS');
      final forecast = AiForecastingAndAutomationEngine.forecastFinancials(
        store: store,
        horizonDays: 30,
      );
      expect(forecast.horizonDays, 30);
      expect(forecast.compositeRiskScore, inInclusiveRange(0.0, 100.0));
    },
  );
}
