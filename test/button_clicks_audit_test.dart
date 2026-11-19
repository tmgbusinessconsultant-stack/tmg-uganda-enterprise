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
    expect(find.text('SIGN IN TO BOSS DASHBOARD'), findsOneWidget);

    await tester.tap(find.text('Cashier POS'));
    await tester.pumpAndSettle();
    expect(find.text('OPEN WORKER POS TERMINAL'), findsOneWidget);

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    expect(find.text('CREATE YOUR BUSINESS WORKSPACE'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    // 2. Click 'Start Free' -> verify Register tab opens directly
    await tester.tap(find.text('Start Free').first);
    await tester.pumpAndSettle();
    expect(find.text('CREATE YOUR BUSINESS WORKSPACE'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    // 3. Scroll down & click 'Contact Sales' -> verify Enterprise Sales modal & valid WhatsApp URL
    await tester.scrollUntilVisible(find.text('Contact Sales'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Contact Sales'));
    await tester.pumpAndSettle();
    expect(find.text('Contact Enterprise Sales'), findsOneWidget);
    expect(find.text('Send & Open WhatsApp (+256 762 491 484)'), findsOneWidget);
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


