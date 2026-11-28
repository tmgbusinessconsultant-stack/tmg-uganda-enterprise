import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/authentication/auth_gate_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  testWidgets('Audit All Homepage & Modal Button Clicks, Tabs, Role Switches & Links', (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = TmgStore();
    await tester.pumpWidget(MaterialApp(home: TmgAuthGateScreen(store: store)));
    await tester.pumpAndSettle();

    // 1. Click 'Sign In' -> verify modal opens, switch to 'Cashier POS', switch to 'Register', then close
    await tester.tap(find.text('Sign In').first);
    await tester.pumpAndSettle();
    expect(find.text('SIGN IN TO EXECUTIVE DASHBOARD'), findsOneWidget);

    await tester.tap(find.text('Cashier'));
    await tester.pumpAndSettle();
    expect(find.text('SIGN IN TO CASHIER POS'), findsOneWidget);

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 4 \u2022 Owner'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    // 2. Click 'Start Free' -> verify Register tab opens directly
    await tester.tap(find.text('Start Free').first);
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 4 \u2022 Owner'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    // 3. Scroll down & click 'Contact Sales' -> verify Enterprise Sales modal & valid WhatsApp URL
    await tester.scrollUntilVisible(find.text('CONTACT SALES'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('CONTACT SALES'));
    await tester.pumpAndSettle();
    expect(find.text('Contact Enterprise Sales'), findsOneWidget);
    expect(find.textContaining('Send & Open WhatsApp ('), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    // 4. Scroll down & click 'Book Demo' -> verify Book a Live 1-on-1 Demo modal opens
    await tester.scrollUntilVisible(find.text('Book Demo'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Book Demo'));
    await tester.pumpAndSettle();
    expect(find.text('Book a Live 1-on-1 Demo'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });
}




