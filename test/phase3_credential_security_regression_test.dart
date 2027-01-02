import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/pin_policy_service.dart';
import 'package:tmg_app/services/security/pin_security_service.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_phase3_sec_');
    Hive.init(dir.path);
  });

  group('Phase 3 Credential Security Regression Suite', () {
    test('BusinessModel never retains plaintext bossPin in memory, toJson, or copyWith', () {
      final biz = BusinessModel(
        id: 'biz_sec_1',
        bossName: 'Owner Test',
        phone: '+256700111222',
        bossPin: '7391',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        monthlyFeeUGX: 120000,
        amountPaidUGX: 120000,
        branches: const [],
      );

      expect(biz.bossPin, isEmpty);
      expect(biz.bossPinHash, isNotEmpty);
      expect(biz.bossPinSalt, isNotEmpty);
      expect(biz.verifyBossPin('7391'), isTrue);
      expect(biz.verifyBossPin('0000'), isFalse);

      final json = biz.toJson();
      expect(json.containsKey('bossPin'), isFalse);
      expect(json.toString().contains('7391'), isFalse);
      expect(json['bossPinHash'], equals(biz.bossPinHash));

      final copied = biz.copyWith(bossName: 'Updated Owner');
      expect(copied.bossPin, isEmpty);
      expect(copied.bossPinHash, equals(biz.bossPinHash));
      expect(copied.verifyBossPin('7391'), isTrue);

      final rotated = biz.copyWith(bossPin: '8462');
      expect(rotated.bossPin, isEmpty);
      expect(rotated.verifyBossPin('8462'), isTrue);
      expect(rotated.verifyBossPin('7391'), isFalse);
    });

    test('Legacy JSON with plaintext bossPin upgrades to PBKDF2 and discards plaintext on fromJson', () {
      final legacyJson = <String, dynamic>{
        'id': 'biz_legacy_1',
        'bossName': 'Legacy Owner',
        'phone': '+256700333444',
        'bossPin': '5924',
        'businessType': 0,
        'planName': 'Business',
        'monthlyFeeUGX': 50000,
        'amountPaidUGX': 50000,
        'branches': const [],
      };

      final migrated = BusinessModel.fromJson(legacyJson);
      expect(migrated.bossPin, isEmpty);
      expect(migrated.bossPinHash, isNotEmpty);
      expect(migrated.bossPinSalt, isNotEmpty);
      expect(migrated.verifyBossPin('5924'), isTrue);
      expect(migrated.toJson().toString().contains('5924'), isFalse);
    });

    test('TmgStore register, updateBossPin, recoverBossPin, and loginAsBossWithTrustedAuth keep bossPin empty', () {
      final store = TmgStore();
      final err = store.tryRegisterAndLoginBoss(
        bossName: 'Sarah K',
        phone: '+256772555666',
        bossPin: '4829',
        type: BusinessType.retail,
        planName: 'Business Plan',
        feeUGX: 60000,
        branchName: 'Kampala Flagship',
        openTime: '08:00',
        closeTime: '21:00',
        workerName: 'Cashier One',
        workerPin: '6193',
      );
      expect(err, isNull);

      final registered = store.activeBusiness;
      expect(registered.bossPin, isEmpty);
      expect(registered.verifyBossPin('4829'), isTrue);
      expect(
        store.verifySupervisorOrOwnerPin(
          branchId: registered.branches.first.id,
          pin: '4829',
        ),
        isTrue,
      );

      final updated = store.updateBossPin('9173');
      expect(updated, isTrue);
      expect(store.activeBusiness.bossPin, isEmpty);
      expect(store.activeBusiness.verifyBossPin('9173'), isTrue);
      expect(store.activeBusiness.verifyBossPin('4829'), isFalse);

      final recErr = store.recoverBossPin(
        phone: '+256772555666',
        firstBranchName: 'Kampala Flagship',
        newPin: '3648',
      );
      expect(recErr, isNull);
      expect(store.activeBusiness.bossPin, isEmpty);
      expect(store.activeBusiness.verifyBossPin('3648'), isTrue);

      store.logout();
      final trustedOk = store.loginAsBossWithTrustedAuth(
        businessId: registered.id,
        authMethod: 'biometric',
      );
      expect(trustedOk, isTrue);
      expect(store.currentUserRole, equals('BOSS'));
      expect(store.activeBusinessId, equals(registered.id));
    });

    test('PinPolicyService uses salted PBKDF2-HMAC-SHA256 with unique hashes per call', () {
      final h1 = PinPolicyService.hashPin('7492');
      final h2 = PinPolicyService.hashPin('7492');

      expect(
        h1.startsWith('pbkdf2:${PinSecurityService.defaultIterations}:'),
        isTrue,
      );
      expect(
        h2.startsWith('pbkdf2:${PinSecurityService.defaultIterations}:'),
        isTrue,
      );
      expect(h1, isNot(equals(h2)));
      expect(PinPolicyService.verifyPin('7492', h1), isTrue);
      expect(PinPolicyService.verifyPin('7492', h2), isTrue);
      expect(PinPolicyService.verifyPin('1111', h1), isFalse);
    });
  });
}
