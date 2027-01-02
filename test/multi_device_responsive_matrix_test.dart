import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/admin/admin_panel_screen.dart';
import 'package:tmg_app/features/authentication/app_lock_entry_screen.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/features/ecosystem/tmg_ecosystem_hub_screen.dart';
import 'package:tmg_app/features/inventory/catalog_inventory_screen.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/features/supplier/supplier_home_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_responsive_');
    Hive.init(dir.path);
  });

  final deviceViewports = <String, Size>{
    'Extra-Small Phone (320x568)': const Size(320, 568),
    'Compact Android (360x640)': const Size(360, 640),
    'Standard iPhone (375x812)': const Size(375, 812),
    'Standard Android (412x915)': const Size(412, 915),
    'Tablet Portrait (768x1024)': const Size(768, 1024),
    'Desktop Widescreen (1440x900)': const Size(1440, 900),
  };

  for (final entry in deviceViewports.entries) {
    testWidgets(
      'Zero Overflow on ${entry.key} across Entry Gate, POS, Dashboard, Stock, Supplier & AI Hub',
      (tester) async {
        await tester.binding.setSurfaceSize(entry.value);
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        // 1. Installed App Entry Gate (Sign In & Create Workspace tabs)
        await tester.pumpWidget(
          MaterialApp(
            home: TmgAppLockEntryScreen(
              store: store,
              initialMarketConfig: MarketConfig.ugandaConfig,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on Entry Sign-In for ${entry.key}',
        );

        await tester.tap(find.text('Create Account'));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on Entry Register for ${entry.key}',
        );

        // 2. Owner Executive Dashboard
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: BossDashboardScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on BossDashboardScreen for ${entry.key}',
        );

        // 3. Cashier POS Terminal
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkerTerminalScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on WorkerTerminalScreen for ${entry.key}',
        );

        // 4. Stock & Inventory Screen
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: CatalogInventoryScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on CatalogInventoryScreen for ${entry.key}',
        );

        // 5. Supplier Portal
        await tester.pumpWidget(
          MaterialApp(home: SupplierHomeScreen(store: store)),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on SupplierHomeScreen for ${entry.key}',
        );

        // 6. Super Admin Panel
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: TmgAdminPanelScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on TmgAdminPanelScreen for ${entry.key}',
        );

        // 7. AI Tools & Ecosystem Hub
        await tester.pumpWidget(
          MaterialApp(
            home: TmgEcosystemHubScreen(
              initialSection: 'tools',
              marketConfig: MarketConfig.ugandaConfig,
              onBackToGate: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on TmgEcosystemHubScreen for ${entry.key}',
        );

        await tester.binding.setSurfaceSize(null);
      },
    );
  }
}
