import 'dart:io';

import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/services/analytics/dashboard_intelligence_engine.dart';
import 'package:tmg_app/services/analytics/enterprise_effectiveness_scorecard.dart';
import 'package:tmg_app/services/resilience/self_healing_resilience_engine.dart';

void main() {
  setUpAll(() {
    Hive.init(Directory.systemTemp.createTempSync('tmg_p95_').path);
  });
  setUp(() {
    SelfHealingResilienceEngine.resetForTesting();
    AdoptionTelemetryStore.resetForTesting();
    DashboardTelemetryEngine.resetForTesting();
    BossLayoutGovernanceStore.resetForTesting();
  });
  group('Phase 9.5 (v3.61.0): Governed Self-Healing & Resilience Engine', () {
    test('1. Executes allowed recovery actions with Incident Bucketing & Idempotency Keys', () async {
      const bizId = 'BIZ-DOHA-95';
      final syncRec = await SelfHealingResilienceEngine.executeRecovery(
        businessId: bizId,
        incidentKey: 'offline_sync_backlog',
        action: SelfHealingActionType.retrySync,
        idempotencyKey: 'sync-batch-001',
        recoveryOperation: () async => true,
      );
      expect(syncRec.succeeded, isTrue);
      expect(syncRec.bucket, SelfHealingIncidentBucket.sync);
      expect(syncRec.attemptNumber, 1);
      int executionCount = 0;
      final replay = await SelfHealingResilienceEngine.executeRecovery(
        businessId: bizId,
        incidentKey: 'offline_sync_backlog',
        action: SelfHealingActionType.retrySync,
        idempotencyKey: 'sync-batch-001',
        recoveryOperation: () async {
          executionCount++;
          return true;
        },
      );
      expect(replay.succeeded, isTrue);
      expect(executionCount, 0);
    });
    test('2. New Rule 1: Enforces 3-Attempt Circuit Breaker -> 5-Minute Cooldown -> Human Notification', () async {
      const bizId = 'BIZ-DOHA-95';
      final t0 = DateTime(2026, 11, 30, 12, 0, 0);
      for (int i = 1; i <= 3; i++) {
        final res = await SelfHealingResilienceEngine.executeRecovery(
          businessId: bizId,
          incidentKey: 'firestore_stream_drop',
          action: SelfHealingActionType.reconnectServices,
          idempotencyKey: 'net-drop-$i',
          recoveryOperation: () async => false,
          nowOverride: t0.add(Duration(seconds: i * 10)),
        );
        expect(res.succeeded, isFalse);
        expect(res.attemptNumber, i);
        expect(res.escalatedToHuman, i == 3);
      }
      expect(SelfHealingResilienceEngine.humanEscalationNotices, isNotEmpty);
      int probeCalls = 0;
      final blocked = await SelfHealingResilienceEngine.executeRecovery(
        businessId: bizId,
        incidentKey: 'firestore_stream_drop',
        action: SelfHealingActionType.reconnectServices,
        idempotencyKey: 'net-drop-4',
        recoveryOperation: () async {
          probeCalls++;
          return true;
        },
        nowOverride: t0.add(const Duration(minutes: 1)),
      );
      expect(probeCalls, 0);
      expect(blocked.escalatedToHuman, isTrue);
      expect(blocked.diagnosticNote, contains('cooldown active'));
    });
    test('3. Hard-blocks all 8 Forbidden Mutation Domains', () {
      const bizId = 'BIZ-DOHA-95';
      for (final domain in ForbiddenMutationDomain.values) {
        expect(
          () => SelfHealingSafetyPolicyGate.assertDomainAllowed(
            businessId: bizId,
            attemptedForbiddenDomain: domain,
            details: 'Adversarial self-heal test for ${domain.code}',
          ),
          throwsA(isA<SelfHealingPolicyViolation>()),
        );
      }
    });
    test('4. Kill Switch halts autonomous recovery immediately when turned OFF by Boss', () async {
      const bizId = 'BIZ-DOHA-95';
      SelfHealingResilienceEngine.setKillSwitch(
        enabled: false,
        businessId: bizId,
        actorName: 'Daniel Ssenkubuge',
      );
      int ran = 0;
      final skipped = await SelfHealingResilienceEngine.executeRecovery(
        businessId: bizId,
        incidentKey: 'queue_stall',
        action: SelfHealingActionType.queueRecovery,
        idempotencyKey: 'q-1',
        recoveryOperation: () async {
          ran++;
          return true;
        },
      );
      expect(ran, 0);
      expect(skipped.succeeded, isFalse);
      expect(skipped.diagnosticNote, contains('Kill Switch is OFF'));
    });
  });
  group('Track B & Track C New Rule 3: Enterprise Effectiveness Scorecard & Bucket Success %', () {
    test('5. Computes unified Layout, AI Draft, Language (EN/AR), RTL PDF & Bucket Recovery Success % + DashboardOpens', () async {
      const bizId = 'BIZ-SCORE-01';
      DashboardTelemetryEngine.recordDashboardOpen(
        businessId: bizId,
        actorRole: 'BOSS',
      );
      AdoptionTelemetryStore.recordAiDraftGenerated();
      AdoptionTelemetryStore.recordAiDraftGenerated();
      AdoptionTelemetryStore.recordAiDraftEdited();
      AdoptionTelemetryStore.recordAiDraftSent();
      AdoptionTelemetryStore.recordLanguageUsage(
        language: SupportedLanguage.arabic,
      );
      AdoptionTelemetryStore.recordLanguageUsage(
        language: SupportedLanguage.english,
      );
      AdoptionTelemetryStore.recordRtlPdfRender(succeeded: true);
      await SelfHealingResilienceEngine.executeRecovery(
        businessId: bizId,
        incidentKey: 'queue_1',
        action: SelfHealingActionType.queueRecovery,
        idempotencyKey: 'q-ok-1',
        recoveryOperation: () async => true,
      );
      final qMetrics = SelfHealingResilienceEngine.metricsForBucket(
        businessId: bizId,
        bucket: SelfHealingIncidentBucket.queue,
      );
      expect(qMetrics.attempted, 1);
      expect(qMetrics.succeeded, 1);
      expect(qMetrics.successPercent, 100.0);
      final snap = await EnterpriseEffectivenessScorecard.evaluate(bizId);
      expect(snap.dashboardOpens, 1);
      expect(snap.aiDraftAcceptancePercent, 50.0);
      expect(snap.aiDraftEditPercent, 50.0);
      expect(snap.arabicAdoptionPercent, 50.0);
      expect(snap.englishAdoptionPercent, 50.0);
      expect(snap.rtlSuccessRatePercent, 100.0);
      expect(snap.selfHealingRecoveryCount, 1);
      expect(snap.selfHealingSuccessPercent, 100.0);
    });
  });
}
