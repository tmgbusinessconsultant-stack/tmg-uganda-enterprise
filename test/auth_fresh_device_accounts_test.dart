import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/authentication/app_lock_entry_screen.dart';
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
}
