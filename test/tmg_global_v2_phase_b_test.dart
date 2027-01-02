import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/payments/payment_provider.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_phase_b_');
    Hive.init(dir.path);
  });
  test('Phase B1: Live Demo Workspace enforces 24-hour (1440m) expiry & formatted countdown', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS', market: TmgMarket.global);
    expect(store.isDemoSession, isTrue);
    expect(store.demoMinutesRemaining, inInclusiveRange(1439, 1440));
    expect(store.demoRemainingFormatted, contains('remaining'));
    expect(store.checkAndEnforceDemoTimeout(), isFalse);
    // Simulate 24 hours + 1 minute elapsed -> automatic expiry cleanup
    store.demoStartedAt = DateTime.now().subtract(
      const Duration(hours: 24, minutes: 1),
    );
    expect(store.demoMinutesRemaining, 0);
    expect(store.demoRemainingFormatted, 'Expired');
    expect(store.checkAndEnforceDemoTimeout(), isTrue);
    expect(store.isDemoSession, isFalse);
    expect(store.currentUserRole, isNull);
  });
  test('Phase B2: Global PaymentProviderRouter adapts options by currency & executes checkout', () async {
    final usdOptions = PaymentProviderRouter.optionsForCurrency('USD');
    expect(usdOptions.first.gateway, GlobalGatewayType.stripeCard);
    expect(usdOptions.first.isRecommended, isTrue);
    expect(
      usdOptions.any((o) => o.gateway == GlobalGatewayType.mobileMoney),
      isFalse,
    );
    final ugxOptions = PaymentProviderRouter.optionsForCurrency('UGX');
    expect(ugxOptions.first.gateway, GlobalGatewayType.mobileMoney);
    expect(ugxOptions.first.isRecommended, isTrue);
    final stripe = PaymentProviderRouter.byGateway(
      GlobalGatewayType.stripeCard,
    );
    final res = await stripe.initiateCheckout(
      businessId: 'biz_1',
      planKey: 'BUSINESS',
      amount: 19.0,
      currencyCode: 'USD',
    );
    expect(res.success, isTrue);
    expect(res.transactionReference, startsWith('STR-'));
  });
}
