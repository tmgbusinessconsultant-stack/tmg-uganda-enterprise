import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/features/dashboard/widgets/boss_language_and_scorecard_console.dart';
import 'package:tmg_app/services/analytics/dashboard_intelligence_engine.dart';
import 'package:tmg_app/services/analytics/enterprise_effectiveness_scorecard.dart';
import 'package:tmg_app/services/governance/executive_governance_export_service.dart';
import 'package:tmg_app/services/governance/governance_trend_and_health_engine.dart';
import 'package:tmg_app/services/resilience/self_healing_resilience_engine.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  late Directory tempDir;
  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase98_test_');
    Hive.init(tempDir.path);
  });
  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (e) {
      // Ignore close error on Windows
    }
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (e) {
      // Ignore temp folder lock on Windows
    }
  });
  setUp(() {
    LanguageGovernancePolicyStore.resetForTesting();
    SelfHealingResilienceEngine.resetForTesting();
    AdoptionTelemetryStore.resetForTesting();
  });
  group('Phase 9.8 (v3.66.0): Governance Trend Analytics & Health Scoring', () {
    test(
      '1. Computes Today / 7D / 30D / 90D window trends accurately',
      () async {
        final bizId = 'biz_phase98_trends_';
        await AuditLogService.record(
          businessId: bizId,
          actorName: 'Boss',
          actorRole: 'BOSS',
          action: 'LANGUAGE_POLICY_UPDATED',
          details: 'Switched to AR',
        );
        DashboardTelemetryEngine.recordDashboardOpen(
          businessId: bizId,
          actorRole: 'BOSS',
        );
        final trends = await GovernanceTrendAndHealthEngine.evaluateAllWindows(
          businessId: bizId,
        );
        expect(trends.keys, containsAll(GovernanceTrendWindow.values));
        expect(trends[GovernanceTrendWindow.today]!.dashboardOpens, 1);
        expect(
          trends[GovernanceTrendWindow.days7]!.policyChanges,
          greaterThanOrEqualTo(1),
        );
        expect(
          trends[GovernanceTrendWindow.days30]!.selfHealingSuccessPercent,
          100.0,
        );
      },
    );
    test('2. Computes weighted Governance Health Score (0-100) and embeds in Executive Export', () async {
      const bizId = 'biz_phase98_health';
      AdoptionTelemetryStore.recordLanguageUsage(
        language: SupportedLanguage.arabic,
      );
      AdoptionTelemetryStore.recordRtlPdfRender(succeeded: true);
      for (int i = 0; i < 5; i++) {
        DashboardTelemetryEngine.recordDashboardOpen(
          businessId: bizId,
          actorRole: 'BOSS',
        );
      }
      await AuditLogService.record(
        businessId: bizId,
        actorName: 'Boss',
        actorRole: 'BOSS',
        action: 'LANGUAGE_POLICY_CLOUD_SYNCED',
        details: 'Synced AR policy • cloud=true',
      );
      final health = await GovernanceTrendAndHealthEngine.computeHealthScore(
        businessId: bizId,
      );
      expect(health.totalScore, 100);
      expect(health.band, GovernanceHealthBand.excellent);
      expect(health.activeRisks, isEmpty);
      final bundle = await ExecutiveGovernanceExportService.buildBundle(
        businessId: bizId,
        bossName: 'Boss Sarah',
      );
      final jsonMap = jsonDecode(bundle.toJsonString()) as Map<String, dynamic>;
      expect(jsonMap['schemaVersion'], 'v3.66.0');
      expect(jsonMap['governanceHealth']['totalScore'], 100);
      expect(jsonMap['windowTrends']['days90']['dashboardOpens'], 5);
      expect(bundle.toCsvString(), contains('"0-100"'));
      expect(bundle.toCsvString(), contains('(Excellent)"'));
    });
    testWidgets(
      '3. Console shows "No Data" when 0 language samples exist and renders Health Score + Trend Chips',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: BossLanguageAndScorecardConsole(
                  businessId: 'biz_phase98_ui',
                  bossName: 'Boss Daniel',
                  currencyCode: 'UGX',
                ),
              ),
            ),
          ),
        );
        for (int i = 0; i < 15; i++) {
          await tester.runAsync(
            () => Future.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(
          find.textContaining('4-Language Adoption: No Data'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('governance_health_score_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('trend_window_days30')),
          findsOneWidget,
        );
      },
    );
  });
}
