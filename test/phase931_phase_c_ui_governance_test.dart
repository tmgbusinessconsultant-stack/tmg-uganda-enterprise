import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/features/dashboard/widgets/boss_language_and_scorecard_console.dart';
import 'package:tmg_app/services/analytics/dashboard_intelligence_engine.dart';
import 'package:tmg_app/services/analytics/enterprise_effectiveness_scorecard.dart';
import 'package:tmg_app/services/resilience/self_healing_resilience_engine.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('tmg_phase_c_hive_');
    Hive.init(dir.path);
    await AuditLogService.openBox();
  });

  setUp(() {
    LanguageGovernancePolicyStore.resetForTesting();
    AdoptionTelemetryStore.resetForTesting();
    SelfHealingResilienceEngine.resetForTesting();
    DashboardTelemetryEngine.resetForTesting();
  });

  testWidgets(
    'Phase 9.3.1 Phase C (v3.63.0): Boss Language Switcher, RTL Flip, Scorecard & Kill Switch',
    (tester) async {
      DashboardTelemetryEngine.recordDashboardOpen(
        businessId: 'BIZ-PHASE-C',
        branchId: 'b1',
        actorRole: 'BOSS',
        sector: 'retail',
      );
      AdoptionTelemetryStore.recordLanguageUsage(
        language: SupportedLanguage.english,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: BossLanguageAndScorecardConsole(
                businessId: 'BIZ-PHASE-C',
                bossName: 'Daniel Ssenkubuge',
                currencyCode: 'QAR',
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      // Verify initial Scorecard & English state
      expect(
        find.byKey(const Key('enterprise_scorecard_card')),
        findsOneWidget,
      );
      expect(find.textContaining('Opens: 1'), findsOneWidget);
      expect(find.textContaining('en_QA • LTR'), findsOneWidget);

      // Switch to Arabic (AR) -> verifies RTL directionality + Audit Log + Policy update
      await tester.tap(find.byKey(const Key('boss_lang_chip_ar')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(
        LanguageGovernancePolicyStore.defaultLanguageForBusiness('BIZ-PHASE-C'),
        SupportedLanguage.arabic,
      );
      expect(find.textContaining('ar_QA • RTL'), findsOneWidget);
      final dirWidget = tester.widget<Directionality>(
        find.byKey(const Key('boss_template_preview_dir')),
      );
      expect(dirWidget.textDirection, TextDirection.rtl);

      // Switch to Swahili (SW) & Luganda (LG)
      await tester.tap(find.byKey(const Key('boss_lang_chip_sw')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Asante kwa biashara yako'), findsOneWidget);

      await tester.tap(find.byKey(const Key('boss_lang_chip_lg')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Webale nnyo okukola naffe'), findsOneWidget);

      // Scroll Kill Switch into viewport & toggle OFF
      final killSwitch = find.byKey(const Key('self_healing_kill_switch'));
      await tester.ensureVisible(killSwitch);
      await tester.pumpAndSettle();
      await tester.tap(killSwitch);
      await tester.pumpAndSettle();
      expect(SelfHealingResilienceEngine.isSelfHealingEnabled, isFalse);

      // Verify Audit Log recorded language policy changes
      final logs = await tester.runAsync(
        () => AuditLogService.all(businessId: 'BIZ-PHASE-C'),
      );
      expect(
        logs!.any((l) => l.action == 'BOSS_LANGUAGE_POLICY_UPDATED'),
        isTrue,
      );
    },
  );
}
