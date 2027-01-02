import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase3_4_bi_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  TmgStore seedBusiness(BusinessType type, String name) {
    final store = TmgStore();
    store.registerNewClient(
      businessName: name,
      bossName: 'Executive Director',
      bossPin: '8492',
      phone: '+9745550944',
      type: type,
      planName: 'Enterprise',
      feeUGX: 0,
      branchName: 'Headquarters',
      openTime: '07:00',
      closeTime: '22:00',
      managerPin: '4829',
      currencyCode: 'QAR',
      countryCode: 'QA',
    );
    final biz = store.businesses.last;
    store.businesses.removeWhere((b) => b.id != biz.id);
    store.loginAsBossWithTrustedAuth(businessId: biz.id, authMethod: 'PASSKEY');
    return store;
  }

  group(
    'Phases 3 & 4: Industry-Specific Intelligence & Two-Way Power BI Slicer',
    () {
      testWidgets(
        '1. Two-way Reporting Period Slicer synchronizes Executive KPI cards & PowerBiSuite across 7D / 30D / 1Y',
        (tester) async {
          final store = seedBusiness(
            BusinessType.retail,
            'Doha Flagship Retail',
          );

          tester.view.physicalSize = const Size(1280, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: BossDashboardScreen(
                key: const ValueKey('retail_bi_dash'),
                store: store,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));

          expect(
            find.byKey(const Key('executive_timeframe_slicer')),
            findsOneWidget,
          );
          expect(find.textContaining('(30D)'), findsOneWidget);

          // Executive slicer -> 7D (WEEK)
          await tester.ensureVisible(find.byKey(const Key('exec_slicer_WEEK')));
          await tester.tap(find.byKey(const Key('exec_slicer_WEEK')));
          await tester.pump(const Duration(milliseconds: 250));
          expect(find.textContaining('(7D)'), findsOneWidget);

          // Executive slicer -> 1Y (YEAR)
          await tester.ensureVisible(find.byKey(const Key('exec_slicer_YEAR')));
          await tester.tap(find.byKey(const Key('exec_slicer_YEAR')));
          await tester.pump(const Duration(milliseconds: 250));
          expect(find.textContaining('(1Y)'), findsOneWidget);

          expect(find.text('STOCKOUT RATE'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        '2. School, Pharmacy & SACCO tenants render exact domain KPIs without overflow on 375x812 Phone & 768x1024 Tablet',
        (tester) async {
          // 375x812 Mobile Phone — School
          final schoolStore = seedBusiness(
            BusinessType.school,
            'Al-Khor International School',
          );
          tester.view.physicalSize = const Size(375, 812);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: BossDashboardScreen(
                key: const ValueKey('school_mobile_dash'),
                store: schoolStore,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          await tester.dragFrom(const Offset(180, 500), const Offset(0, -680));
          await tester.pump(const Duration(milliseconds: 200));

          expect(find.text('FEE COLLECTION RATE'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // 375x812 Mobile Phone — Pharmacy
          final pharmacyStore = seedBusiness(
            BusinessType.pharmacy,
            'West Bay Medical Pharmacy',
          );
          await tester.pumpWidget(
            MaterialApp(
              home: BossDashboardScreen(
                key: const ValueKey('pharmacy_mobile_dash'),
                store: pharmacyStore,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          await tester.dragFrom(const Offset(180, 500), const Offset(0, -680));
          await tester.pump(const Duration(milliseconds: 200));

          expect(find.text('EXPIRY EXPOSURE \u226490D'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // 768x1024 Tablet — SACCO
          tester.view.physicalSize = const Size(768, 1024);
          final saccoStore = seedBusiness(
            BusinessType.sacco,
            'Doha Cooperative SACCO',
          );
          await tester.pumpWidget(
            MaterialApp(
              home: BossDashboardScreen(
                key: const ValueKey('sacco_tablet_dash'),
                store: saccoStore,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));

          expect(find.text('PAR30'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    },
  );
}
