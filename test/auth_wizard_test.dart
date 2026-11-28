import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/authentication/auth_gate_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_phase3_auth_');
    Hive.init(dir.path);
  });

  group('Phase 3 Auth Rebuild: 3-Field Sign-In + 4-Step Register Wizard + Success Screen', () {
    testWidgets('1. Sign-In Role Toggle updates PIN label & button immediately', (tester) async {
      tester.view.physicalSize = const Size(1366, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = TmgStore();
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAuthGateScreen(store: store, marketConfig: MarketConfig.global()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign In').first);
      await tester.pumpAndSettle();
      expect(find.text('Secret 4-Digit Owner PIN *'), findsOneWidget);
      expect(find.text('SIGN IN TO EXECUTIVE DASHBOARD'), findsOneWidget);
      await tester.tap(find.text('Cashier').first);
      await tester.pumpAndSettle();
      expect(find.text('Secret 4-Digit Cashier PIN *'), findsOneWidget);
      expect(find.text('SIGN IN TO CASHIER POS'), findsOneWidget);
    });

    testWidgets('2. Register 4-Step Wizard validates Step 1, preserves Back data, reaches Success', (tester) async {
      tester.view.physicalSize = const Size(1366, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = TmgStore();
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAuthGateScreen(store: store, marketConfig: MarketConfig.uganda()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign In').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('New here? Create Workspace \u2192'));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 of 4 \u2022 Owner'), findsOneWidget);
      await tester.tap(find.text('Continue \u2192 Step 2'));
      await tester.pumpAndSettle();
      expect(find.text('Enter Owner Full Name (at least 3 characters).'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Owner / Executive Full Name *'), 'Kato Musa');
      await tester.enterText(find.widgetWithText(TextField, 'Owner Phone Number *'), '778991122');
      await tester.enterText(find.widgetWithText(TextField, 'Owner 4-Digit PIN *'), '4829');
      await tester.enterText(find.widgetWithText(TextField, 'Confirm Owner PIN *'), '4829');
      await tester.tap(find.text('Continue \u2192 Step 2'));
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 4 \u2022 Business & Currency'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Business / Company Name *'), 'Kampala Fresh Mart');
      await tester.tap(find.text('Continue \u2192 Step 3'));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 of 4 \u2022 Plan & Branch'), findsOneWidget);
      await tester.ensureVisible(find.text('Back'));
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Kampala Fresh Mart'), findsOneWidget);
      await tester.tap(find.text('Continue \u2192 Step 3'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue \u2192 Step 4'));
      await tester.tap(find.text('Continue \u2192 Step 4'));
      await tester.pumpAndSettle();
      expect(find.text('Step 4 of 4 \u2022 Team & Launch'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'First Cashier Name (Optional \u2014 Add Later)'), 'Amina');
      await tester.enterText(find.widgetWithText(TextField, 'Cashier 4-Digit PIN *'), '7391');
      final cb = tester.widget<CheckboxListTile>(find.byType(CheckboxListTile));
      if (cb.value != true) { await tester.ensureVisible(find.byType(CheckboxListTile)); await tester.tap(find.byType(CheckboxListTile)); await tester.pumpAndSettle(); }
      await tester.ensureVisible(find.text('CREATE ACCOUNT & START TRIAL'));
      await tester.tap(find.text('CREATE ACCOUNT & START TRIAL'));
      await tester.pumpAndSettle();
      expect(find.text('Workspace Created!'), findsOneWidget);
      expect(find.text('Welcome, Kato Musa!'), findsOneWidget);
    });
  });
}





