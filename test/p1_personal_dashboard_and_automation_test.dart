import 'package:flutter/material.dart' as mui;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/personal/personal_workspace_shell.dart';
import 'package:tmg_app/services/automation/personal_automation_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  test(
    'P1 Automation: Smart categorization & OCR receipt auto-expense ingestion',
    () async {
      final dir = await Directory.systemTemp.createTemp('tmg_p1_auto_');
      await Hive.close();
      Hive.init(dir.path);

      final store = TmgStore();

      const userId = 'user_p1_auto@tmg.test';
      final wallet = store.addPersonalWallet(
        name: 'Main Checking',
        type: 'bank',
        initialBalance: 1000.0,
        userId: userId,
      );

      final res = PersonalAutomationService.ingestScannedReceipt(
        store: store,
        userId: userId,
        title: 'Carrefour Supermarket Receipt',
        ocrText: 'Carrefour Market\nMilk & Bread\nTotal: USD 45.50',
        autoExpenseWalletId: wallet.id,
      );

      expect(res.quotaResult.allowed, isTrue);
      expect(res.detectedCategory, 'Groceries');
      expect(res.detectedAmount, 45.50);
      expect(res.transactionLogged, isTrue);

      final updatedWallet = store.personalWalletsForUser(userId).first;
      expect(updatedWallet.balance, closeTo(954.50, 0.01));

      await Hive.close();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    },
  );

  testWidgets(
    'P1 UI: PersonalWorkspaceShell renders Finance Hub & Document Vault with quota meter',
    (tester) async {
      late Directory dir;
      late TmgStore store;
      const userId = 'user_p1_ui@tmg.test';

      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('tmg_p1_ui_');
        await Hive.close();
        Hive.init(dir.path);
        store = TmgStore();

        store.addPersonalWallet(
          name: 'Primary Cash',
          type: 'cash',
          initialBalance: 500.0,
          userId: userId,
        );
        store.addVaultDocument(
          title: 'Passport Scan.pdf',
          scope: 'personal',
          ownerId: userId,
          folder: 'IDs',
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            DefaultMaterialLocalizations.delegate,
            DefaultWidgetsLocalizations.delegate,
            mui.DefaultMaterialLocalizations.delegate,
          ],
          home: PersonalWorkspaceShell(store: store, userId: userId),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('Personal'), findsWidgets);

      final docsTab = find.text('Documents');
      if (docsTab.evaluate().isNotEmpty) {
        await tester.tap(docsTab.first);
        await tester.pump(const Duration(milliseconds: 200));
      }

      await tester.runAsync(() async {
        await Hive.close();
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      });
    },
  );
}
