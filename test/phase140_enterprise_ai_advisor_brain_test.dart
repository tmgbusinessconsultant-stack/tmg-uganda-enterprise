import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/analytics/ai_workspace_memory_engine.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  TmgLiveAiService.forceOfflineMode = true;
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p140_brain_');
    Hive.init(dir.path);
  });
  test('Phase 140 (Full P1-P3 Enterprise AI Brain): Goals, Progress, Happiness, Decision Outcomes, Benchmarks & Explainability', () async {
    final store = TmgStore();
    final regErr = store.tryRegisterAndLoginBoss(
      bossName: 'Kampala Central Pharmacy',
      phone: '+256771889900',
      bossPin: '4829',
      type: BusinessType.pharmacy,
      planName: 'Business',
      feeUGX: 70300,
      branchName: 'Main Dispensary',
      workerName: 'Sarah',
      workerPin: '7391',
      openTime: '08:00',
      closeTime: '22:00',
    );
    expect(regErr, isNull);
    store.geminiApiKey = '';
    // 1. Register Business Goal + Quantified Progress (P1.1 & P2.5)
    await AiWorkspaceMemoryEngine.upsertBusinessGoal(
      businessId: store.activeBusinessId,
      role: 'BOSS',
      goalTitle: 'Reduce pharmacy expiry losses below 3%',
      startValue: 12.5,
      currentValue: 7.1,
      targetValue: 3.0,
    );
    // 2. Register Client Happiness Preferences (P1.2)
    await AiWorkspaceMemoryEngine.updateClientHappinessPreferences(
      businessId: store.activeBusinessId,
      role: 'BOSS',
      preferredTone: 'motivational_executive_coach',
      preferredReportLength: 'short_executive_summary',
      preferredAdviceStyle: 'kpis_and_metrics_first',
    );
    // 3. Record Past Decision Outcome (P2.6)
    await AiWorkspaceMemoryEngine.recordDecisionOutcome(
      businessId: store.activeBusinessId,
      role: 'BOSS',
      recommendation: 'Run 30-day FEFO clearance promo on slow OTC stock',
      outcomeSummary: 'Expiry loss dropped 5.4% and recovered cashflow',
      successful: true,
    );
    // 4. Ask Co-Pilot & verify Explainability + Benchmarks + Goals + Progress + Happiness + Outcomes
    final reply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: "I don't want risky debt—how should I allocate surplus cash this month?",
    );
    expect(reply.text, contains('Situation & Executive Summary'));
    expect(
      reply.text,
      anyOf(
        contains('Evidence & Industry Benchmark'),
        contains('Evidence & Live Workspace Grounding'),
      ),
    );
    expect(reply.text, contains('Industry Median 34.0%'));
    expect(reply.text, contains('Active Business Goals'));
    expect(reply.text, contains('56.8% achieved'));
    expect(reply.text, contains('Past Decision Outcomes'));
    expect(reply.text, contains('Active Business Goals'));
    expect(reply.text, contains('Client Stated Preferences/Boundaries'));
    expect(reply.text, contains('Expected Outcome & Compliance Guardrail'));
  });
}
