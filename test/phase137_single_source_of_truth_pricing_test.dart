import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/features/platform_v2/services/tmg_platform_v2_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p137_');
    Hive.init(dir.path);
  });

  test('Phase 137: Single-source-of-truth dynamic pricing across Personal/Business plans, TmgStore & Admin edits', () async {
    final v2 = TmgPlatformV2Service.instance;
    await v2.resetCanonicalDefaultPlans();
    final store = TmgStore();

    expect(CurrencyService.planFeeForCurrency('personal_free', 'USD'), 0.0);
    expect(CurrencyService.planFeeForCurrency('personal_premium', 'USD'), 9.0);
    expect(CurrencyService.planFeeForCurrency('free', 'USD'), 0.0);
    expect(CurrencyService.planFeeForCurrency('starter', 'USD'), 9.0);
    expect(CurrencyService.planFeeForCurrency('business', 'USD'), 19.0);
    expect(CurrencyService.planFeeForCurrency('enterprise', 'USD'), 49.0);

    // TmgStore UGX fees speak directly with TmgPlatformV2Service
    expect(store.freeFeeUGX, 0.0);
    expect(
      store.starterFeeUGX,
      CurrencyService.planFeeForCurrency('starter', 'UGX'),
    );
    expect(
      store.growthFeeUGX,
      CurrencyService.planFeeForCurrency('business', 'UGX'),
    );

    // Admin edits Business plan price from $19 -> $29 and maxBranches 3 -> 7
    final bizPlan = v2.planById('business');
    await v2.upsertPlan(
      bizPlan.copyWith(monthlyUsd: 29, yearlyUsd: 290, maxBranches: 7),
    );
    expect(CurrencyService.planFeeForCurrency('business', 'USD'), 29.0);
    expect(
      store.growthFeeUGX,
      CurrencyService.planFeeForCurrency('business', 'UGX'),
    );
    expect(
      v2.planById('business').dynamicFeatureBullets.first,
      contains('7 Branches'),
    );

    // Admin updates live QAR exchange rate
    await v2.updateFxRates({'QAR': 3.65});
    expect(
      CurrencyService.planFeeForCurrency('business', 'QAR'),
      (29.0 * 3.65).roundToDouble(),
    );

    // Reset restores canonical baseline cleanly
    await v2.resetCanonicalDefaultPlans();
    expect(CurrencyService.planFeeForCurrency('business', 'USD'), 19.0);
  });
}
