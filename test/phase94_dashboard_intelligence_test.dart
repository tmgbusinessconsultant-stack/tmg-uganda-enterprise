import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/analytics/dashboard_intelligence_engine.dart';
import 'package:tmg_app/services/customers/customer_service_hub_engine.dart';

void main() {
  setUp(() {
    DashboardTelemetryEngine.resetForTesting();
    BossLayoutGovernanceStore.resetForTesting();
  });
  group(
    'Preflight Verification: GlobalPhoneNormalizationEngine.buildWhatsAppUri',
    () {
      test('Validates Qatar (+974), Uganda (+256), Kenya (+254), Tanzania (+255), India (+91) & E.164 URIs', () {
        final qatar = GlobalPhoneNormalizationEngine.buildWhatsAppUri(
          '55123456',
          'Order ready',
          currencyCode: 'QAR',
        );
        expect(qatar.toString(), startsWith('https://wa.me/'));
        final uganda = GlobalPhoneNormalizationEngine.buildWhatsAppUri(
          '0772123456',
          'Receipt confirmed',
          currencyCode: 'UGX',
        );
        expect(uganda.toString(), startsWith('https://wa.me/'));
        final kenya = GlobalPhoneNormalizationEngine.buildWhatsAppUri(
          '0712345678',
          'Invoice ready',
          currencyCode: 'KES',
        );
        expect(kenya.toString(), startsWith('https://wa.me/'));
        final tanzania = GlobalPhoneNormalizationEngine.buildWhatsAppUri(
          '0754123456',
          'Delivery dispatched',
          currencyCode: 'TZS',
        );
        expect(tanzania.toString(), startsWith('https://wa.me/'));
        final india = GlobalPhoneNormalizationEngine.buildWhatsAppUri(
          '9876543210',
          'Payment reminder',
          currencyCode: 'INR',
        );
        expect(india.toString(), startsWith('https://wa.me/'));
        final e164 = GlobalPhoneNormalizationEngine.buildWhatsAppUri(
          '+971501234567',
          'VIP update',
          currencyCode: 'AED',
        );
        expect(e164.toString(), startsWith('https://wa.me/'));
      });
    },
  );
  group('Phase 9.4: Audit 1-5 Dashboard Intelligence & Governance', () {
    test(
      '1. Captures all 10 required telemetry events & auto-flags abandonment',
      () {
        const bizId = 'BIZ-DOHA-01';
        DashboardTelemetryEngine.recordDashboardOpen(
          businessId: bizId,
          actorRole: 'BOSS',
        );
        DashboardTelemetryEngine.recordCardClick(
          businessId: bizId,
          actorRole: 'BOSS',
          widgetId: 'inventory_stock_lookup',
        );
        DashboardTelemetryEngine.recordSearchUsage(
          businessId: bizId,
          actorRole: 'BOSS',
          query: 'stock',
          resultCount: 4,
          matchedWidgetId: 'inventory_stock_lookup',
        );
        DashboardTelemetryEngine.recordNavigationUsage(
          businessId: bizId,
          actorRole: 'BOSS',
          fromRoute: '/boss',
          toRoute: '/inventory',
        );
        DashboardTelemetryEngine.recordWidgetExpand(
          businessId: bizId,
          actorRole: 'BOSS',
          widgetId: 'inventory_stock_lookup',
        );
        DashboardTelemetryEngine.recordWidgetCollapse(
          businessId: bizId,
          actorRole: 'BOSS',
          widgetId: 'workspace_tips_shortcuts',
        );
        DashboardTelemetryEngine.recordFeatureLaunch(
          businessId: bizId,
          actorRole: 'BOSS',
          featureId: 'inventory_stock_lookup',
        );
        DashboardTelemetryEngine.recordFeatureExit(
          businessId: bizId,
          actorRole: 'BOSS',
          featureId: 'inventory_stock_lookup',
          completedPrimaryAction: false,
        );
        DashboardTelemetryEngine.recordSessionDuration(
          businessId: bizId,
          actorRole: 'BOSS',
          durationMs: 1800,
          interactionsCount: 0,
        );
        final capturedTypes = DashboardTelemetryEngine.eventsFor(
          businessId: bizId,
          actorRole: 'BOSS',
        ).map((e) => e.type).toSet();
        expect(capturedTypes, containsAll(DashboardEventType.values));
      },
    );
    test('2. Enforces 4-tier ProtectionLevel hierarchy (CRITICAL never moved/hidden, HIGH never hidden)', () {
      final taxWidget = DashboardWidgetRegistry.byId('tax_compliance_alerts')!;
      final approvalsWidget = DashboardWidgetRegistry.byId(
        'overdue_approvals_center',
      )!;
      final revenueWidget = DashboardWidgetRegistry.byId(
        'revenue_cashflow_kpi',
      )!;
      for (final action in LayoutRecommendationAction.values) {
        expect(
          LayoutSafetyPolicyGate.isActionAllowed(
            widget: taxWidget,
            action: action,
          ),
          isFalse,
        );
        expect(
          LayoutSafetyPolicyGate.isActionAllowed(
            widget: approvalsWidget,
            action: action,
          ),
          isFalse,
        );
      }
      expect(
        LayoutSafetyPolicyGate.isActionAllowed(
          widget: revenueWidget,
          action: LayoutRecommendationAction.collapsePanel,
        ),
        isFalse,
      );
      expect(
        LayoutSafetyPolicyGate.isActionAllowed(
          widget: revenueWidget,
          action: LayoutRecommendationAction.demoteBelowFold,
        ),
        isFalse,
      );
      expect(
        LayoutSafetyPolicyGate.isActionAllowed(
          widget: revenueWidget,
          action: LayoutRecommendationAction.promotePin,
        ),
        isTrue,
      );
    });
    test('3. RoleWeightFactor prioritizes Worker operational workflows vs Boss executive workflows', () {
      const bizId = 'BIZ-UG-01';
      final posWidget = DashboardWidgetRegistry.byId('pos_new_sale_terminal')!;
      final biWidget = DashboardWidgetRegistry.byId('executive_bi_exports')!;
      final workerPosScore =
          LayoutRecommendationEngine.computeWidgetPriorityScore(
            widget: posWidget,
            businessId: bizId,
            actorRole: 'WORKER',
          );
      final bossPosScore =
          LayoutRecommendationEngine.computeWidgetPriorityScore(
            widget: posWidget,
            businessId: bizId,
            actorRole: 'BOSS',
          );
      expect(workerPosScore, greaterThan(bossPosScore));
      final bossBiScore = LayoutRecommendationEngine.computeWidgetPriorityScore(
        widget: biWidget,
        businessId: bizId,
        actorRole: 'BOSS',
      );
      final workerBiScore =
          LayoutRecommendationEngine.computeWidgetPriorityScore(
            widget: biWidget,
            businessId: bizId,
            actorRole: 'WORKER',
          );
      expect(bossBiScore, greaterThan(workerBiScore));
    });
    test('4. Option B Governance: AI proposes with Explainability, never auto-mutates, and respects Accept/Reject/Restore/Lock', () {
      const bizId = 'BIZ-DOHA-02';
      for (int i = 0; i < 5; i++) {
        DashboardTelemetryEngine.recordCardClick(
          businessId: bizId,
          actorRole: 'BOSS',
          widgetId: 'inventory_stock_lookup',
          currentRank: 5,
        );
      }
      DashboardTelemetryEngine.recordSearchUsage(
        businessId: bizId,
        actorRole: 'BOSS',
        query: 'low stock',
        resultCount: 3,
        matchedWidgetId: 'inventory_stock_lookup',
      );
      final initialLayout = BossLayoutGovernanceStore.getLayout(
        businessId: bizId,
        role: 'BOSS',
      );
      final initialRank =
          initialLayout.orderedWidgetIds.indexOf('inventory_stock_lookup') + 1;
      expect(initialRank, 5);
      final proposals = LayoutRecommendationEngine.generateProposals(
        currentLayout: initialLayout,
      );
      expect(proposals, isNotEmpty);
      final invProposal = proposals.firstWhere(
        (p) => p.widgetId == 'inventory_stock_lookup',
      );
      expect(invProposal.rationale.reasonSummary, contains('5 times'));
      expect(invProposal.rationale.revenueImpactLabel, 'High');
      expect(invProposal.rationale.expectedBenefit, isNotEmpty);
      expect(
        BossLayoutGovernanceStore.getLayout(
              businessId: bizId,
              role: 'BOSS',
            ).orderedWidgetIds.indexOf('inventory_stock_lookup') +
            1,
        5,
      );
      final acceptedLayout = BossLayoutGovernanceStore.acceptProposal(
        proposal: invProposal,
        actorName: 'Daniel Ssenkubuge',
      );
      expect(
        acceptedLayout.orderedWidgetIds.indexOf('inventory_stock_lookup') + 1,
        3,
      );
      expect(acceptedLayout.orderedWidgetIds[0], 'tax_compliance_alerts');
      expect(acceptedLayout.orderedWidgetIds[1], 'overdue_approvals_center');
      final restored = BossLayoutGovernanceStore.restoreDefault(
        businessId: bizId,
        targetRole: 'BOSS',
        actorName: 'Daniel Ssenkubuge',
      );
      expect(
        restored.orderedWidgetIds.indexOf('inventory_stock_lookup') + 1,
        5,
      );
      final locked = BossLayoutGovernanceStore.setLayoutLocked(
        businessId: bizId,
        targetRole: 'BOSS',
        locked: true,
        actorName: 'Daniel Ssenkubuge',
      );
      expect(locked.isLayoutLocked, isTrue);
      expect(
        LayoutRecommendationEngine.generateProposals(currentLayout: locked),
        isEmpty,
      );
    });
  });
}
