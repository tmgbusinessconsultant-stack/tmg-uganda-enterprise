import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_dr_and_field_ops_card.dart';
import 'package:tmg_app/services/assets/enterprise_asset_lifecycle_engine.dart';
import 'package:tmg_app/services/backup/enterprise_disaster_recovery_engine.dart';
import 'package:tmg_app/services/field_ops/mobile_field_workforce_engine.dart';
import 'package:tmg_app/services/hr/enterprise_hr_workforce_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p117_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseDisasterRecoveryEngine.resetForTesting();
    MobileFieldWorkforceEngine.resetForTesting();
    EnterpriseHrWorkforceEngine.resetForTesting();
    EnterpriseAssetLifecycleEngine.resetForTesting();
  });
  group('Phase 11.7 & 11.8 (v3.87.0 - v3.88.0): Disaster Recovery Drills & Mobile Field Workforce', () {
    test('1. Captures SHA-256 Point-in-Time Snapshot & executes automated DR Readiness Drill (98/100)', () async {
      const bizId = 'biz_phase117_dr';
      final snap =
          await EnterpriseDisasterRecoveryEngine.capturePointInTimeSnapshot(
            businessId: bizId,
            label: 'Doha Nightly Checkpoint',
            statePayload: {'glEntries': 42, 'sales': 185},
            triggeredBy: 'System Admin',
          );
      expect(snap.sha256Checksum.length, 64);
      final drill = await EnterpriseDisasterRecoveryEngine.runRecoveryDrill(
        businessId: bizId,
        snapshot: snap,
        executedBy: 'System Admin',
      );
      expect(drill.checksumValid, isTrue);
      expect(drill.drReadinessScore, 98);
      expect(drill.simulatedRtoSeconds, 14);
    });
    test('2. Enforces GPS Geofence on mobile clock-in & records QR Asset Inspection into Asset Service History', () async {
      const bizId = 'biz_phase118_field';
      // Doha Corniche site: (25.2854, 51.5310)
      // Worker 5km away -> rejected
      final rejected = await MobileFieldWorkforceEngine.geoFencedClockIn(
        businessId: bizId,
        branchId: 'BR_DOHA',
        workerId: 'W-FIELD-1',
        workerName: 'Technician Omar',
        workerLat: 25.3300,
        workerLng: 51.5310,
        siteLat: 25.2854,
        siteLng: 51.5310,
      );
      expect(rejected, isNull);
      // Worker 30m away -> accepted
      final accepted = await MobileFieldWorkforceEngine.geoFencedClockIn(
        businessId: bizId,
        branchId: 'BR_DOHA',
        workerId: 'W-FIELD-1',
        workerName: 'Technician Omar',
        workerLat: 25.2856,
        workerLng: 51.5310,
        siteLat: 25.2854,
        siteLng: 51.5310,
      );
      expect(accepted, isNotNull);
      final asset = await EnterpriseAssetLifecycleEngine.registerAsset(
        businessId: bizId,
        assetTag: 'QR-CHILLER-9',
        name: 'Pharmacy Vaccine Chiller',
        category: 'Cold-Chain',
        purchaseCost: 9000,
        warrantyExpiryUtc: DateTime.now().toUtc().add(
          const Duration(days: 200),
        ),
        nextMaintenanceUtc: DateTime.now().toUtc().add(
          const Duration(days: 30),
        ),
        registeredBy: 'Boss',
        postCapitalizationToGl: false,
      );
      final insp = await MobileFieldWorkforceEngine.submitQrAssetInspection(
        businessId: bizId,
        assetTag: 'QR-CHILLER-9',
        inspectorName: 'Technician Omar',
        passedChecklist: true,
        notes: 'Temp 3.1C verified via QR scan',
        latitude: 25.2854,
        longitude: 51.5310,
      );
      expect(insp.passedChecklist, isTrue);
      expect(asset.serviceHistory.length, 1);
    });
    testWidgets(
      '3. EnterpriseDrAndFieldOpsCard renders DR Drill & QR Field Inspection actions',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseDrAndFieldOpsCard(
                  businessId: 'biz_phase118_ui',
                  bossName: 'Boss Tariq',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('enterprise_dr_field_ops_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('run_dr_snapshot_drill_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('run_qr_field_inspection_btn')),
          findsOneWidget,
        );
        expect(
          find.textContaining('DEMO 95/100 (no drill run)'),
          findsOneWidget,
        );
      },
    );
  });
}
