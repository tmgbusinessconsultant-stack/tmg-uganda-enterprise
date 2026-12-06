import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/release_packaging_screen.dart';
import 'package:tmg_app/services/governance/release_packaging_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';

void main() {
  group('v3.41 Multi-Platform Release Packaging & Crash Guard', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v341_pkg_');
      Hive.init(dir.path);
      await EnterprisePersistenceService.initializeAndHydrate();
    });
    setUp(() async {
      await EnterprisePersistenceService.clearAllBoxesForTest();
      ReleasePackagingService.clearBreadcrumbsForTest();
      ReleasePackagingService.activeChannel = ReleaseChannel.production;
    });
    test('1. Validates Web, Android APK/AAB & Windows EXE artifact manifests, channel switching & crash breadcrumbs', () async {
      expect(
        BosGovernanceGuard.pillarForRoute('release_packaging'),
        equals(BosModule.settings),
      );
      expect(ReleasePackagingService.enterpriseArtifacts.length, equals(4));
      ReleasePackagingService.recordCrashBreadcrumb(
        source: 'UnitProbe',
        message: 'Simulated non-fatal diagnostic breadcrumb',
      );
      expect(ReleasePackagingService.recentBreadcrumbs.length, equals(1));
      final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
      await ReleasePackagingService.switchChannel(
        store: store,
        channel: ReleaseChannel.staging,
      );
      expect(
        ReleasePackagingService.activeChannel,
        equals(ReleaseChannel.staging),
      );
    });
    testWidgets(
      '2. ReleasePackagingScreen renders release manifest, channels & artifact cards',
      (tester) async {
        final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(
            home: ReleasePackagingScreen(
              store: store..currentUserRole = 'ADMIN',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Multi-Platform Release & Packaging'), findsOneWidget);
        expect(find.text('TMG ENTERPRISE RELEASE MANIFEST'), findsOneWidget);
        expect(
          find.text('Android Direct Enterprise (Signed Release APK)'),
          findsOneWidget,
        );
        expect(
          find.text('Google Play Store (Android App Bundle (AAB))'),
          findsOneWidget,
        );
        expect(
          find.text('Windows Desktop POS & HQ (Windows x64 Release EXE)'),
          findsOneWidget,
        );
      },
    );
  });
}
