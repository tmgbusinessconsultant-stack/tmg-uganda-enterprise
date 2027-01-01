import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/platform_v2/presentation/subscription_upgrade_dialog.dart';
import 'package:tmg_app/features/platform_v2/services/subscription_payment_service.dart';
import 'package:tmg_app/features/platform_v2/services/tmg_platform_v2_service.dart';

void main() {
  testWidgets(
    'Subscription upgrade dialog renders plans, gateways, and activates plan locally',
    (tester) async {
      final v2 = TmgPlatformV2Service.instance;
      v2.bindLegacyBusinessUser(
        businessId: 'biz_test_pay',
        fullName: 'Test Owner',
        phone: '+97470454450',
        planName: 'Personal Free',
        currencyCode: 'USD',
        countryCode: 'QA',
      );
      bool callbackFired = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showSubscriptionUpgradeDialog(
                  context: context,
                  currencyCode: 'USD',
                  onPlanActivated: () => callbackFired = true,
                ),
                child: const Text('Open Upgrade'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Upgrade'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Upgrade TMG Plan'), findsOneWidget);
      expect(find.textContaining('PayPal'), findsOneWidget);
      // Simulate backend VERIFIED callback path
      SubscriptionPaymentService.instance.applyLocalPlanActivation(
        uid: v2.activeUser!.uid,
        planId: 'business',
      );
      expect(v2.activeUser!.subscriptionPlanId, 'business');
      expect(v2.activeUser!.status, 'ACTIVE');
      // Callback fires only on real VERIFIED polling, not on manual activation — documents behaviour
      expect(callbackFired, isFalse);
    },
  );
}
