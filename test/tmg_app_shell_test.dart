import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/navigation/tmg_app_shell.dart';
import 'package:tmg_app/core/theme/app_theme.dart';
import 'package:tmg_app/core/widgets/tmg_state_views.dart';
import 'package:tmg_app/l10n/app_localizations.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  const viewportSizes = <String, Size>{
    'mobile': Size(375, 812),
    'tablet': Size(768, 1024),
    'desktop': Size(1440, 900),
  };

  for (final entry in viewportSizes.entries) {
    testWidgets(
      'shell responds at ${entry.key} size with Arabic and 200% text',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = entry.value;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final store = TmgStore()
          ..currentUserRole = 'BOSS'
          ..isCloudConnected = true;

        await tester.pumpWidget(
          _localizedApp(
            locale: const Locale('ar'),
            textScale: 2,
            home: _shell(store),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          Directionality.of(tester.element(find.byType(TmgAppShell))),
          TextDirection.rtl,
        );
        expect(tester.takeException(), isNull);
        if (entry.key == 'mobile') {
          expect(find.byType(NavigationBar), findsOneWidget);
          expect(find.byType(NavigationDestination), findsNWidgets(5));
        } else if (entry.key == 'tablet') {
          expect(find.byType(NavigationRail), findsOneWidget);
        } else {
          expect(find.byType(NavigationRail), findsNothing);
        }
      },
    );
  }

  testWidgets('navigation filters destinations through existing store RBAC', (
    tester,
  ) async {
    final store = TmgStore()
      ..currentUserRole = 'WORKER'
      ..isCloudConnected = true;

    await tester.pumpWidget(_localizedApp(home: _shell(store)));
    await tester.pumpAndSettle();

    expect(find.text('المخزون'), findsNothing);
    expect(find.text('نقطة البيع'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ctrl+K opens the role-filtered destination palette', (
    tester,
  ) async {
    final store = TmgStore()
      ..currentUserRole = 'BOSS'
      ..isCloudConnected = true;

    await tester.pumpWidget(_localizedApp(home: _shell(store)));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Search destinations'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'المخزون');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final entry in <String, ThemeMode>{
    'light': ThemeMode.light,
    'dark': ThemeMode.dark,
  }.entries) {
    for (final locale in <String, Locale>{
      'en': const Locale('en'),
      'ar': const Locale('ar'),
    }.entries) {
      testWidgets(
        'desktop search is visible in ${entry.key} theme and ${locale.key}',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final store = TmgStore()
            ..currentUserRole = 'BOSS'
            ..isCloudConnected = true;

          await tester.pumpWidget(
            _localizedApp(
              locale: locale.value,
              themeMode: entry.value,
              home: _shell(store),
            ),
          );
          await tester.pumpAndSettle();

          final l10n = AppLocalizations.of(
            tester.element(find.byType(TmgAppShell)),
          );
          final searchLabel = find.text(l10n.shellSearch);
          final shortcutHint = find.text(l10n.shellSearchShortcut);
          expect(searchLabel, findsOneWidget);
          expect(shortcutHint, findsOneWidget);

          final colorScheme = Theme.of(tester.element(find.byType(TmgAppShell)))
              .colorScheme;
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, colorScheme.surface);
          expect(
            tester.renderObject<RenderParagraph>(searchLabel).text.style?.color,
            colorScheme.onSurface,
          );
          expect(
            _contrastRatio(colorScheme.onSurface, colorScheme.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            tester
                .renderObject<RenderParagraph>(shortcutHint)
                .text
                .style
                ?.color,
            colorScheme.onSurfaceVariant,
          );
          expect(
            _contrastRatio(colorScheme.onSurfaceVariant, colorScheme.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            tester
                .getRect(searchLabel)
                .overlaps(tester.getRect(find.byType(AppBar))),
            isTrue,
          );

          final searchButton = find.ancestor(
            of: shortcutHint,
            matching: find.byType(OutlinedButton),
          );
          await tester.tap(searchButton);
          await tester.pumpAndSettle();
          expect(find.text(l10n.shellSearchTitle), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'desktop sidebar scrolls all destinations beyond the first five',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = TmgStore()
        ..currentUserRole = 'BOSS'
        ..isCloudConnected = true;
      final destinations = List<TmgShellDestination>.generate(
        20,
        (index) => TmgShellDestination(
          id: 'destination-$index',
          routePath: '/destination-$index',
          label: 'Destination ${index + 1}',
          icon: Icons.circle_outlined,
          page: const SizedBox.shrink(),
        ),
        growable: false,
      );

      await tester.pumpWidget(
        _localizedApp(
          home: TmgAppShell(
            store: store,
            destinations: destinations,
            accessContextKey: 'BOSS',
            routeIsVisible: (_) => true,
            onThemeModeChanged: (_) {},
            onSync: () async {},
            onOpenAiCopilot: () {},
            onOpenSettings: () {},
            onLogout: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sidebar = find.byKey(
        const ValueKey<String>('tmgDesktopSidebarDestinations'),
      );
      expect(find.byType(Scrollbar), findsOneWidget);
      expect(
        tester.widget<Scrollbar>(find.byType(Scrollbar)).thumbVisibility,
        isTrue,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('Destination 1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('Destination 20')),
        findsNothing,
      );
      final scrollable = find
          .descendant(of: sidebar, matching: find.byType(Scrollable))
          .first;
      expect(
        tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
        greaterThan(0),
      );
      await tester.drag(sidebar, const Offset(0, -1600));
      await tester.pumpAndSettle();

      expect(destinations, hasLength(20));
      expect(
        find.descendant(of: sidebar, matching: find.text('Destination 20')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mobile bottom navigation remains capped at five destinations', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = TmgStore()
      ..currentUserRole = 'BOSS'
      ..isCloudConnected = true;
    final destinations = List<TmgShellDestination>.generate(
      8,
      (index) => TmgShellDestination(
        id: 'destination-$index',
        routePath: '/destination-$index',
        label: 'Destination ${index + 1}',
        icon: Icons.circle_outlined,
        page: const SizedBox.shrink(),
      ),
      growable: false,
    );

    await tester.pumpWidget(
      _localizedApp(
        home: TmgAppShell(
          store: store,
          destinations: destinations,
          accessContextKey: 'BOSS',
          routeIsVisible: (_) => true,
          onThemeModeChanged: (_) {},
          onSync: () async {},
          onOpenAiCopilot: () {},
          onOpenSettings: () {},
          onLogout: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('offline banner follows the store connection state', (
    tester,
  ) async {
    final store = TmgStore()
      ..currentUserRole = 'BOSS'
      ..pendingSyncCount = 1
      ..isCloudConnected = false;

    await tester.pumpWidget(_localizedApp(home: _shell(store)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline'), findsOneWidget);

    store.isCloudConnected = true;
    await tester.pumpWidget(_localizedApp(home: _shell(store)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop theme control delegates the theme mode', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = TmgStore()
      ..currentUserRole = 'BOSS'
      ..isCloudConnected = true;
    ThemeMode? selectedMode;

    await tester.pumpWidget(
      _localizedApp(
        home: _shell(store, onThemeModeChanged: (mode) => selectedMode = mode),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pumpAndSettle();

    expect(selectedMode, ThemeMode.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty and retryable error states render accessibly', (
    tester,
  ) async {
    var retryCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              const TmgLoadingState(semanticsLabel: 'Loading records'),
              const TmgEmptyState(title: 'Nothing here yet'),
              const TmgPermissionDeniedState(
                title: 'Access denied',
                message: 'Your role cannot open this section.',
              ),
              TmgErrorState(
                title: 'Unable to load',
                message: 'Try again.',
                retryLabel: 'Retry',
                onRetry: () => retryCount++,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(find.byType(TmgLoadingState)).label,
      'Loading records',
    );
    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(find.text('Access denied'), findsOneWidget);
    expect(find.text('Unable to load'), findsOneWidget);
    await tester.ensureVisible(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    expect(retryCount, 1);
    expect(tester.takeException(), isNull);
  });
}

Widget _localizedApp({
  Widget? home,
  Locale locale = const Locale('en'),
  double textScale = 1,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return MaterialApp(
    locale: locale,
    theme: TmgTheme.light(),
    darkTheme: TmgTheme.dark(),
    themeMode: themeMode,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home,
  );
}

Widget _shell(TmgStore store, {ValueChanged<ThemeMode>? onThemeModeChanged}) {
  const labels = <String>[
    'الرئيسية',
    'المخزون',
    'مركز الذكاء الاصطناعي',
    'السوق',
    'نقطة البيع',
  ];
  const ids = <String>['home', 'stock', 'ai', 'market', 'pos'];
  const paths = <String>[
    '/dashboard',
    '/inventory',
    '/ai',
    '/marketplace',
    '/pos',
  ];
  const icons = <IconData>[
    Icons.home_outlined,
    Icons.inventory_2_outlined,
    Icons.auto_awesome_outlined,
    Icons.storefront_outlined,
    Icons.point_of_sale_outlined,
  ];
  final destinations = List<TmgShellDestination>.generate(
    labels.length,
    (index) => TmgShellDestination(
      id: ids[index],
      routePath: paths[index],
      label: labels[index],
      icon: icons[index],
      page: Scaffold(body: Center(child: Text(labels[index]))),
    ),
    growable: false,
  );

  return TmgAppShell(
    store: store,
    destinations: destinations,
    accessContextKey: store.currentUserRole ?? '',
    routeIsVisible: store.canShowRouteInNavigation,
    onThemeModeChanged: onThemeModeChanged ?? (_) {},
    onSync: () async {},
    onOpenAiCopilot: () {},
    onOpenSettings: () {},
    onLogout: () {},
  );
}

double _contrastRatio(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance > secondLuminance
      ? secondLuminance
      : firstLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}
