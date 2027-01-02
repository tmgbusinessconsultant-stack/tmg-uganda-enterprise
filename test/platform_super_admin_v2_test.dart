import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/admin/admin_panel_screen.dart';
import 'package:tmg_app/features/admin/platform_admin_navigation.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/governance/platform_admin_access_service.dart';
import 'package:tmg_app/services/governance/platform_revenue_metrics_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_super_admin_v2_');
    Hive.init(dir.path);
    await Hive.openBox('tmg_audit_logs_v1');
  });

  TmgStore createAdminStore({
    String? role = 'ADMIN',
    String actorName = 'HQ Super Admin',
  }) {
    final store = TmgStore();
    final paidBiz = BusinessModel(
      id: 'biz_adm_1',
      businessName: 'Paid Enterprise Tenant',
      businessType: BusinessType.retail,
      planName: 'Enterprise',
      bossName: 'Jane Owner',
      phone: '+97470001111',
      currencyCode: 'USD',
      monthlyFeeUGX: 100,
      amountPaidUGX: 100,
      branches: [
        BranchModel(
          id: 'br_1',
          name: 'Main',
          openTime: '08:00',
          closeTime: '20:00',
          workers: const [],
        ),
      ],
    );
    final blockedBiz = BusinessModel(
      id: 'biz_adm_2',
      businessName: 'Blocked Trial Tenant',
      businessType: BusinessType.retail,
      planName: 'Starter',
      bossName: 'John Blocked',
      phone: '+97470002222',
      currencyCode: 'USD',
      monthlyFeeUGX: 50,
      amountPaidUGX: 0,
      isBlocked: true,
      branches: [
        BranchModel(
          id: 'br_2',
          name: 'Branch 2',
          openTime: '08:00',
          closeTime: '20:00',
          workers: const [],
        ),
      ],
    );
    store.businesses
      ..clear()
      ..addAll([paidBiz, blockedBiz]);
    store.activeBusinessId = paidBiz.id;
    store.currentUserRole = role;
    store.loggedInUserName = actorName;
    return store;
  }

  test('1. P0 Security: PlatformAdminAccessService never uses activeBusinessId as actorUid & enforces payment checks', () {
    expect(
      PlatformAdminAccessService.evaluate(createAdminStore(role: 'BOSS'))
          .allowed,
      isFalse,
    );
    expect(
      PlatformAdminAccessService.evaluate(createAdminStore(role: 'WORKER'))
          .allowed,
      isFalse,
    );
    expect(
      PlatformAdminAccessService.evaluate(
        createAdminStore(role: 'ADMIN', actorName: ''),
      ).allowed,
      isFalse,
    );

    final validStore = createAdminStore(role: 'ADMIN', actorName: 'Sarah HQ');
    final offlineDecision = PlatformAdminAccessService.evaluate(validStore);
    expect(offlineDecision.allowed, isTrue);
    expect(offlineDecision.actorUid, isEmpty);
    expect(offlineDecision.actorUid, isNot(validStore.activeBusinessId));
    expect(offlineDecision.hasVerifiedFirebaseSession, isFalse);

    final verifiedDecision = PlatformAdminAccessService.evaluate(
      validStore,
      overrideActorUid: 'uid_hq_admin_01',
    );
    expect(verifiedDecision.actorUid, 'uid_hq_admin_01');
    expect(verifiedDecision.hasVerifiedFirebaseSession, isTrue);

    expect(
      PlatformAdminAccessService.validatePaymentApproval(
        store: validStore,
        intent: {
          'paymentId': 'pay_1',
          'provider': 'Flutterwave',
          'currency': 'USD',
          'amount': 0,
          'status': 'PENDING',
        },
      ),
      isNotNull,
    );
    expect(
      PlatformAdminAccessService.validatePaymentApproval(
        store: validStore,
        intent: {
          'paymentId': 'pay_1',
          'provider': 'Flutterwave',
          'currency': 'USD',
          'amount': 100,
          'status': 'VERIFIED',
        },
      ),
      isNotNull,
    );
    expect(
      PlatformAdminAccessService.validatePaymentApproval(
        store: validStore,
        intent: {
          'paymentId': 'pay_1',
          'provider': 'Flutterwave',
          'currency': 'USD',
          'amount': 100,
          'status': 'PENDING',
        },
      ),
      isNull,
    );
  });

  test('2. Financial Accuracy: PlatformRevenueMetricsService isolates Contracted MRR, ARR & Blocked Tenant Ratio in USD', () {
    final store = createAdminStore(role: 'ADMIN');
    final snap = PlatformRevenueMetricsService.compute(
      clients: store.businesses,
    );

    expect(snap.reportingCurrency, 'USD');
    expect(snap.activePaidSubscriptions, 1);
    expect(snap.blockedTenants, 1);
    expect(snap.blockedTenantRatioPercent, 50.0);
    expect(snap.contractedMrrUsd, greaterThan(0));
    expect(snap.projectedArrUsd, snap.contractedMrrUsd * 12.0);
  });

  testWidgets(
    '3. Desktop (1280px) & Mobile (390px) Command Center navigates all 10 categories without overflow',
    (tester) async {
      expect(PlatformAdminNavigation.items.length, 10);

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = createAdminStore(role: 'ADMIN');
      await tester.pumpWidget(
        MaterialApp(home: TmgAdminPanelScreen(store: store)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('TMG Command Center'), findsOneWidget);
      for (final nav in PlatformAdminNavigation.items) {
        expect(find.text(nav.label), findsOneWidget);
        await tester.tap(find.text(nav.label));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }

      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(
        MaterialApp(home: TmgAdminPanelScreen(store: store)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('TMG Command Center'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
