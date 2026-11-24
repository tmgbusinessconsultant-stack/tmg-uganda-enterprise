import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/admin/admin_panel_screen.dart';
import 'package:tmg_app/features/authentication/auth_gate_screen.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/features/inventory/catalog_inventory_screen.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_web_audit_');
    Hive.init(dir.path);
  });

  testWidgets('Full Button Clicks, Multi-Viewport Web Stability (Desktop + Mobile) & Render Speed Benchmark', (tester) async {
    final sw = Stopwatch()..start();
    final store = TmgStore();

    // 1. Desktop Web (1366x900) Landing & Modal Button Clicks
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(home: TmgAuthGateScreen(store: store)));
    await tester.pumpAndSettle();
    final landingMs = sw.elapsedMilliseconds;

    await tester.tap(find.text('Sign In').first);
    await tester.pumpAndSettle();
    expect(find.text('SIGN IN TO EXECUTIVE DASHBOARD'), findsOneWidget);

    await tester.tap(find.text('Supplier'));
    await tester.pumpAndSettle();
    expect(find.text('SIGN IN TO SUPPLIER PORTAL'), findsOneWidget);

    await tester.tap(find.text('Cashier POS'));
    await tester.pumpAndSettle();
    expect(find.text('SIGN IN TO CASHIER POS'), findsOneWidget);

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    // 2. Demo Boss Login & Interactive Workspace Screens (Desktop + Mobile 390x844)
    store.currentUserRole = 'BOSS';
    for (final viewport in [const Size(1366, 900), const Size(390, 844)]) {
      tester.view.physicalSize = viewport;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: BossDashboardScreen(store: store))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: AnimatedBuilder(animation: store, builder: (context, child) => CatalogInventoryScreen(store: store)))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: WorkerTerminalScreen(store: store))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: TmgAdminPanelScreen(store: store))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // 3. Interactive Button Clicks inside Catalog & Admin Fleet
    tester.view.physicalSize = const Size(1366, 900);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AnimatedBuilder(animation: store, builder: (context, child) => CatalogInventoryScreen(store: store)))));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byIcon(Icons.grid_view));
    await tester.tap(find.byIcon(Icons.grid_view));
    await tester.pumpAndSettle();
    expect(store.catalogIsGridView, isTrue);
    await tester.tap(find.textContaining('+ Add'));
    await tester.pumpAndSettle();
    expect(find.textContaining('+ ADD '), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: TmgAdminPanelScreen(store: store))));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('REGISTER NEW CLIENT'));
    await tester.pumpAndSettle();
    expect(find.text('+ REGISTER NEW CLIENT'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    sw.stop();
    debugPrint('SPEED METRIC -> Landing Mount: ${landingMs}ms | Full 8-Screen Desktop+Mobile Audit: ${sw.elapsedMilliseconds}ms');
    expect(sw.elapsedMilliseconds, lessThan(15000));
  });
}