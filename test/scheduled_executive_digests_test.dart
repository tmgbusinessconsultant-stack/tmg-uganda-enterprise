import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/scheduled_executive_digests_screen.dart';
import 'package:tmg_app/services/analytics/scheduled_digest_engine.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  group('v3.35 Scheduled Executive Digests & Delivery Retry Engine', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v335_digest_');
      Hive.init(dir.path);
      await EnterprisePersistenceService.initializeAndHydrate();
    });
    setUp(() async {
      await EnterprisePersistenceService.clearAllBoxesForTest();
      ProcurementEngine.clearForTest();
      AssetMaintenanceEngine.clearForTest();
      CrmPipelineEngine.clearForTest();
      ApprovalWorkflowEngine.clearForTest();
      ScheduledDigestEngine.clearForTest();
    });
    test('1. Schedules Daily/Weekly digests, evaluates due runs, logs deliveries & retries failures', () async {
      expect(
        BosGovernanceGuard.pillarForRoute('scheduled_executive_digests'),
        equals(BosModule.documents),
      );
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final bizId = store.activeBusiness.id;
      final sub = ScheduledDigestEngine.createSubscription(
        store: store,
        recipientName: 'Board Chairperson',
        recipientContact: '+256772000111',
        channel: 'WHATSAPP',
        cadence: DigestCadence.dailySummary,
      );
      expect(sub.isDueAt(DateTime.now()), isTrue);
      // Run due digests
      final dispatched = await ScheduledDigestEngine.runDueDigests(
        store: store,
      );
      expect(dispatched.length, equals(1));
      expect(sub.isDueAt(DateTime.now()), isFalse);
      // Simulate a failed delivery and verify retry engine recovers it
      final failedLog = await ScheduledDigestEngine.dispatchSubscription(
        store: store,
        sub: sub,
        simulateFailure: true,
      );
      expect(failedLog.status, equals(DigestDeliveryStatus.failed));
      final recovered = await ScheduledDigestEngine.retryFailedDeliveries(
        store: store,
      );
      expect(recovered, equals(1));
      expect(
        ScheduledDigestEngine.logsForBusiness(bizId)
            .where((l) => l.status == DigestDeliveryStatus.failed)
            .isEmpty,
        isTrue,
      );
    });
    testWidgets(
      '2. ScheduledExecutiveDigestsScreen renders scheduler form, actions & audit logs',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(home: ScheduledExecutiveDigestsScreen(store: store)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Scheduled Executive Digests'), findsOneWidget);
        expect(
          find.text('DEMO / NOT CONNECTED TO WHATSAPP OR EMAIL'),
          findsOneWidget,
        );
        expect(find.text('Run Due Digests Now'), findsOneWidget);
        expect(find.text('Retry Failed Queue Items'), findsOneWidget);
        expect(find.text('Save Digest Schedule'), findsOneWidget);
      },
    );
    testWidgets(
      '3. ScheduledExecutiveDigestsScreen requires a recipient and validates WhatsApp numbers',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(home: ScheduledExecutiveDigestsScreen(store: store)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Digest Schedule'));
        await tester.pumpAndSettle();
        expect(
          find.text('Executive / Board Recipient Name is required.'),
          findsOneWidget,
        );
        expect(
          find.text('WhatsApp Number or Email Address is required.'),
          findsOneWidget,
        );
        expect(
          ScheduledDigestEngine.subscriptionsForBusiness(
            store.activeBusiness.id,
          ),
          isEmpty,
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Executive / Board Recipient Name'),
          'Board Chair',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'WhatsApp Number or Email Address'),
          'not-a-number',
        );
        await tester.tap(find.text('Save Digest Schedule'));
        await tester.pumpAndSettle();
        expect(
          find.text('Phone number must contain digits only.'),
          findsOneWidget,
        );
        expect(
          ScheduledDigestEngine.subscriptionsForBusiness(
            store.activeBusiness.id,
          ),
          isEmpty,
        );
      },
    );
  });
}
