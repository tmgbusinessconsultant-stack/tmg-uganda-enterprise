import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/authentication/app_lock_entry_screen.dart';
import 'package:tmg_app/features/authentication/auth_gate_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_auth_wizard_');
    Hive.init(dir.path);
  });

  group('Phase 3 Auth Rebuild: Unified TmgAppLockEntryScreen Sign-In + 3-Step Create Workspace Wizard', () {
    testWidgets('1. Sign-In Role Toggle updates role selection immediately', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1366, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = TmgStore();
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAuthGateScreen(
            store: store,
            marketConfig: MarketConfig.uganda(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign In').first);
      await tester.pumpAndSettle();
      expect(find.byType(TmgAppLockEntryScreen), findsOneWidget);

      final accountDropdown = find.byKey(
        const Key('login_account_type_dropdown'),
      );
      expect(accountDropdown, findsOneWidget);

      expect(find.text('Business Owner (BOSS)'), findsOneWidget);

      // Open compact Account Type dropdown and verify all customer roles exist
      await tester.ensureVisible(accountDropdown);
      await tester.tap(accountDropdown);
      await tester.pumpAndSettle();

      expect(find.text('Personal'), findsWidgets);
      expect(find.text('Supervisor'), findsWidgets);
      expect(find.text('Cashier POS'), findsWidgets);
      expect(find.text('Supplier'), findsWidgets);
      expect(find.text('Network Partner'), findsWidgets);

      // Select Cashier POS -> updates role to WORKER and keeps Select Branch hidden before phone match
      await tester.tap(find.text('Cashier POS').last);
      await tester.pumpAndSettle();

      expect(find.text('Cashier POS'), findsOneWidget);
      expect(find.text('Select Branch'), findsNothing);

      // Switch to Supplier and verify Supplier-specific phone/ID field updates
      await tester.ensureVisible(accountDropdown);
      await tester.tap(accountDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supplier').last);
      await tester.pumpAndSettle();
      expect(find.text('Supplier'), findsOneWidget);
      expect(find.text('Supplier Phone or ID *'), findsOneWidget);

      // Restore Owner role cleanly
      await tester.ensureVisible(accountDropdown);
      await tester.tap(accountDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Business Owner (BOSS)').last);
      await tester.pumpAndSettle();
      expect(find.text('Business Owner (BOSS)'), findsOneWidget);
    });

    testWidgets(
      '2. Register 3-Step Wizard validates Step 1, preserves Back data, reaches Success',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1366, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final store = TmgStore();
        await tester.pumpWidget(
          MaterialApp(
            home: TmgAuthGateScreen(
              store: store,
              marketConfig: MarketConfig.uganda(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Start Free').first);
        await tester.pumpAndSettle();
        expect(find.byType(TmgAppLockEntryScreen), findsOneWidget);

        // Step 1: Select Starter Plan & advance to Step 2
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

        // Step 2: Fill Owner & Business profile + PINs
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'Kato Musa');
        await tester.enterText(fields.at(1), '778991122');
        await tester.enterText(fields.at(2), 'Kampala Fresh Mart');
        await tester.enterText(fields.at(6), '4829');
        await tester.enterText(fields.at(7), '7391');

        // Advance to Step 3 Review & Launch, then test Back preserves data
        final toStep3 = find.text('REVIEW & LAUNCH');
        await tester.dragUntilVisible(
          toStep3,
          find.byType(SingleChildScrollView).first,
          const Offset(0, -180),
        );
        await tester.pumpAndSettle();
        await tester.tap(toStep3);
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.arrow_back).first);
        await tester.pumpAndSettle();
        expect(find.text('Kampala Fresh Mart'), findsOneWidget);

        await tester.dragUntilVisible(
          toStep3,
          find.byType(SingleChildScrollView).first,
          const Offset(0, -180),
        );
        await tester.pumpAndSettle();
        await tester.tap(toStep3);
        await tester.pumpAndSettle();

        // Create Workspace & enter dashboard
        final createBtn = find.text('CREATE WORKSPACE');
        await tester.dragUntilVisible(
          createBtn,
          find.byType(SingleChildScrollView).first,
          const Offset(0, -180),
        );
        await tester.pumpAndSettle();
        await tester.tap(createBtn);
        await tester.pumpAndSettle();
        expect(find.text('START SETUP & ADD FIRST PRODUCT'), findsOneWidget);
        await tester.tap(find.text('START SETUP & ADD FIRST PRODUCT'));
        await tester.pumpAndSettle();
        expect(store.currentUserRole, 'BOSS');
      },
    );
  });
}
