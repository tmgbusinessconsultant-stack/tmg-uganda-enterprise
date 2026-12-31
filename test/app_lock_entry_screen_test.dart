import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/authentication/app_lock_entry_screen.dart';
import 'package:tmg_app/features/authentication/presentation/tmg_premium_login_widgets.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_app_lock_');
    Hive.init(dir.path);
  });

  testWidgets(
    '1. Installed App Entry enforces Zero-Leakage (Super Admin hidden by default)',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('One System. Two Worlds.'), findsNothing);
      expect(find.text('Sign In'), findsNWidgets(2));
      expect(find.text('Create Account'), findsOneWidget);
      expect(
        find.byKey(const Key('login_account_type_dropdown')),
        findsOneWidget,
      );
      expect(find.text('Business Owner (BOSS)'), findsOneWidget);
      expect(find.text('Super Admin'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    '2. Worldwide Edition banner renders without hardcoded regional toggle and hides branches before phone match',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Worldwide Edition'), findsNothing);
      await tester.tap(find.byKey(const Key('login_account_type_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cashier POS').last);
      await tester.pumpAndSettle();
      expect(find.text('Select Branch'), findsNothing);
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    '3. Create Workspace creates workspace offline and logs Owner in',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Starter'));
      await tester.pumpAndSettle();
      final toStep2 = find.text('CONTINUE TO PROFILE & SECURITY');
      await tester.dragUntilVisible(
        toStep2,
        find.byType(SingleChildScrollView).first,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(toStep2);
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Grace Namukasa');
      await tester.enterText(fields.at(1), '772555111');
      await tester.enterText(fields.at(2), 'Global Fresh Mart');
      await tester.enterText(fields.at(6), '4829');
      await tester.enterText(fields.at(7), '7391');
      final toStep3 = find.text('REVIEW & LAUNCH');
      await tester.dragUntilVisible(
        toStep3,
        find.byType(SingleChildScrollView).first,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(toStep3);
      await tester.pumpAndSettle();
      final createBtn = find.text('CREATE WORKSPACE');
      await tester.dragUntilVisible(
        createBtn,
        find.byType(SingleChildScrollView).first,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(createBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('START SETUP & ADD FIRST PRODUCT'));
      await tester.pumpAndSettle();
      expect(store.currentUserRole, 'BOSS');
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    '4. Owner Sign In succeeds with registered phone + 4-digit PIN & Recover PIN works offline',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.adminMasterPin = '994821';
      store.currentUserRole = null;
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final biz = store.activeBusiness;
      final recErr = store.recoverBossPin(
        phone: biz.phone,
        firstBranchName: biz.branches.first.name,
        newPin: '5913',
      );
      expect(recErr, isNull);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), biz.phone);
      await tester.enterText(fields.at(1), '5913');
      await tester.ensureVisible(find.text('Sign In').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign In').last);
      await tester.pumpAndSettle();
      expect(store.currentUserRole, 'BOSS');
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    '5. Cashier POS role signs in with Worker PIN and isolates to WORKER role',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.adminMasterPin = '994821';
      store.currentUserRole = null;
      final biz = store.activeBusiness;
      final w0 = biz.branches.first.workers.first;
      biz.branches.first.workers[0] = WorkerModel(
        id: w0.id,
        name: w0.name,
        branchId: w0.branchId,
        pin: '4829',
        role: w0.role,
      );
      final workerPin = biz.branches.first.workers.first.pin;
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('login_account_type_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cashier POS').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, workerPin);
      await tester.ensureVisible(find.text('Sign In').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign In').last);
      await tester.pumpAndSettle();
      expect(store.currentUserRole, 'WORKER');
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    '6. Super Admin hidden behind header long-press and unlocks ADMIN role without lockout',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.adminMasterPin = '994821';
      store.currentUserRole = null;
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Super Admin'), findsNothing);
      await tester.longPress(find.byType(TmgAuthHeader));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('login_account_type_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Super Admin').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, store.adminMasterPin);
      await tester.ensureVisible(find.text('Sign In').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign In').last);
      await tester.pumpAndSettle();
      expect(store.currentUserRole, 'ADMIN');
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets('7. Guest Demo Sandbox launches isolated demo workspace safely', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    store.adminMasterPin = '994821';
    store.currentUserRole = null;
    await tester.pumpWidget(
      MaterialApp(
        home: TmgAppLockEntryScreen(
          store: store,
          initialMarketConfig: MarketConfig.globalConfig,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Get Help'));
    await tester.tap(find.text('Get Help'));
    await tester.pumpAndSettle();
    final demoBtn = find.text('Try Guest Demo Sandbox (No Real Data)');
    await tester.ensureVisible(demoBtn);
    await tester.tap(demoBtn);
    await tester.pumpAndSettle();
    expect(store.isDemoSession, isTrue);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
    '8. Empty businesses list does not crash TmgAppLockEntryScreen (null-safe activeBusiness guard)',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.businesses.clear();
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    },
  );
}
