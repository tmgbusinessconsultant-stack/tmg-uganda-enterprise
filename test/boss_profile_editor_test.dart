import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/features/settings/boss_profile_editor_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_boss_profile_');
    Hive.init(dir.path);
  });
  testWidgets(
    'BossProfileEditorScreen saves Group A/B/C fields and records BusinessAuditLog entries',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(home: BossProfileEditorScreen(store: store)),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Business / Owner Name *'),
        'Doha Pearl Supermarket',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Business Email'),
        'finance@dohapearl.qa',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Tax Identification Number (TIN)'),
        'TIN-774411',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'VAT Number'),
        'VAT-990022',
      );
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SAVE BUSINESS PROFILE'));
      await tester.pumpAndSettle();
      expect(store.activeBusiness.bossName, 'Doha Pearl Supermarket');
      expect(store.activeBusiness.email, 'finance@dohapearl.qa');
      expect(store.activeBusiness.taxNumber, 'TIN-774411');
      expect(store.activeBusiness.vatNumber, 'VAT-990022');
      final logs = store.businessAuditLogsForActiveCompany();
      expect(
        logs.any(
          (l) =>
              l.fieldName == 'businessName' &&
              l.newValue == 'Doha Pearl Supermarket',
        ),
        isTrue,
      );
      expect(
        logs.any(
          (l) => l.fieldName == 'taxNumber' && l.newValue == 'TIN-774411',
        ),
        isTrue,
      );
      expect(
        logs.any(
          (l) => l.fieldName == 'vatNumber' && l.newValue == 'VAT-990022',
        ),
        isTrue,
      );
    },
  );
  testWidgets(
    'BossProfileEditorScreen rejects an invalid optional business email',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(home: BossProfileEditorScreen(store: store)),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Business Email'),
        'not-an-email',
      );
      for (
        var i = 0;
        i < 4 && find.text('SAVE BUSINESS PROFILE').evaluate().isEmpty;
        i++
      ) {
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('SAVE BUSINESS PROFILE'));
      await tester.tap(find.text('SAVE BUSINESS PROFILE'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a valid business email address.'),
        findsOneWidget,
      );
      expect(store.activeBusiness.email, isNot('not-an-email'));
    },
  );
}
