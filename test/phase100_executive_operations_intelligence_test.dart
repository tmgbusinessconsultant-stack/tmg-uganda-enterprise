import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/features/dashboard/widgets/multi_branch_governance_command_card.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/analytics/dashboard_intelligence_engine.dart';
import 'package:tmg_app/services/analytics/enterprise_effectiveness_scorecard.dart';
import 'package:tmg_app/services/governance/executive_operations_intelligence_engine.dart';
import 'package:tmg_app/services/resilience/self_healing_resilience_engine.dart';

void main() {
  late Directory tempDir;
  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase100_test_');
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
  group('Phase 10.0 (v3.70.0): Executive Operations Intelligence', () {
    test('1. Generates Executive Action Recommendations & Branch Benchmarking deltas', () async {
      const bizId = 'biz_phase100_recs';
      AdoptionTelemetryStore.recordLanguageUsage(
        language: SupportedLanguage.arabic,
      );
      DashboardTelemetryEngine.recordDashboardOpen(
        businessId: bizId,
        branchId: 'BR_LUSAIL',
        actorRole: 'BOSS',
      );
      final branches = [
        BranchModel(
          id: 'BR_LUSAIL',
          name: 'Lusail Marina',
          openTime: '08:00',
          closeTime: '22:00',
          workers: [
            WorkerModel(
              id: 'W1',
              name: 'Zaid',
              branchId: 'BR_LUSAIL',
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
      final ops = await ExecutiveOperationsIntelligenceEngine.evaluate(
        businessId: bizId,
        branches: branches,
      );
      expect(ops.topPerformingBranch, contains('Lusail Marina'));
      expect(ops.benchmarks.first.benchmarkLabel, contains('Top Benchmark'));
      expect(ops.benchmarks.last.deltaFromAverage, lessThan(0));
      expect(
        ops.recommendations
            .firstWhere((r) => r.branchId == 'BR_LUSAIL')
            .recommendation,
        'No action required.',
      );
    });
    test('2. Predictive Risk Engine forecasts 30-day risks when Kill Switch is disabled or adoption is empty', () async {
      const bizId = 'biz_phase100_pred';
      SelfHealingResilienceEngine.setKillSwitch(
        enabled: false,
        businessId: bizId,
        actorName: 'Boss',
      );
      final ops = await ExecutiveOperationsIntelligenceEngine.evaluate(
        businessId: bizId,
        branches: const [],
      );
      expect(
        ops.predictiveRisks30d.any(
          (p) => p.code == 'PRED_SELF_HEALING_DEGRADATION',
        ),
        isTrue,
      );
      expect(
        ops.predictiveRisks30d.any((p) => p.code == 'PRED_LANGUAGE_DRIFT'),
        isTrue,
      );
      expect(
        ops.recommendations.first.recommendation,
        contains('Re-enable autonomous self-healing'),
      );
    });
    testWidgets(
      '3. MultiBranchGovernanceCommandCard renders Executive Summary, Recommendations & 30-Day Forecast',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MultiBranchGovernanceCommandCard(
                  businessId: 'biz_phase100_ui',
                  branches: [
                    BranchModel(
                      id: 'BR_DOHA',
                      name: 'Doha HQ',
                      openTime: '08:00',
                      closeTime: '22:00',
                      workers: [
                        WorkerModel(
                          id: 'W1',
                          name: 'Omar',
                          branchId: 'BR_DOHA',
                          pin: '2222',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await Future.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('executive_command_summary_strip')),
          findsOneWidget,
        );
        expect(find.text('EXECUTIVE ACTION RECOMMENDATIONS'), findsOneWidget);
        expect(find.text('30-DAY PREDICTIVE RISK FORECAST'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('refresh_multibranch_ops_btn')),
          findsOneWidget,
        );
      },
    );
  });
}
