import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/personal/personal_workspace_shell.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_phase25_');
    Hive.init(dir.path);
  });

  testWidgets(
    'Phase 25 Personal Workspace: Logout clears Personal session cleanly & Document Vault has zero overflow on small phones',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = TmgStore();
      store.currentUserRole = 'PERSONAL';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PersonalWorkspaceShell(
              store: store,
              userId: 'member@tmg.local',
              onUpgradePressed: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // 1. Switch to Document Vault on small phone -> Plan: Personal Free + Upgrade to Premium ($9/mo) must fit without overflow
      await tester.tap(find.text('Document Vault'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Plan: Personal Free'), findsOneWidget);
      expect(find.textContaining('Upgrade to Premium'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. Verify store.logout() exits Personal Workspace cleanly
      store.logout();
      expect(store.currentUserRole, isNull);
      expect(store.isPersonalWorkspace, isFalse);
    },
  );
}
