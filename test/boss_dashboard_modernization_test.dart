import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

TmgStore _createBossModernizationStore() {
  final store = TmgStore();
  final biz = BusinessModel(
    id: 'biz_boss_mod_01',
    businessName: 'TMG Doha Flagship Ltd',
    businessType: BusinessType.values.first,
    planName: 'Enterprise',
    bossName: 'Executive Director',
    phone: '+97470454450',
    monthlyFeeUGX: 150000,
    amountPaidUGX: 150000,
    branches: [
      BranchModel(
        id: 'br_hq',
        name: 'Doha Central HQ',
        openTime: '08:00',
        closeTime: '22:00',
        workers: [
          WorkerModel(
            id: 'w_secret_1',
            name: 'John Cashier',
            branchId: 'br_hq',
            pin: '8492',
            role: 'WORKER',
          ),
        ],
      ),
    ],
  );
  store.businesses
    ..clear()
    ..add(biz);
  store.activeBusinessId = biz.id;
  store.currentUserRole = 'BOSS';
  store.loggedInUserName = 'Executive Director';
  return store;
}

void main() {
  testWidgets(
    '1. P0 Security: Staff PINs are never displayed in plaintext on Boss Dashboard',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _createBossModernizationStore();
      await tester.pumpWidget(
        MaterialApp(home: BossDashboardScreen(store: store)),
      );
      await tester.pumpAndSettle();

      final teamChip = find.widgetWithText(ChoiceChip, 'Team');
      await tester.ensureVisible(teamChip);
      await tester.tap(teamChip);
      await tester.pumpAndSettle();

      final verticalScrollable = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.textContaining('Access: PIN Protected'),
        250,
        scrollable: verticalScrollable,
      );

      expect(find.textContaining('8492'), findsNothing);
      expect(find.textContaining('Active PIN:'), findsNothing);
      expect(find.textContaining('Access: PIN Protected'), findsOneWidget);
    },
  );

  testWidgets(
    '2. P0/P1 Financial Reconciliation & Visual Hierarchy render cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _createBossModernizationStore();
      await tester.pumpWidget(
        MaterialApp(home: BossDashboardScreen(store: store)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('EXECUTIVE LEDGER'), findsOneWidget);
      expect(find.textContaining('SALES'), findsWidgets);
      expect(find.textContaining('PROFIT'), findsWidgets);
      expect(find.text('BUSINESS PERFORMANCE & ANALYTICS'), findsOneWidget);
      expect(find.text('REPORTS & EXECUTIVE DOCUMENTS'), findsOneWidget);
    },
  );

  for (final width in [375.0, 768.0, 1024.0, 1440.0]) {
    testWidgets(
      '3. Responsive layout renders without overflow at ${width.toInt()}px width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final store = _createBossModernizationStore();
        await tester.pumpWidget(
          MaterialApp(home: BossDashboardScreen(store: store)),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('SALES'), findsWidgets);
      },
    );
  }
}
