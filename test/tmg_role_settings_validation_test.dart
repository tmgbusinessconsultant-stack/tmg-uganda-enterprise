import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/tmg_role_settings_sheet.dart';

void main() {
  testWidgets('TmgRoleSettingsSheet rejects invalid standard trial days', (
    tester,
  ) async {
    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    store.currentUserRole = 'ADMIN';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TmgRoleSettingsSheet(store: store)),
      ),
    );
    await tester.pumpAndSettle();

    for (var i = 0; i < 10 && find.text('Save Days').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    expect(find.text('Save Days'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Standard Trial Days (e.g. 30, 14, 7)'),
      '',
    );
    await tester.ensureVisible(find.text('Save Days'));
    await tester.tap(find.text('Save Days'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a whole number of trial days from 1 to 60.'),
      findsOneWidget,
    );
    expect(store.defaultTrialDays, 30);
  });
}
