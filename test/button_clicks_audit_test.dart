import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/authentication/app_lock_entry_screen.dart';
import 'package:tmg_app/features/authentication/auth_gate_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_btn_audit_');
    Hive.init(dir.path);
  });

  testWidgets(
    'Audit All Homepage & Modal Button Clicks, Tabs, Role Switches & Links',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = TmgStore();
      await tester.pumpWidget(
        MaterialApp(home: TmgAuthGateScreen(store: store)),
      );
      await tester.pumpAndSettle();

      // 1. Click 'Sign In' -> verify unified TmgAppLockEntryScreen opens, switch to 'Cashier POS' & 'Create Workspace', then return
      await tester.tap(find.text('Sign In').first);
      await tester.pumpAndSettle();
      expect(find.byType(TmgAppLockEntryScreen), findsOneWidget);
      expect(find.text('Business Owner (BOSS)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('login_account_type_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cashier POS').last);
      await tester.pumpAndSettle();
      expect(find.text('Cashier POS'), findsOneWidget);

      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      expect(find.text('Starter'), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      // 2. Click 'Start Free' -> verify Create Workspace tab opens directly on TmgAppLockEntryScreen
      await tester.tap(find.text('Start Free').first);
      await tester.pumpAndSettle();
      expect(find.byType(TmgAppLockEntryScreen), findsOneWidget);
      expect(find.text('Starter'), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      // 3. Scroll down & click 'Book Demo' -> verify Book a Live 1-on-1 Demo modal opens
      await tester.scrollUntilVisible(
        find.text('Book Demo').first,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Book Demo').first);
      await tester.pumpAndSettle();
      expect(find.text('Book a Live 1-on-1 Demo'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    },
  );
}
