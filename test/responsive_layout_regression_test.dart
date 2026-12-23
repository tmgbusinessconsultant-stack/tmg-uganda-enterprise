import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/main.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory hiveDirectory;

  setUpAll(() async {
    hiveDirectory = Directory.systemTemp.createTempSync(
      'tmg_responsive_layout_',
    );
    Hive.init(hiveDirectory.path);
  });

  tearDownAll(() async {
    await Hive.close();
    hiveDirectory.deleteSync(recursive: true);
  });

  for (final viewport in <Size>[const Size(320, 568), const Size(708, 778)]) {
    testWidgets('Marketplace layout has no overflow at ${viewport.width}px', (
      tester,
    ) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: P3MarketplaceGrowthTab(
              store: store,
              user: TmgUserContext.fromStore(store),
              market: MarketConfig.ugandaConfig,
              onDocumentCloned: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final searchField = find.byType(TextField).first;
      expect(find.text('Swipe filters sideways to see more'), findsOneWidget);
      await tester.enterText(searchField, '__no_match_zzz__');
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -350));
      await tester.pumpAndSettle();

      expect(
        find.text('No public marketplace listings match your active filters.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Workspace app bar keeps actions available on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    await tester.pumpWidget(TmgEnterpriseApp(store: store));
    await tester.pumpAndSettle();

    expect(find.textContaining('TMG '), findsWidgets);
    expect(find.byTooltip('Ask AI Copilot'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
    expect(find.byTooltip('More workspace options'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('More workspace options'));
    await tester.pumpAndSettle();
    expect(find.text('Role & App Settings'), findsOneWidget);
    expect(find.text('Logout / Switch Account'), findsOneWidget);

    tester.view.physicalSize = const Size(480, 640);
    await tester.pumpWidget(TmgEnterpriseApp(store: store));
    await tester.pumpAndSettle();
    expect(find.byTooltip('More workspace options'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Workspace app bar title remains readable at 708px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(708, 778);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    await tester.pumpWidget(TmgEnterpriseApp(store: store));
    await tester.pumpAndSettle();

    expect(find.textContaining('TMG '), findsWidgets);
    expect(find.byTooltip('Ask AI Copilot'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
    expect(find.byTooltip('Role & App Settings'), findsOneWidget);
    expect(find.byTooltip('Logout / Switch Account'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Workspace switches to a labeled navigation rail on desktop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    await tester.pumpWidget(TmgEnterpriseApp(store: store));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsNothing);
    final marketDestination = find.text('Market');
    expect(marketDestination, findsOneWidget);
    await tester.tap(marketDestination);
    await tester.pumpAndSettle();
    expect(find.text('Total Revenue'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
