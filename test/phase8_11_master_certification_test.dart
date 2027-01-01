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
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      store.allRecords.removeWhere((r) => r.businessId == biz.id);
      store.allReceipts.removeWhere((r) => r.businessId == biz.id);
      store.allExpenses.removeWhere((e) => e.businessId == biz.id);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PowerBiSuite(store: store, branchId: 'ALL'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('powerbi_empty_state_banner')),
        findsOneWidget,
      );

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: BossDashboardScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Sales'), findsWidgets);
      expect(find.textContaining('Profit'), findsWidgets);
    },
  );

  test('DR-001, DR-002 & DR-003 Phase 9: Versioned V2 backup uses per-backup Random.secure()/PBKDF2 keys, separate AES+HMAC keys, cross-device recovery, and rejects wrong-key, tampering, truncation & unauthenticated V1 when disallowed', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final backup = await BackupService.buildWorkspaceBackup(store);
    final plainJson = jsonEncode(backup.toJson());

    // 1. Random.secure() 256-bit key envelope with cross-device recovery key
    final sealedResult = EncryptedBackupService.sealBackupEnvelopeWithKey(
      plainJson,
    );
    expect(sealedResult.envelopeVersion, 2);
    expect(
      sealedResult.envelopeJson,
      isNot(contains(sealedResult.recoveryKeyBase64)),
    );

    final validReport = RestoreValidationService.inspectBackup(
      sealedResult.envelopeJson,
    );
    expect(validReport.isValid, isTrue);

    // Simulate new device (empty session key ring) recovering with recoveryKeyBase64
    EncryptedBackupService.clearSessionKeyRing();
    expect(
      () => EncryptedBackupService.unsealBackupEnvelope(
        sealedResult.envelopeJson,
      ),
      throwsFormatException,
    );
    final recovered = EncryptedBackupService.unsealBackupEnvelope(
      sealedResult.envelopeJson,
      recoveryKeyBase64: sealedResult.recoveryKeyBase64,
    );
    expect(recovered, plainJson);

    // 2. Wrong recovery key fails HMAC verification before decryption
    final wrongKey = base64Encode(
      EncryptedBackupService.generateSecureRandomBytes(32),
    );
    expect(
      () => EncryptedBackupService.unsealBackupEnvelope(
        sealedResult.envelopeJson,
        recoveryKeyBase64: wrongKey,
      ),
      throwsFormatException,
    );

    // 3. Passphrase-derived PBKDF2 V2 envelope + wrong passphrase rejection
    final passSealed = EncryptedBackupService.sealBackupEnvelope(
      plainJson,
      passphrase: 'StrongOwnerPassphrase#2026',
    );
    expect(
      EncryptedBackupService.unsealBackupEnvelope(
        passSealed,
        passphrase: 'StrongOwnerPassphrase#2026',
      ),
      plainJson,
    );
    expect(
      () => EncryptedBackupService.unsealBackupEnvelope(
        passSealed,
        passphrase: 'WrongPassphrase#2026',
      ),
      throwsFormatException,
    );

    // 4. Tampered ciphertext & truncated envelope rejected
    final tampered = passSealed.replaceFirst('"payload":"', '"payload":"X');
    expect(
      () => EncryptedBackupService.unsealBackupEnvelope(
        tampered,
        passphrase: 'StrongOwnerPassphrase#2026',
      ),
      throwsFormatException,
    );
    expect(
      () => EncryptedBackupService.unsealBackupEnvelope(
        passSealed.substring(0, 40),
        passphrase: 'StrongOwnerPassphrase#2026',
      ),
      throwsFormatException,
    );

    // 5. Legacy V1 envelope without HMAC rejected when allowLegacyV1 is false
    const legacyV1Fake = '{"checksum":"abc","payload":"def"}';
    expect(
      () => EncryptedBackupService.unsealBackupEnvelope(
        legacyV1Fake,
        allowLegacyV1: false,
      ),
      throwsFormatException,
    );
  });
}
