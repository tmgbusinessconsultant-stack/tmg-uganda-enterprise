import 'package:tmg_app/features/authentication/app_lock_entry_screen.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/authentication/auth_gate_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/demo_workspace_banner.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_phase_c_');
    Hive.init(dir.path);
  });

  testWidgets(
    'Phase C: DemoWorkspaceBanner shows 24h countdown & Convert to My Real Business opens Registration',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 900));
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS', market: TmgMarket.global);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DemoWorkspaceBanner(store: store)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('LIVE DEMO WORKSPACE'), findsOneWidget);
      expect(find.textContaining('remaining'), findsOneWidget);
      expect(find.text('Convert to My Real Business'), findsOneWidget);

      await tester.tap(find.text('Convert to My Real Business'));
      await tester.pumpAndSettle();

      expect(store.isDemoSession, isFalse);
      expect(store.openRegisterOnExitDemo, isTrue);

      // Mounting TmgAuthGateScreen after conversion automatically opens Step 1 Registration
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAuthGateScreen(
            store: store,
            marketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TmgAppLockEntryScreen), findsOneWidget);
      expect(find.text('Starter'), findsOneWidget);
      expect(store.openRegisterOnExitDemo, isFalse);
      await tester.binding.setSurfaceSize(null);
    },
  );
}
