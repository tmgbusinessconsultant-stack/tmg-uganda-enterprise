import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/integrity_validator.dart';
import 'package:tmg_app/services/security/migration_service.dart';
import 'package:tmg_app/services/security/update_service.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_ent_health_');
    Hive.init(dir.path);
  });

  test('Enterprise 4-Module Security Framework: Migration, Non-Destructive Integrity, Build-Number Update & Audit Trail', () async {
    UpdateService.clearCache();

    // 1. SemVer + BuildNumber comparison
    expect(
      UpdateService.isNewerRelease(
        currentVersion: '1.0.0',
        currentBuild: 1,
        remoteVersion: '1.0.0',
        remoteBuild: 2,
      ),
      isTrue,
    );
    expect(
      UpdateService.isNewerRelease(
        currentVersion: '1.0.0',
        currentBuild: 5,
        remoteVersion: '1.1.0',
        remoteBuild: 1,
      ),
      isTrue,
    );
    expect(
      UpdateService.isNewerRelease(
        currentVersion: '1.0.0',
        currentBuild: 2,
        remoteVersion: '1.0.0',
        remoteBuild: 2,
      ),
      isFalse,
    );

    // 2. Cached HTTP update detection
    var networkCalls = 0;
    final mockClient = MockClient((req) async {
      networkCalls++;
      return http.Response(
        jsonEncode({
          'latestVersion': '1.0.0',
          'buildNumber': 3,
          'releaseNotes': 'Enterprise security & sync patch',
          'downloadUrl': 'https://example.com',
        }),
        200,
      );
    });
    final firstCheck = await UpdateService.checkForUpdates(client: mockClient);
    expect(firstCheck.updateAvailable, isTrue);
    expect(firstCheck.fromCache, isFalse);
    expect(networkCalls, 1);

    final secondCheck = await UpdateService.checkForUpdates(client: mockClient);
    expect(secondCheck.fromCache, isTrue);
    expect(networkCalls, 1);

    // 3. Non-destructive IntegrityValidator flags duplicates without deleting records
    final dupList = [
      BusinessModel(
        id: 'dup_biz',
        bossName: 'A',
        phone: '+256700000001',
        bossPin: '4829',
        businessType: BusinessType.retail,
        planName: 'Free',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: [],
      ),
      BusinessModel(
        id: 'dup_biz',
        bossName: 'B',
        phone: '+256700000002',
        bossPin: '7391',
        businessType: BusinessType.retail,
        planName: 'Free',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: [],
      ),
    ];
    final report = IntegrityValidator.validate(
      businesses: dupList,
      suppliers: const [],
      orders: const [],
      waterCustomers: const [],
    );
    expect(report.isClean, isFalse);
    expect(report.issues.first.code, 'DUPLICATE_BUSINESS_ID');
    expect(dupList.length, 2);

    // 4. MigrationService backfills missing currency/dial metadata safely
    final legacyList = [
      BusinessModel(
        id: 'leg_1',
        bossName: 'Legacy',
        phone: '+256700000003',
        bossPin: '5192',
        businessType: BusinessType.retail,
        planName: 'Free',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        currencyCode: '',
        dialCode: '',
        countryCode: '',
        branches: [],
      ),
    ];
    final mig = MigrationService.runMigrations(businesses: legacyList);
    expect(mig.migratedCount, 1);
    expect(legacyList.first.currencyCode, 'UGX');

    // 5. TmgStore async health diagnostics logs to healthAuditTrail
    final store = TmgStore();
    final snap = await store.runSystemHealthDiagnostics();
    expect(snap.isHealthy, isTrue);
    expect(
      store.healthAuditTrail.any((a) => a.contains('HEALTH_CHECK_OK')),
      isTrue,
    );
  });
}
