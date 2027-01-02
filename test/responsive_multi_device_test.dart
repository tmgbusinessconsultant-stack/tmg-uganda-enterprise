import 'dart:io';

import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/authentication/auth_gate_screen.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/features/operations/business_operations_screen.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(
    () => Hive.init(Directory.systemTemp.createTempSync('tmg_rmd_').path),
  );
  final viewports = <String, Size>{
    'Small Android Phone (360x800)': const Size(360, 800),
    'iPhone 14 / Standard Mobile (390x844)': const Size(390, 844),
    'iPad / Android Tablet (768x1024)': const Size(768, 1024),
    'Windows / Mac Laptop (1366x768)': const Size(1366, 768),
  };

  for (final entry in viewports.entries) {
    testWidgets('Zero RenderFlex overflow on ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = TmgStore();

      // 1. Auth Gate & Landing Showcase (Sign In & Create Workspace tabs)
      await tester.pumpWidget(
        MaterialApp(home: TmgAuthGateScreen(store: store)),
      );
      await tester.pumpAndSettle();

      if (find.text('Create Account').evaluate().isNotEmpty) {
        await tester.ensureVisible(find.text('Create Account').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Create Account').first);
        await tester.pumpAndSettle();
      }

      // 2. Boss Dashboard (Demo Workspace)
      store.enterDemoWorkspace(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: BossDashboardScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();

      // 3. Operations Hub (Suppliers, Categorized Expenses & Payroll)
      await tester.pumpWidget(
        MaterialApp(
          home: BusinessOperationsScreen(
            store: store,
            branchId: store.activeBusiness.branches.first.id,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 4. Worker POS Terminal
      store.enterDemoWorkspace(role: 'WORKER');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WorkerTerminalScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();
    });
  }
}
