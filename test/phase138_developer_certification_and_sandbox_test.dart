import 'package:tmg_app/models/developer/developer_identity_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/features/enterprise/developer_portal_screen.dart';

void main() {
  testWidgets(
    'Phase 138 (Widget): DeveloperPortalScreen Payouts, Tax & Sandbox tab rotates keys & simulates test webhook',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: DeveloperPortalScreen(
            developerId: 'dev_verified_01',
            session: DeveloperIdentity(
              developerId: 'dev_verified_01',
              firebaseUid: 'uid_dev_01',
              organizationId: 'org_01',
              ownerUserId: 'uid_dev_01',
              companyName: 'TMG Dev Co',
              email: 'dev@tmg.test',
              emailVerified: true,
              mfaEnabled: true,
              status: 'APPROVED',
              registeredAtUtc: DateTime.utc(2026, 1, 1),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Payouts, Tax & Sandbox'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dev_sandbox_api_key_text')), findsOneWidget);
      expect(find.textContaining('_v1'), findsOneWidget);

      await tester.tap(find.text('Rotate Keys'));
      await tester.pumpAndSettle();
      expect(find.textContaining('_v2'), findsOneWidget);

      await tester.tap(find.text('Simulate Demo Webhook'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('dev_webhook_delivery_banner')),
        findsOneWidget,
      );
      expect(find.textContaining('Simulated webhook payload'), findsOneWidget);
    },
  );
}
