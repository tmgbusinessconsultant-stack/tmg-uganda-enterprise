import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/features/dashboard/widgets/multi_branch_governance_command_card.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/analytics/dashboard_intelligence_engine.dart';
import 'package:tmg_app/services/analytics/enterprise_effectiveness_scorecard.dart';
import 'package:tmg_app/services/governance/governance_trend_and_health_engine.dart';
import 'package:tmg_app/services/governance/multi_branch_governance_engine.dart';
import 'package:tmg_app/services/resilience/self_healing_resilience_engine.dart';

void main() {
  late Directory tempDir;
  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase99_test_');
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
  group('Phase 9.9 (v3.67.0): Multi-Branch Governance Command Center', () {
    test('1. Ranks multiple branches by health score & builds 5-column Green/Amber/Red Compliance Heatmap', () async {
      const bizId = 'biz_phase99_multi';
      AdoptionTelemetryStore.recordLanguageUsage(
        language: SupportedLanguage.arabic,
      );
      final branches = [
        BranchModel(
          id: 'BR_DOHA',
          name: 'Doha HQ Branch',
          openTime: '08:00',
          closeTime: '22:00',
          workers: [
            WorkerModel(
              id: 'W1',
              name: 'Tariq',
              branchId: 'BR_DOHA',
              pin: '1234',
            ),
          ],
        ),
        BranchModel(
          id: 'BR_KAMPALA',
          name: 'Kampala Annex',
          openTime: '08:00',
          closeTime: '20:00',
          workers: const [],
        ),
      ];
      DashboardTelemetryEngine.recordDashboardOpen(
        businessId: bizId,
        branchId: 'BR_DOHA',
        actorRole: 'BOSS',
      );
      final snap = await MultiBranchGovernanceEngine.evaluateEnterprise(
        businessId: bizId,
        branches: branches,
      );
      expect(snap.rankedBranches.length, 2);
      expect(snap.rankedBranches.first.branchId, 'BR_DOHA');
      expect(
        snap.rankedBranches.first.healthScore,
        greaterThan(snap.rankedBranches.last.healthScore),
      );
      expect(snap.rankedBranches.first.languageStatus, HeatmapCellStatus.green);
      expect(snap.rankedBranches.last.rtlStatus, HeatmapCellStatus.amber);
      expect(
        snap.riskRegister.any((r) => r.summary.contains('Kampala Annex')),
        isTrue,
      );
    });
    test(
      '2. Computes ↑ Improving and ↓ Deteriorating trend direction indicators',
      () async {
        const bizId = 'biz_phase99_dir';
        DashboardTelemetryEngine.recordDashboardOpen(
          businessId: bizId,
          actorRole: 'BOSS',
        );
        final upTrend =
            await MultiBranchGovernanceEngine.evaluateWindowWithDirection(
              businessId: bizId,
              window: GovernanceTrendWindow.days7,
            );
        expect(upTrend.direction, TrendDirection.improving);
        expect(upTrend.badgeText, contains('↑ Improving'));
        SelfHealingResilienceEngine.setKillSwitch(
          enabled: false,
          businessId: bizId,
          actorName: 'Boss',
        );
        final snapAfterKill =
            await MultiBranchGovernanceEngine.evaluateEnterprise(
              businessId: bizId,
              branches: const [],
            );
        expect(
          snapAfterKill.rankedBranches.first.recoveryStatus,
          HeatmapCellStatus.red,
        );
        expect(
          snapAfterKill.riskRegister.any(
            (r) => r.summary.contains('Kill switch disabled'),
          ),
          isTrue,
        );
      },
    );
    testWidgets(
      '3. MultiBranchGovernanceCommandCard renders Branch Ranking, Heatmap pills & Risk Register',
      (tester) async {
        final branches = [
          BranchModel(
            id: 'BR_1',
            name: 'Lusail Marina Branch',
            openTime: '08:00',
            closeTime: '22:00',
            workers: [
              WorkerModel(
                id: 'W1',
                name: 'Amina',
                branchId: 'BR_1',
                pin: '1111',
              ),
            ],
          ),
          BranchModel(
            id: 'BR_2',
            name: 'Nairobi Westlands',
            openTime: '08:00',
            closeTime: '20:00',
            workers: const [],
          ),
        ];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MultiBranchGovernanceCommandCard(
                  businessId: 'biz_phase99_ui',
                  branches: branches,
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
          find.byKey(const Key('multi_branch_command_center_card')),
          findsOneWidget,
        );
        expect(find.textContaining('#1 Lusail Marina Branch'), findsOneWidget);
        expect(find.textContaining('#2 Nairobi Westlands'), findsOneWidget);
        expect(find.text('Audit'), findsNWidgets(2));
        expect(find.text('Language'), findsNWidgets(2));
        expect(find.text('Recovery'), findsNWidgets(2));
      },
    );
  });
}
