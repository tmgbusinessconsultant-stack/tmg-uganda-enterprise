import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Client records & businesses persist across logout() and full cold restart',
    () async {
      await Hive.close();
      final tempDir = Directory.systemTemp.createTempSync(
        'tmg_persist_restart_',
      );

      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
            return tempDir.path;
          });

      // 1. First session: initialize disk storage, register business & client record
      final store1 = TmgStore();
      await store1.initOfflineStorage();

      final regErr = store1.tryRegisterAndLoginBoss(
        accountType: TmgAccountType.business,
        bossName: 'Tariq Al-Mansoori',
        phone: '+97455112233',
        bossPin: '4829',
        type: BusinessType.water,
        planName: 'Enterprise',
        feeUGX: 149,
        branchName: 'Doha West Bay HQ',
        openTime: '08:00',
        closeTime: '20:00',
        workerName: 'Cashier One',
        workerPin: '7391',
        payNowWithMoMo: true,
      );
      expect(regErr, isNull);

      final custErr = store1.registerWaterCustomer(
        branchId: store1.activeBusiness.branches.first.id,
        zoneId: 'ZONE-A',
        zoneName: 'West Bay Tower Zone',
        fullName: 'Al Rayyan Hospitality Group',
        phone: '+97470454450',
        address: 'Tower 4, Diplomatic Area, Doha',
        meterNumber: 'MTR-QA-9042',
        initialReading: 120.5,
      );
      expect(custErr, isNull);
      expect(store1.waterCustomersForActiveCompany().length, 1);

      // 2. Logout user session and confirm client data stays persisted
      store1.logout();
      expect(store1.currentUserRole, isNull);
      expect(store1.waterCustomersForActiveCompany().length, 1);

      // 3. Simulate full app/device restart (flush & close Hive boxes, then boot fresh TmgStore)
      await store1.flushStorage();
      await Hive.close();

      final store2 = TmgStore();
      await store2.initOfflineStorage();

      final restoredClients = store2.allWaterCustomers
          .where((c) => c.meterNumber == 'MTR-QA-9042')
          .toList();
      expect(
        store2.businesses.any((b) => b.bossName == 'Tariq Al-Mansoori'),
        isTrue,
      );
      expect(restoredClients.length, 1);
      expect(restoredClients.first.fullName, 'Al Rayyan Hospitality Group');
      expect(restoredClients.first.meterNumber, 'MTR-QA-9042');
      expect(restoredClients.first.phone, '+97470454450');

      await Hive.close();
    },
  );
}
