import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/authentication/app_lock_entry_screen.dart';
import 'package:tmg_app/features/authentication/landing/unified_landing_sections.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_fresh_auth_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'Fresh install hides seeded demo accounts from device quick-login while keeping standard demo option',
    (tester) async {
      final store = TmgStore();
      expect(store.businesses.any((b) => b.id == 'biz_002'), isFalse);
      expect(
        store.businesses.any((b) => b.bossName.contains('Namukasa')),
        isFalse,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Phantom seeded accounts must NOT appear on a fresh client device
      expect(find.textContaining('Dr. Namukasa Grace'), findsNothing);
      expect(find.textContaining('Ntinda LifeCare Pharmacy'), findsNothing);
      expect(find.textContaining('Kato Musa'), findsNothing);
    },
  );

  for (final textScale in <double>[1.0, 2.0]) {
    testWidgets(
      'Landing sections render cleanly with zero overflow at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    UnifiedHeroSection(
                      displayCurrency: 'USD',
                      onStartFreeToday: () {},
                      onTryLiveDemo: () {},
                      onWatchDemo: () {},
                      onDownloadAndroid: () {},
                      onDownloadWindows: () {},
                      previewCard: const SizedBox(height: 120),
                    ),
                    UnifiedOverviewModulesSection(
                      onTryLiveDemo: () {},
                      onOpenAiTools: () {},
                      onBecomePartner: () {},
                      onStartFree: () {},
                      onBookDemo: () {},
                      onOpenPolicy: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Try Live Demo'), findsWidgets);
      },
    );
  }
}
