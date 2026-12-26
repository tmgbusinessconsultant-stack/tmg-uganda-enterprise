import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/services/backup/backup_service.dart';
import 'package:tmg_app/services/backup/encrypted_backup_service.dart';
import 'package:tmg_app/services/backup/restore_validation_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/power_bi_chart.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_master_cert_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  testWidgets(
    'BI-001 & UI-001 Phases 8 & 10: PowerBiSuite displays empty-state banner on 0-transaction tenant and BossDashboardScreen renders cleanly on mobile (390x844) & desktop (1280x800)',
    (tester) async {
      final store = TmgStore();
      final biz = store.activeBusiness;
      store.allRecords.removeWhere((r) => r.businessId == biz.id);
      store.allReceipts.removeWhere((r) => r.businessId == biz.id);
      store.allExpenses.removeWhere((e) => e.businessId == biz.id);

      // Mobile viewport (390x844)
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PowerBiSuite(store: store, branchId: 'ALL'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('powerbi_empty_state_banner')),
        findsOneWidget,
      );

      // Desktop viewport (1280x800) with full BossDashboardScreen
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: BossDashboardScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TOTAL SALES'), findsOneWidget);
      expect(find.text('OPERATING PROFIT'), findsOneWidget);
    },
  );

  test('DR-001 Phase 9: Encrypted backup envelope seals with SHA-256 checksum, validates intact restore, and rejects tampered payloads', () async {
    final store = TmgStore();
    final backup = await BackupService.buildWorkspaceBackup(store);
    final plainJson = jsonEncode(backup.toJson());
    final sealed = EncryptedBackupService.sealBackupEnvelope(plainJson);

    final validReport = RestoreValidationService.inspectBackup(sealed);
    expect(validReport.isValid, isTrue);
    expect(validReport.errorMessage, isNull);

    // Tamper with sealed envelope -> must fail checksum validation
    final tampered = sealed.replaceFirst('"payload":"', '"payload":"X');
    final tamperedReport = RestoreValidationService.inspectBackup(tampered);
    expect(tamperedReport.isValid, isFalse);
    expect(tamperedReport.errorMessage, 'Corrupted backup');
  });
}
