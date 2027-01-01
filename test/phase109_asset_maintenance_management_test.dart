import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_asset_lifecycle_card.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/assets/enterprise_asset_lifecycle_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p109_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseAssetLifecycleEngine.resetForTesting();
    EnterpriseAccountingEngine.resetForTesting();
  });
  group('Phase 10.9 (v3.79.0): Enterprise Asset & Maintenance Management', () {
    test('1. Registers fixed asset, computes straight-line depreciation, posts to GL & tracks maintenance/warranty', () async {
      const bizId = 'biz_phase109_ast';
      final now = DateTime.now().toUtc();
      final asset = await EnterpriseAssetLifecycleEngine.registerAsset(
        businessId: bizId,
        assetTag: 'FLEET-01',
        name: 'Refrigerated Delivery Van',
        category: 'Fleet',
        purchaseCost: 60000,
        salvageValue: 10000,
        usefulLifeYears: 5,
        warrantyExpiryUtc: now.add(
          const Duration(days: 15),
        ), // Expiring within 30d
        nextMaintenanceUtc: now.subtract(const Duration(days: 2)), // Overdue
        registeredBy: 'Director Tariq',
      );
      expect(asset.annualStraightLineDepreciation, 10000);
      expect(asset.netBookValue, 60000);
      expect(asset.isMaintenanceDue(now), isTrue);
      expect(asset.isWarrantyExpiringSoon(now), isTrue);
      final dep = await EnterpriseAssetLifecycleEngine.runAnnualDepreciation(
        businessId: bizId,
        assetId: asset.id,
        runBy: 'Accountant',
      );
      expect(dep, 10000);
      expect(asset.netBookValue, 50000);
      final tb = EnterpriseAccountingEngine.generateTrialBalance(bizId);
      expect(tb.isBalanced, isTrue);
      await EnterpriseAssetLifecycleEngine.logMaintenanceService(
        businessId: bizId,
        assetId: asset.id,
        technicianName: 'Engineer Omar',
        notes: 'Replaced compressor belt & calibrated sensor',
        serviceCost: 450,
      );
      expect(asset.serviceHistory.length, 1);
      expect(asset.isMaintenanceDue(now), isFalse);
    });
    testWidgets(
      '2. EnterpriseAssetLifecycleCard renders asset register & depreciation controls',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseAssetLifecycleCard(
                  businessId: 'biz_phase109_ui',
                  bossName: 'Boss Tariq',
                  currencyCode: 'QAR',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('enterprise_asset_lifecycle_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('register_sample_asset_btn')),
          findsOneWidget,
        );
      },
    );
  });
}
