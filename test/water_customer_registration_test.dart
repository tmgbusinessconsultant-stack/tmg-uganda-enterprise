import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_water_w1_');
    Hive.init(dir.path);
  });

  group('Phase W1: Water Customer Registration, Meter Uniqueness & Company Isolation', () {
    test('1. Registers Water Customer, validates required fields, blocks duplicate Meter', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branch = store.activeBusiness.branches.first;
      final zones = store.waterZonesForActiveCompany();
      expect(zones.isNotEmpty, isTrue);
      expect(
        store.registerWaterCustomer(
          branchId: '',
          fullName: 'Sarah Namukasa',
          phone: '+256772100200',
          meterNumber: 'MTR-001',
        ),
        contains('Branch is required'),
      );
      expect(
        store.registerWaterCustomer(
          branchId: branch.id,
          fullName: 'Sarah Namukasa',
          phone: '000000000',
          meterNumber: 'MTR-001',
        ),
        isNotNull,
      );
      final regErr = store.registerWaterCustomer(
        branchId: branch.id,
        zoneId: zones.first.id,
        zoneName: zones.first.name,
        fullName: 'Sarah Namukasa',
        phone: '+256772100200',
        address: 'Plot 14 Kololo Hill',
        meterNumber: 'mtr-001',
        initialReading: 12.5,
        latitude: 0.3312,
        longitude: 32.5941,
      );
      expect(regErr, isNull);
      final customers = store.waterCustomersForActiveCompany();
      expect(customers.length, 1);
      expect(customers.first.customerCode, 'WAT-001');
      expect(customers.first.meterNumber, 'MTR-001');
      final dupErr = store.registerWaterCustomer(
        branchId: branch.id,
        fullName: 'David Okello',
        phone: '+256772300400',
        meterNumber: 'MTR-001',
      );
      expect(dupErr, contains('already registered'));
      expect(store.waterCustomersForActiveCompany().length, 1);
    });

    test('2. Strict Company Isolation: Company A customers never visible to Company B', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final bizA = store.activeBusiness;
      final branchA = bizA.branches.first;
      expect(
        store.registerWaterCustomer(
          branchId: branchA.id,
          fullName: 'Kampala Water Client',
          phone: '+256772555666',
          meterNumber: 'MTR-UG-900',
        ),
        isNull,
      );
      expect(store.waterCustomersForActiveCompany().length, 1);
      final bizB = BusinessModel(
        id: 'biz_water_qa',
        bossName: 'Doha Water Works',
        phone: '+97470454450',
        businessType: BusinessType.water,
        planName: 'Enterprise',
        currencyCode: 'QAR',
        countryCode: 'QA',
        dialCode: '+974',
        monthlyFeeUGX: 500,
        amountPaidUGX: 500,
        branches: [
          BranchModel(
            id: 'br_qa_1',
            name: 'West Bay Station',
            openTime: '07:00',
            closeTime: '22:00',
            workers: [],
          ),
        ],
      );
      store.businesses.add(bizB);
      store.activeBusinessId = bizB.id;
      expect(store.waterCustomersForActiveCompany(), isEmpty);
      expect(
        store.registerWaterCustomer(
          branchId: 'br_qa_1',
          fullName: 'Tariq Al-Mansoori',
          phone: '+97455123456',
          meterNumber: 'MTR-QA-101',
        ),
        isNull,
      );
      expect(store.waterCustomersForActiveCompany().length, 1);
      expect(
        store.waterCustomersForActiveCompany().first.fullName,
        'Tariq Al-Mansoori',
      );
      expect(
        store.waterCustomersForActiveCompany(search: 'MTR-QA-101').length,
        1,
      );
      expect(store.waterCustomersForActiveCompany(search: 'Kampala'), isEmpty);
    });
  });
}
