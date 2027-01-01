import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/services/firebase/cloud_account_sync_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() {
    final tmpDir = Directory.systemTemp.createTempSync('tmg_auth_test_');
    Hive.init(tmpDir.path);
  });

  test('Registration -> Logout -> Next-Day Offline PIN Login & Cloud Hydration preserve user workspace', () async {
    final store = TmgStore();

    final regErr = store.tryRegisterAndLoginBoss(
      bossName: 'Doha Enterprise',
      phone: '+97470454450',
      bossPin: '4829',
      type: store.activeBusiness.businessType,
      planName: 'Business',
      feeUGX: 70000,
      currencyCode: 'QAR',
      countryCode: 'QA',
      dialCode: '+974',
      branchName: 'West Bay HQ',
      openTime: '08:00',
      closeTime: '22:00',
      workerName: 'Cashier 1',
      workerPin: '7391',
    );
    expect(regErr, isNull);
    final createdBizId = store.activeBusiness.id;
    expect(store.activeBusiness.currencyCode, 'QAR');

    await CloudAccountSyncService.persistIdentity(
      email: 'owner@tmgbusinessconsulting.com',
      uid: 'uid_doha_owner_1',
      businessId: createdBizId,
      emailVerified: true,
    );

    store.logout();
    expect(store.currentUserRole, isNull);
    expect(store.loggedInUserName, isEmpty);
    expect(store.businesses.any((b) => b.id == createdBizId), isTrue);
    expect(
      CloudAccountSyncService.savedCloudEmail,
      'owner@tmgbusinessconsulting.com',
    );

    final offlineOk = store.loginAsBoss(
      phoneOrName: '+97470454450',
      pin: '4829',
    );
    expect(offlineOk, isTrue);
    expect(store.currentUserRole, 'BOSS');
    expect(store.activeBusiness.id, createdBizId);
    expect(store.activeBusiness.currencyCode, 'QAR');

    final freshDeviceStore = TmgStore();
    final hydrated = freshDeviceStore.hydrateCloudTenantToSession({
      'id': 'biz_cloud_qatar_99',
      'name': 'Doha Enterprise',
      'bossName': 'Doha Enterprise',
      'phone': '+97470454450',
      'planName': 'Business',
      'currencyCode': 'QAR',
      'countryCode': 'QA',
      'isPersonal': false,
    });
    expect(hydrated.id, 'biz_cloud_qatar_99');
    expect(freshDeviceStore.activeBusiness.currencyCode, 'QAR');
    expect(freshDeviceStore.currentUserRole, 'BOSS');
  });
}
