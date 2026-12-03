import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/p3_ai_governance_card.dart';
import 'package:tmg_app/features/dashboard/widgets/p4_ecosystem_marketplace_card.dart';
import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/platform_core/p4_ecosystem_marketplace_engine.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p3_p4_ui_');
    Hive.init(dir.path);
    await AuditLogService.openBox();
    await Hive.openBox('tmg_ai_governance_policies_v1');
  });

  setUp(() {
    AiGovernancePolicyService.clearForTest();
    P4EcosystemMarketplaceEngine.clearForTest();
  });

  testWidgets('P3AiGovernanceCard toggles tenant consent and retention policy', (tester) async {
    final store = TmgStore();
    await tester.runAsync(() async {
      await AiGovernancePolicyService.getPolicy(store.activeBusiness.id);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: P3AiGovernanceCard(store: store),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('p3_ai_governance_card')), findsOneWidget);
    expect(find.text('CONSENT REQUIRED'), findsOneWidget);

    await tester.tap(find.byKey(const Key('p3_ai_consent_switch')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('CONSENT ACTIVE'), findsOneWidget);

    await tester.tap(find.byKey(const Key('p3_retention_90d')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    final policy = await tester.runAsync(
      () => AiGovernancePolicyService.getPolicy(store.activeBusiness.id),
    );
    expect(policy!.consentGranted, isTrue);
    expect(policy.retentionDays, 90);
  });

  testWidgets('P4EcosystemMarketplaceCard certifies and installs verified connector', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: P4EcosystemMarketplaceCard(
              businessId: 'biz_p4_ui',
              bossName: 'Owner UI',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('p4_ecosystem_marketplace_card')), findsOneWidget);
    expect(find.text('0 Active'), findsOneWidget);

    await tester.tap(find.byKey(const Key('p4_certify_connector_btn')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pump();

    expect(find.text('Install App'), findsOneWidget);

    await tester.tap(find.text('Install App'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pump();

    expect(find.text('1 Active'), findsOneWidget);
    expect(find.text('INSTALLED'), findsOneWidget);
  });
}
