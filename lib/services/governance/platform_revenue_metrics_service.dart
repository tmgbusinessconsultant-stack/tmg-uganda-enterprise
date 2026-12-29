import '../../core/utils/currency_service.dart';
import '../../models/business_model.dart';
import '../../features/platform_v2/services/subscription_payment_service.dart';
import '../../features/platform_v2/services/tmg_platform_v2_service.dart';

class PlatformRevenueSnapshot {
  final String reportingCurrency;
  final DateTime calculatedAtUtc;
  final double contractedMrrUsd;
  final double projectedArrUsd;
  final double verifiedCollectedUsd;
  final double outstandingBalanceUsd;
  final int totalTenants;
  final int activePaidSubscriptions;
  final int blockedTenants;
  final double blockedTenantRatioPercent;
  final int pendingPaymentIntents;

  const PlatformRevenueSnapshot({
    required this.reportingCurrency,
    required this.calculatedAtUtc,
    required this.contractedMrrUsd,
    required this.projectedArrUsd,
    required this.verifiedCollectedUsd,
    required this.outstandingBalanceUsd,
    required this.totalTenants,
    required this.activePaidSubscriptions,
    required this.blockedTenants,
    required this.blockedTenantRatioPercent,
    required this.pendingPaymentIntents,
  });
}

class PlatformRevenueMetricsService {
  static const String platformReportingCurrency = 'USD';

  static PlatformRevenueSnapshot compute({
    required List<BusinessModel> clients,
    TmgPlatformV2Service? v2Service,
    SubscriptionPaymentService? paymentService,
  }) {
    final v2 = v2Service ?? TmgPlatformV2Service.instance;
    final payments = paymentService ?? SubscriptionPaymentService.instance;
    final plansById = {for (final p in v2.allPlans) p.planId.toLowerCase(): p};

    double contractedMrr = 0.0;
    double verifiedCollected = 0.0;
    double outstanding = 0.0;
    int activePaidCount = 0;

    for (final b in clients) {
      final hasVerifiedPayment =
          b.momoPayments.any((p) => p.isVerified) || b.amountPaidUGX > 0;
      if (!b.isBlocked && hasVerifiedPayment) {
        activePaidCount++;
        final matchedPlan = plansById[b.planName.trim().toLowerCase()];
        if (matchedPlan != null && matchedPlan.monthlyUsd > 0) {
          contractedMrr += matchedPlan.monthlyUsd;
        } else {
          contractedMrr += CurrencyService.convert(
            b.monthlyFeeUGX,
            b.currencyCode,
            platformReportingCurrency,
          );
        }
      }

      for (final p in b.momoPayments.where((x) => x.isVerified)) {
        verifiedCollected += CurrencyService.convert(
          p.amountUGX,
          b.currencyCode,
          platformReportingCurrency,
        );
      }
      if (b.momoPayments.isEmpty && b.amountPaidUGX > 0) {
        verifiedCollected += CurrencyService.convert(
          b.amountPaidUGX,
          b.currencyCode,
          platformReportingCurrency,
        );
      }

      if (b.balanceRemainingUGX > 0) {
        outstanding += CurrencyService.convert(
          b.balanceRemainingUGX,
          b.currencyCode,
          platformReportingCurrency,
        );
      }
    }

    final blockedCount = clients.where((b) => b.isBlocked).length;
    final blockedRatio = clients.isEmpty
        ? 0.0
        : (blockedCount / clients.length) * 100.0;

    return PlatformRevenueSnapshot(
      reportingCurrency: platformReportingCurrency,
      calculatedAtUtc: DateTime.now().toUtc(),
      contractedMrrUsd: contractedMrr,
      projectedArrUsd: contractedMrr * 12.0,
      verifiedCollectedUsd: verifiedCollected,
      outstandingBalanceUsd: outstanding,
      totalTenants: clients.length,
      activePaidSubscriptions: activePaidCount,
      blockedTenants: blockedCount,
      blockedTenantRatioPercent: blockedRatio,
      pendingPaymentIntents: payments.pendingIntents.length,
    );
  }
}
