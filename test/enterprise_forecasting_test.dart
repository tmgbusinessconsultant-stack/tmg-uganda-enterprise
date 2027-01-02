import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/enterprise_forecasting_screen.dart';
import 'package:tmg_app/services/analytics/enterprise_forecasting_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';

void main() {
  group(
    'v3.40 Enterprise Forecasting (30/60/90d & Best/Base/Worst Scenarios)',
    () {
      setUpAll(() async {
        final dir = Directory.systemTemp.createTempSync('tmg_v340_forecast_');
        Hive.init(dir.path);
        await EnterprisePersistenceService.initializeAndHydrate();
      });
      setUp(() async {
        await EnterprisePersistenceService.clearAllBoxesForTest();
      });
      test('1. Computes 30/60/90-day projections across Best, Base & Worst scenarios and flags runway alerts', () {
        expect(
          BosGovernanceGuard.pillarForRoute('enterprise_forecasting'),
          equals(BosModule.finance),
        );
        final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
        final best = EnterpriseForecastingEngine.buildForecast(
          store: store,
          scenario: ForecastScenario.bestCase,
        );
        final base = EnterpriseForecastingEngine.buildForecast(
          store: store,
          scenario: ForecastScenario.baseCase,
        );
        final worst = EnterpriseForecastingEngine.buildForecast(
          store: store,
          scenario: ForecastScenario.worstCase,
        );
        expect(best.horizons.length, equals(3));
        expect(base.horizons.map((h) => h.days).toList(), equals([30, 60, 90]));
        expect(
          best.horizons.last.projectedRevenue,
          greaterThan(base.horizons.last.projectedRevenue),
        );
        expect(
          base.horizons.last.projectedRevenue,
          greaterThan(worst.horizons.last.projectedRevenue),
        );
        expect(worst.warnings.isNotEmpty, isTrue);
      });
      testWidgets(
        '2. EnterpriseForecastingScreen renders scenario chips, 30/60/90d cards & warnings',
        (tester) async {
          final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
          await tester.pumpWidget(
            MaterialApp(home: EnterpriseForecastingScreen(store: store)),
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Enterprise Forecasting (30/60/90d)'),
            findsOneWidget,
          );
          expect(find.text('Best Case'), findsOneWidget);
          expect(find.text('Base Case'), findsOneWidget);
          expect(find.text('Worst Case'), findsOneWidget);
          expect(find.text('30-DAY FORECAST HORIZON'), findsOneWidget);
        },
      );
    },
  );
}
