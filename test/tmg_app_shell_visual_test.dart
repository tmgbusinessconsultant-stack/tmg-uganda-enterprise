import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/navigation/tmg_app_shell.dart';
import 'package:tmg_app/core/theme/app_theme.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/l10n/app_localizations.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(_loadScreenshotFonts);

  const viewports = <String, Size>{
    'mobile': Size(375, 812),
    'tablet': Size(768, 1024),
    'desktop': Size(1440, 900),
  };
  const themes = <String, ThemeMode>{
    'light': ThemeMode.light,
    'dark': ThemeMode.dark,
  };
  const locales = <String, Locale>{'en': Locale('en'), 'ar': Locale('ar')};
  final stage = Platform.environment['TMG_SCREENSHOT_STAGE'] ?? 'after';

  for (final viewport in viewports.entries) {
    for (final theme in themes.entries) {
      for (final locale in locales.entries) {
        testWidgets(
          '$stage shell screenshot: ${viewport.key}-${theme.key}-${locale.key}',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = viewport.value;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            final store = TmgStore()
              ..enterDemoWorkspace(role: 'BOSS')
              ..currentUserRole = 'BOSS'
              ..isCloudConnected = true;

            await tester.pumpWidget(
              MaterialApp(
                locale: locale.value,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                theme: _screenshotTheme(TmgTheme.light()),
                darkTheme: _screenshotTheme(TmgTheme.dark()),
                themeMode: theme.value,
                builder: (context, child) => DefaultTextStyle.merge(
                  style: const TextStyle(
                    fontFamilyFallback: ['TMGScreenshotArabic'],
                  ),
                  child: child!,
                ),
                home: Builder(
                  builder: (context) {
                    final l10n = AppLocalizations.of(context);
                    return TmgAppShell(
                      store: store,
                      destinations: [
                        TmgShellDestination(
                          id: 'home',
                          routePath: '/dashboard',
                          label: l10n.shellNavHome,
                          icon: Icons.home_outlined,
                          page: BossDashboardScreen(store: store),
                        ),
                        TmgShellDestination(
                          id: 'stock',
                          routePath: '/inventory',
                          label: l10n.shellNavStock,
                          icon: Icons.inventory_2_outlined,
                          page: const SizedBox.shrink(),
                        ),
                        TmgShellDestination(
                          id: 'ai',
                          routePath: '/ai',
                          label: l10n.shellNavAiCenter,
                          icon: Icons.auto_awesome_outlined,
                          page: const SizedBox.shrink(),
                        ),
                        TmgShellDestination(
                          id: 'market',
                          routePath: '/marketplace',
                          label: l10n.shellNavMarket,
                          icon: Icons.storefront_outlined,
                          page: const SizedBox.shrink(),
                        ),
                        TmgShellDestination(
                          id: 'pos',
                          routePath: '/pos',
                          label: l10n.shellNavPointOfSale,
                          icon: Icons.point_of_sale_outlined,
                          page: const SizedBox.shrink(),
                        ),
                      ],
                      accessContextKey: 'BOSS',
                      routeIsVisible: store.canShowRouteInNavigation,
                      onThemeModeChanged: (_) {},
                      onSync: () async {},
                      onOpenAiCopilot: () {},
                      onOpenSettings: () {},
                      onLogout: () {},
                    );
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await expectLater(
              find.byType(TmgAppShell),
              matchesGoldenFile(
                '../docs/audit/screenshots/phase0/'
                '$stage-${viewport.key}-${theme.key}-${locale.key}.png',
              ),
            );
          },
        );
      }
    }
  }
}

Future<void> _loadScreenshotFonts() async {
  final sans = FontLoader('TMGScreenshotSans')
    ..addFont(rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
  await sans.load();

  final arabic = FontLoader('TMGScreenshotArabic')
    ..addFont(rootBundle.load('assets/fonts/NotoSansArabic-Regular.ttf'));
  await arabic.load();
}

ThemeData _screenshotTheme(ThemeData theme) => theme.copyWith(
  textTheme: theme.textTheme.apply(fontFamily: 'TMGScreenshotSans'),
  primaryTextTheme: theme.primaryTextTheme.apply(
    fontFamily: 'TMGScreenshotSans',
  ),
);
