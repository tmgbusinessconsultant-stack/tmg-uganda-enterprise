import 'package:tmg_app/core/utils/country_dial_service.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/backup/backup_hash_service.dart';
import 'package:tmg_app/services/backup/backup_service.dart';
import 'package:tmg_app/services/backup/encrypted_backup_service.dart';
import 'package:tmg_app/services/backup/restore_service.dart';
import 'package:tmg_app/services/backup/restore_validation_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
import 'package:tmg_app/services/security/permission_service.dart';
import 'package:tmg_app/services/security/pin_policy_service.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_hive_test_');
    Hive.init(dir.path);
  });

  group(
    'Enterprise Security, PIN Policy, Audit Logs & Encrypted Backup/Restore',
    () {
      test('1. PinPolicyService blocks weak/sequential/repeated PINs and identical Boss/Worker PINs', () {
        expect(PinPolicyService.validatePin('0000'), isNotNull);
        expect(PinPolicyService.validatePin('1234'), isNotNull);
        expect(PinPolicyService.validatePin('4321'), isNotNull);
        expect(PinPolicyService.validatePin('0123'), isNotNull);
        expect(PinPolicyService.validatePin('7777'), isNotNull);
        expect(PinPolicyService.validatePin('12'), isNotNull);
        expect(PinPolicyService.validatePin('4829'), isNull);

        expect(
          PinPolicyService.validateBossAndWorkerPins(
            bossPin: '4829',
            workerPin: '4829',
          ),
          isNotNull,
        );
        expect(
          PinPolicyService.validateBossAndWorkerPins(
            bossPin: '4829',
            workerPin: '7391',
          ),
          isNull,
        );
      });

      test('2. PermissionService enforces strict role separation', () {
        expect(PermissionService.canManageBackups('BOSS'), isTrue);
        expect(PermissionService.canManageBackups('ADMIN'), isTrue);
        expect(PermissionService.canManageBackups('WORKER'), isFalse);
        expect(PermissionService.canManageBackups('CASHIER'), isFalse);
        expect(PermissionService.canViewAuditLogs('ACCOUNTANT'), isTrue);
        expect(PermissionService.canViewAuditLogs('CASHIER'), isFalse);
      });

      test('3. EncryptedBackupService + SHA-256 detects tampering and restores workspace cleanly', () async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.clearWorkspace();
        store.currentUserRole = 'BOSS';
        store.loggedInUserName = store.activeBusiness.bossName;

        store.addCatalogItem(
          CatalogItemModel(
            id: 'itm_backup_verify_1',
            businessId: store.activeBusiness.id,
            branchId: store.activeBusiness.branches.first.id,
            name: 'Verified Backup Test Product',
            category: 'General',
            costPriceUGX: 2000,
            sellingPriceUGX: 3500,
            stockQty: 50,
            reorderLevel: 5,
          ),
        );

        final sealed = await BackupService.createEncryptedBackupFileContent(
          store,
        );
        final report = RestoreValidationService.inspectBackup(sealed);
        expect(report.isValid, isTrue);
        expect(report.version, 'TMG_WORKSPACE_V1');
        expect(report.productCount, greaterThan(0));

        final tamperedMap = Map<String, dynamic>.from(
          jsonDecode(sealed) as Map,
        );
        final origPayload = tamperedMap['payload'].toString();
        final altChar = origPayload.startsWith('X') ? 'Y' : 'X';
        tamperedMap['payload'] = '$altChar${origPayload.substring(1)}';
        expect(
          RestoreValidationService.validateRawBackup(jsonEncode(tamperedMap)),
          'Corrupted backup',
        );
        expect(
          BackupHashService.verifyAndExtractPayload(jsonEncode(tamperedMap)),
          isNull,
        );
        expect(
          EncryptedBackupService.defaultFileName(DateTime(2026, 11, 22)),
          'TMG_BACKUP_2026_11_22.tmgbackup',
        );

        store.clearWorkspace();
        expect(store.catalogItems, isEmpty);

        final restoreErr = await RestoreService.restoreFromBackup(
          store: store,
          rawBackupContent: sealed,
        );
        expect(restoreErr, isNull);
        expect(
          store.catalogItems.any((i) => i.id == 'itm_backup_verify_1'),
          isTrue,
        );

        final logs = await AuditLogService.all(
          businessId: store.activeBusiness.id,
        );
        expect(logs.any((l) => l.action == AuditEvents.backupCreated), isTrue);
        expect(
          logs.any((l) => l.action == AuditEvents.backupRestoreCompleted),
          isTrue,
        );
      });

      test('4. CurrencyService formats USD vs UGX & MarketConfig pricing consistently', () {
        expect(CurrencyService.format(24500, 'USD'), 'USD 24,500');
        expect(CurrencyService.format(14.5, 'USD'), 'USD 14.50');
        expect(CurrencyService.format(2450000, 'UGX'), '2,450,000 UGX');

        expect(
          CurrencyService.pricingLabel(
            market: MarketConfig.globalConfig,
            plan: 'free',
          ),
          'USD 0',
        );
        expect(
          CurrencyService.pricingLabel(
            market: MarketConfig.globalConfig,
            plan: 'starter',
          ),
          '\$9',
        );
        expect(
          CurrencyService.pricingLabel(
            market: MarketConfig.globalConfig,
            plan: 'business',
          ),
          '\$19',
        );
        expect(
          CurrencyService.pricingLabel(
            market: MarketConfig.ugandaConfig,
            plan: 'starter',
          ),
          '20,000 UGX',
        );
      });

      test('5. PBKDF2-HMAC-SHA256 PIN Hashing & Enterprise PosReceiptModel Lifecycle', () {
        final hashed = PinPolicyService.hashPin('4829');
        expect(hashed.startsWith('pbkdf2:'), isTrue);
        expect(hashed, isNot('4829'));
        expect(PinPolicyService.verifyPin('4829', hashed), isTrue);
        expect(PinPolicyService.verifyPin('9999', hashed), isFalse);
        expect(PinPolicyService.verifyPin('4829', '4829'), isTrue);
        // Backward compatibility for legacy static-salt sha256: hashes
        expect(
          PinPolicyService.verifyPin(
            '4829',
            'sha256:6b2101a084486259d51c5f95f971b68443d3145218a1461214177e04f4704721',
          ),
          isFalse,
        );

        final receipt = PosReceiptModel(
          id: 'rcp_test_1',
          receiptNumber: 'RCPT-20261122-1001',
          branchId: 'br_1',
          branchName: 'Global Flagship',
          cashierName: 'Sarah',
          items: const [],
          subtotalUGX: 14.50,
          finalTotalUGX: 14.50,
          status: ReceiptStatus.completed,
          currencyCode: 'USD',
          createdAt: DateTime(2026, 11, 22),
        );
        final restored = PosReceiptModel.fromMap(receipt.toMap());
        expect(restored.status, ReceiptStatus.completed);
        expect(restored.currencyCode, 'USD');
      });
      test('6. Multi-Currency (USD/UGX/EUR/GBP/QAR/AED) & CountryDialService Auto-Formatting', () {
        expect(CurrencyService.format(19.0, 'EUR'), 'EUR 19');
        expect(CurrencyService.format(14.5, 'GBP'), 'GBP 14.50');
        expect(CurrencyService.format(99.0, 'QAR'), 'QAR 99');
        expect(CurrencyService.format(25000, 'KES'), '25,000 KES');
        expect(
          CountryDialService.formatFullPhone('+974', '070454450'),
          '+97470454450',
        );
        expect(
          CountryDialService.formatFullPhone('+256', '0772123456'),
          '+256772123456',
        );
        expect(
          CountryDialService.formatFullPhone('+44', '+447700900123'),
          '+447700900123',
        );
      });
      test('7. CountryDialService.validatePhone Blocks 000000000, Sequential & Wrong-Length Numbers', () {
        expect(CountryDialService.validatePhone('+256000000000'), isNotNull);
        expect(
          CountryDialService.validatePhone('000000000', dialCodeHint: '+256'),
          isNotNull,
        );
        expect(CountryDialService.validatePhone('+97477777777'), isNotNull);
        expect(CountryDialService.validatePhone('+256123456789'), isNotNull);
        expect(CountryDialService.validatePhone('+97412345678'), isNotNull);
        expect(
          CountryDialService.validatePhone('+25677212', dialCodeHint: '+256'),
          isNotNull,
        );
        expect(
          CountryDialService.validatePhone('+9747045', dialCodeHint: '+974'),
          isNotNull,
        );
        expect(CountryDialService.validatePhone('+256772123456'), isNull);
        expect(CountryDialService.validatePhone('+97470454450'), isNull);
        expect(CountryDialService.validatePhone('+447700900123'), isNull);
        expect(CountryDialService.validatePhone('+12025550143'), isNull);
      });
    },
  );
}
