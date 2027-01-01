import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_phase2_persist_');
    Hive.init(dir.path);
  });

  group('Phase 2 Persistence: BusinessModel & Hive Option A (tmg_auth_draft)', () {
    test('1. BusinessModel round-trip: toJson -> fromJson preserves currencyCode, countryCode & dialCode', () {
      final original = BusinessModel(
        id: 'biz_qa_1',
        bossName: 'Doha Hypermarket',
        phone: '+97470454450',
        bossPin: '4829',
        businessType: BusinessType.retail,
        planName: 'Business Plan',
        currencyCode: 'QAR',
        countryCode: 'QA',
        dialCode: '+974',
        monthlyFeeUGX: 69,
        amountPaidUGX: 69,
        branches: [
          BranchModel(
            id: 'br_qa_1',
            name: 'West Bay Branch',
            openTime: '08:00',
            closeTime: '23:00',
            workers: [
              WorkerModel(
                id: 'w_qa_1',
                name: 'Amina',
                branchId: 'br_qa_1',
                pin: '7391',
              ),
            ],
          ),
        ],
      );
      final restored = BusinessModel.fromJson(original.toJson());
      expect(restored.currencyCode, 'QAR');
      expect(restored.countryCode, 'QA');
      expect(restored.dialCode, '+974');
      expect(restored.bossName, 'Doha Hypermarket');
      expect(restored.branches.first.workers.first.name, 'Amina');
      final copied = restored.copyWith(planName: 'Enterprise Plan');
      expect(copied.currencyCode, 'QAR');
      expect(copied.planName, 'Enterprise Plan');
    });

    test('2. Old BusinessModel JSON without currencyCode defaults safely with zero crash', () {
      final legacyJson = <String, dynamic>{
        'id': 'biz_legacy',
        'bossName': 'Kampala Hardware',
        'phone': '+256772123456',
        'businessType': 0,
        'planName': 'Starter Plan',
        'monthlyFeeUGX': 20000,
        'amountPaidUGX': 0,
        'branches': [],
      };
      final restored = BusinessModel.fromJson(
        legacyJson,
        fallbackCurrency: 'UGX',
      );
      expect(restored.currencyCode, 'UGX');
      expect(restored.dialCode, '+1');
    });

    test(
      '3. Draft save -> load returns identical data in Hive box tmg_auth_draft',
      () async {
        final store = TmgStore();
        await store.saveAuthDraft({
          'bossName': 'Kato Musa',
          'phone': '+256772123456',
          'currencyCode': 'UGX',
          'dialCode': '+256',
          'planKey': 'GROWTH',
          'step': 2,
        });
        final loaded = await store.loadAuthDraft();
        expect(loaded, isNotNull);
        expect(loaded!['bossName'], 'Kato Musa');
        expect(loaded['currencyCode'], 'UGX');
        expect(loaded['step'], 2);
        expect(Hive.isBoxOpen('tmg_auth_draft'), isTrue);
      },
    );

    test('4. Draft clear -> load returns null', () async {
      final store = TmgStore();
      await store.saveAuthDraft({'bossName': 'Temp User'});
      await store.clearAuthDraft();
      final afterClear = await store.loadAuthDraft();
      expect(afterClear, isNull);
    });
  });
}
