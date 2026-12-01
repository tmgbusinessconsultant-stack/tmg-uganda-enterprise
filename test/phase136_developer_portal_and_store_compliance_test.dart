import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tmg_app/features/enterprise/developer_portal_screen.dart';
import 'package:tmg_app/services/enterprise/enterprise_p2_engine.dart';

void main() {
  testWidgets('Phase 136: DeveloperPortalScreen renders marketplace app submission & certification controls', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DeveloperPortalScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DeveloperPortalScreen), findsOneWidget);
    expect(EnterpriseP2Engine.marketplaceCategories, isNotEmpty);
  });

  testWidgets('Phase 136: Developer Portal validates app and release-note inputs', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const developerId = 'dev_kampala_fintech';
    final app = EnterpriseP2Engine.submitAppForReview(
      developerId: developerId,
      developerName: 'Validation Test Studio',
      name: 'Existing Test App',
      description: 'Existing app for release validation',
      category: 'Tax',
      monthlyPriceUsd: 10,
      requestedPermissions: const [],
    );
    final appCountBeforeSubmit = EnterpriseP2Engine.allMarketplaceApps.length;

    await tester.pumpWidget(
      MaterialApp(
        home: DeveloperPortalScreen(developerId: developerId),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit New App'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit to Review Queue'));
    await tester.pumpAndSettle();
    expect(find.text('App Name is required.'), findsOneWidget);
    expect(find.text('App Description & Scopes is required.'), findsOneWidget);
    expect(EnterpriseP2Engine.allMarketplaceApps.length, appCountBeforeSubmit);

    await tester.enterText(find.widgetWithText(TextField, 'App Name'), 'Valid App');
    await tester.enterText(find.widgetWithText(TextField, 'Monthly Subscription (USD)'), '-1');
    await tester.enterText(find.widgetWithText(TextField, 'App Description & Scopes'), 'Valid description');
    await tester.tap(find.text('Submit to Review Queue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid monthly USD amount of 0 or greater.'), findsOneWidget);
    expect(EnterpriseP2Engine.allMarketplaceApps.length, appCountBeforeSubmit);

    await tester.enterText(find.widgetWithText(TextField, 'Monthly Subscription (USD)'), '0');
    await tester.tap(find.text('Submit to Review Queue'));
    await tester.pumpAndSettle();
    expect(EnterpriseP2Engine.allMarketplaceApps.length, appCountBeforeSubmit + 1);
    await tester.tap(find.text('+ Release Notes').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish Release'));
    await tester.pumpAndSettle();
    expect(find.text('Version & Release Notes are required.'), findsOneWidget);
    expect(EnterpriseP2Engine.changelogForApp(app.appId), hasLength(1));
  });
}