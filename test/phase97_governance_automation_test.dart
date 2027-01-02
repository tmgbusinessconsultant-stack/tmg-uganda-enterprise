import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/features/dashboard/widgets/boss_language_and_scorecard_console.dart';
import 'package:tmg_app/services/analytics/enterprise_effectiveness_scorecard.dart';
import 'package:tmg_app/services/governance/executive_governance_export_service.dart';
import 'package:tmg_app/services/governance/governance_automation_engine.dart';
import 'package:tmg_app/services/resilience/self_healing_resilience_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase97_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (_) {}
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  setUp(() {
    LanguageGovernancePolicyStore.resetForTesting();
    SelfHealingResilienceEngine.resetForTesting();
    AdoptionTelemetryStore.resetForTesting();
    GovernanceAutomationEngine.resetForTesting();
  });

  group(
    'Phase 9.7 (v3.65.0): Governance Intelligence & Executive Automation',
    () {
      test('1. Startup Hydration restores language policy & Kill Switch state before dashboard opens', () async {
        const bizId = 'biz_phase97_hydrate';
        LanguageGovernancePolicyStore.setBusinessLanguagePolicy(
          businessId: bizId,
          defaultLanguage: SupportedLanguage.arabic,
          strictVerifiedOnly: true,
        );
        await ExecutiveGovernanceExportService.syncLanguagePolicyAcrossDevices(
          businessId: bizId,
          actorName: 'Boss Tariq',
        );
        await GovernanceAutomationEngine.persistKillSwitchState(
          businessId: bizId,
          enabled: false,
        );

        LanguageGovernancePolicyStore.resetForTesting();
        SelfHealingResilienceEngine.resetForTesting();
        expect(
          LanguageGovernancePolicyStore.defaultLanguageForBusiness(bizId),
          SupportedLanguage.english,
        );
        expect(SelfHealingResilienceEngine.isSelfHealingEnabled, isTrue);

        final snap = await GovernanceAutomationEngine.hydrateOnStartup(
          businessId: bizId,
        );
        expect(GovernanceAutomationEngine.isHydrated, isTrue);
        expect(snap.businessId, bizId);
        expect(
          LanguageGovernancePolicyStore.defaultLanguageForBusiness(bizId),
          SupportedLanguage.arabic,
        );
        expect(SelfHealingResilienceEngine.isSelfHealingEnabled, isFalse);
      });

      test('2. Governance Alert Engine triggers critical/warning alerts on RTL drop, Kill Switch pause & no activity', () async {
        const bizId = 'biz_phase97_alerts';
        AdoptionTelemetryStore.recordRtlPdfRender(succeeded: true);
        AdoptionTelemetryStore.recordRtlPdfRender(succeeded: false);
        SelfHealingResilienceEngine.setKillSwitch(
          enabled: false,
          businessId: bizId,
          actorName: 'Boss',
        );

        final digest = await GovernanceAutomationEngine.generateDailyDigest(
          businessId: bizId,
          bossName: 'Boss',
        );

        expect(digest.criticalAlertCount, 1);
        expect(
          digest.alerts.any((a) => a.code == 'RTL_SUCCESS_BELOW_95'),
          isTrue,
        );
        expect(
          digest.alerts.any((a) => a.code == 'SELF_HEALING_PAUSED'),
          isTrue,
        );
        expect(
          digest.alerts.any((a) => a.code == 'NO_DASHBOARD_ACTIVITY'),
          isTrue,
        );
        expect(
          digest.toExecutiveText(),
          contains('TMG Enterprise Daily Governance Report'),
        );
        final parsedJson =
            jsonDecode(digest.toJsonString()) as Map<String, dynamic>;
        expect(parsedJson['criticalAlerts'], 1);
        expect(
          digest.toCsvString(),
          contains('"RTL PDF Success %","50.0%","2"'),
        );
      });

      testWidgets(
        '3. Scorecard displays sample counts & Daily Digest button in Boss Console',
        (tester) async {
          AdoptionTelemetryStore.recordLanguageUsage(
            language: SupportedLanguage.arabic,
          );

          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: BossLanguageAndScorecardConsole(
                    businessId: 'biz_phase97_ui',
                    bossName: 'Boss Daniel',
                    currencyCode: 'UGX',
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          });
          await tester.pumpAndSettle();

          expect(find.textContaining('AR 100.0% (1)'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('daily_governance_digest_btn')),
            findsOneWidget,
          );

          final digestBtn = tester.widget<OutlinedButton>(
            find.byKey(const ValueKey('daily_governance_digest_btn')),
          );
          await tester.runAsync(() async {
            digestBtn.onPressed!();
            await Future<void>.delayed(const Duration(milliseconds: 150));
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));
          expect(
            find.textContaining('Daily Governance Digest copied'),
            findsOneWidget,
          );
        },
      );
    },
  );
}
