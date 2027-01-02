import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/enterprise_sso_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';
import 'package:tmg_app/services/security/enterprise_sso_engine.dart';

void main() {
  group('v3.42 Enterprise SSO (Microsoft Entra ID, Google Workspace & Domain Policy)', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v342_sso_');
      Hive.init(dir.path);
      await EnterprisePersistenceService.initializeAndHydrate();
    });
    setUp(() async {
      await EnterprisePersistenceService.clearAllBoxesForTest();
      EnterpriseSsoEngine.clearForTest();
    });
    test('1. Enforces corporate domain policies, blocks unauthorized domains & auto-provisions roles', () async {
      expect(
        BosGovernanceGuard.pillarForRoute('enterprise_sso'),
        equals(BosModule.settings),
      );
      final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
      await EnterpriseSsoEngine.registerDomainPolicy(
        store: store,
        domain: 'doha-holdings.qa',
        provider: SsoIdentityProvider.microsoftEntraId,
        tenantId: 'entra-qa-9901',
        defaultRole: 'WORKER',
      );
      final execSession = await EnterpriseSsoEngine.authenticateCorporateEmail(
        store: store,
        corporateEmail: 'director.ali@doha-holdings.qa',
      );
      expect(execSession.allowed, isTrue);
      expect(execSession.provisionedRole, equals('BOSS'));
      expect(
        execSession.provider,
        equals(SsoIdentityProvider.microsoftEntraId),
      );
      final blocked = await EnterpriseSsoEngine.authenticateCorporateEmail(
        store: store,
        corporateEmail: 'outsider@gmail.com',
      );
      expect(blocked.allowed, isFalse);
      expect(blocked.message, contains('Access denied'));
    });
    testWidgets(
      '2. EnterpriseSsoScreen renders IdP selector, domain binding & SSO test probe',
      (tester) async {
        final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(home: EnterpriseSsoScreen(store: store)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Enterprise SSO & Domain Governance'), findsOneWidget);
        expect(
          find.text('DEMO / NOT CONNECTED TO AN IDENTITY PROVIDER'),
          findsOneWidget,
        );
        expect(find.text('Bind Corporate SSO Domain'), findsOneWidget);
        expect(find.text('Simulate Corporate SSO Login'), findsOneWidget);
        await tester.tap(find.text('Bind Corporate SSO Domain'));
        await tester.pumpAndSettle();
        expect(find.text('Corporate Domain is required.'), findsOneWidget);
        expect(find.text('Tenant / Client ID is required.'), findsOneWidget);
        await tester.ensureVisible(find.text('Simulate Corporate SSO Login'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Simulate Corporate SSO Login'));
        await tester.pumpAndSettle();
        expect(find.text('Corporate Email is required.'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Corporate Domain (local demo only)'),
          'invalid-domain',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Tenant / Client ID'),
          'tenant-123',
        );
        await tester.tap(find.text('Bind Corporate SSO Domain'));
        await tester.pumpAndSettle();
        expect(
          find.text('Enter a valid corporate domain (e.g. company.com).'),
          findsOneWidget,
        );
      },
    );
  });
}
