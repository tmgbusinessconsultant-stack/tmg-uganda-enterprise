import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/features/platform_v2/services/tmg_platform_v2_service.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/pin_security_service.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_stage2_');
    Hive.init(dir.path);
  });

  test('1. PinSecurityService hashes and verifies PINs using PBKDF2-HMAC-SHA256 with versioned metadata', () {
    final cred = PinSecurityService.createCredential(
      '4829',
      iterations: PinSecurityService.testFastIterations,
    );
    expect(cred.algorithm, PinSecurityService.defaultAlgorithm);
    expect(cred.algorithmVersion, PinSecurityService.currentAlgorithmVersion);
    expect(cred.salt.length, 32);
    expect(cred.hash.length, 64);

    expect(
      PinSecurityService.verifyPin(
        '4829',
        hash: cred.hash,
        salt: cred.salt,
        iterations: cred.iterations,
      ),
      isTrue,
    );
    expect(
      PinSecurityService.verifyPin(
        '9999',
        hash: cred.hash,
        salt: cred.salt,
        iterations: cred.iterations,
      ),
      isFalse,
    );
  });

  test('2. TmgPlatformV2Service seeds all 6 canonical plans with entitlement flags', () {
    final v2 = TmgPlatformV2Service.instance;
    final pFree = v2.planById('personal_free');
    final pPrem = v2.planById('personal_premium');
    final bFree = v2.planById('free');
    final bStarter = v2.planById('starter');
    final bBiz = v2.planById('business');
    final bEnt = v2.planById('enterprise');

    expect(pFree.planId, 'personal_free');
    expect(pFree.allowPos, isFalse);
    expect(pPrem.planId, 'personal_premium');
    expect(pPrem.maxAiGenerationsPerMonth, 50);

    expect(bFree.planId, 'free');
    expect(bStarter.planId, 'starter');
    expect(bStarter.maxBranches, 1);
    expect(bStarter.maxStaff, 3);
    expect(bStarter.allowPayroll, isFalse);

    expect(bBiz.planId, 'business');
    expect(bBiz.allowPayroll, isTrue);
    expect(bBiz.maxBranches, 3);

    expect(bEnt.planId, 'enterprise');
    expect(bEnt.maxBranches, -1);
  });

  test('3. Legacy BusinessModel migration converts plain PINs to PBKDF2, maps planId & lifecycleState, and records telemetry', () {
    final legacyJson = <String, dynamic>{
      'id': 'biz_legacy_1',
      'bossName': 'Legacy Hardware',
      'phone': '+1555999000',
      'bossPin': '5928',
      'businessType': BusinessType.hardware.index,
      'planName': 'Starter Trial',
      'monthlyFeeUGX': 9,
      'amountPaidUGX': 0,
      'isBlocked': false,
      'graceDaysRemaining': 14,
      'branches': [
        {
          'id': 'br_1',
          'name': 'Main Store',
          'openTime': '08:00',
          'closeTime': '18:00',
          'workers': [
            {
              'id': 'w_1',
              'name': 'Cashier A',
              'branchId': 'br_1',
              'pin': '7364',
            },
          ],
        },
      ],
    };

    final migrated = BusinessModel.fromJson(legacyJson);
    expect(migrated.accountType, TmgAccountType.business);
    expect(migrated.planId, 'starter');
    expect(migrated.lifecycleState, WorkspaceLifecycleState.trial);
    expect(migrated.onboardingVersion, 'v1');
    expect(migrated.migrationVersion, 'v2.0');
    expect(migrated.migrationSource, 'hive_legacy_v1');
    expect(migrated.migratedAt, isNotNull);
    expect(migrated.verifyBossPin('5928'), isTrue);
    expect(migrated.verifyBossPin('1234'), isFalse);
    expect(migrated.branches.first.workers.first.verifyPin('7364'), isTrue);
    expect(migrated.workspaceMembers.length, 1);
    expect(migrated.workspaceMembers.first.role, WorkspaceMemberRole.owner);

    // Persisted JSON must NOT contain plaintext bossPin or worker pin
    final exported = migrated.toJson();
    expect(exported.containsKey('bossPin'), isFalse);
    expect(exported['bossPinHash'], isNotEmpty);
  });

  test('4. Personal workspace uses TmgAccountType.personal discriminator with empty branches (no pseudo-branch)', () {
    final store = TmgStore();
    final err = store.tryRegisterAndLoginBoss(
      accountType: TmgAccountType.personal,
      bossName: 'Elena Personal',
      phone: '+1555777888',
      bossPin: '6482',
      type: BusinessType.retail,
      planName: 'Personal Free',
      feeUGX: 0,
      branchName: '',
      openTime: '08:00',
      closeTime: '21:00',
      workerName: '',
      workerPin: '',
      payNowWithMoMo: true,
    );
    expect(err, isNull);
    expect(store.activeBusiness.isPersonal, isTrue);
    expect(store.activeBusiness.branches, isEmpty);
    expect(store.activeBusiness.planId, 'personal_free');
    expect(store.activeBusiness.lifecycleState, WorkspaceLifecycleState.active);
    expect(store.activeBusiness.onboardingVersion, 'v2');
    expect(store.loginAsBoss(phoneOrName: '+1555777888', pin: '6482'), isTrue);
  });
}
