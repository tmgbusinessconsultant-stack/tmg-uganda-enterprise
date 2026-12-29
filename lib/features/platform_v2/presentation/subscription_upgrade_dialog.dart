// F2 family: docs/families/F2.md
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_service.dart';
import '../services/subscription_payment_service.dart';
import '../services/tmg_platform_v2_service.dart';

Future<void> showSubscriptionUpgradeDialog({
  required BuildContext context,
  required String currencyCode,
  VoidCallback? onPlanActivated,
}) async {
  final v2 = TmgPlatformV2Service.instance;
  if (v2.activeUser == null) {
    v2.bindLegacyBusinessUser(
      businessId: 'personal_local',
      fullName: 'Personal Member',
      phone: '',
      planName: 'Personal Free',
      currencyCode: currencyCode,
      countryCode: 'US',
    );
  }
  final user = v2.activeUser!;
  final plans = v2.allPlans
      .where((p) => p.isEnabled && p.monthlyUsd > 0)
      .toList();
  String selectedPlanId = plans.isNotEmpty ? plans.first.planId : 'personal';
  String billingCycle = 'monthly';
  PaymentGatewayProvider provider = PaymentGatewayProvider.paypal;
  final momoPhoneController = TextEditingController();
  bool submitting = false;
  bool pollingActive = false;
  String? statusBanner;
  bool statusIsError = false;
  Map<String, bool> liveGateways = const {
    'pesapal': true,
    'paypal': true,
    'mobile_money': true,
    'stripe': false,
    'flutterwave': false,
  };
  bool gatewaysLoaded = false;
  try {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          if (!gatewaysLoaded) {
            gatewaysLoaded = true;
            SubscriptionPaymentService.instance.fetchLivePaymentGateways().then(
              (gw) {
                if (ctx.mounted) setD(() => liveGateways = gw);
              },
            );
          }
          final plan = v2.planById(selectedPlanId);
          final usdMonthly = CurrencyService.planFeeForCurrency(
            selectedPlanId,
            'USD',
          );
          final usdBase = billingCycle == 'yearly'
              ? usdMonthly * 10
              : usdMonthly;
          final monthlyLocal = CurrencyService.planFeeForCurrency(
            selectedPlanId,
            currencyCode,
          );
          final converted = billingCycle == 'yearly'
              ? monthlyLocal * 10
              : monthlyLocal;
          final isGatewayLive = liveGateways[provider.code] ?? false;
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 18,
            ),
            title: const Text(
              'Upgrade TMG Plan (Instant Verified)',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: TmgColors.primaryNavy,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Current Plan: ${v2.activePlan.name} \u2022 Active Currency: $currencyCode',
                    style: const TextStyle(
                      fontSize: 12,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selectedPlanId,
                    decoration: const InputDecoration(
                      labelText: 'Select Subscription Plan',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: plans
                        .map(
                          (p) => DropdownMenuItem(
                            value: p.planId,
                            child: Text(
                              '${p.name} (\$${p.monthlyUsd.toStringAsFixed(0)}/mo)',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setD(() => selectedPlanId = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'monthly',
                        label: Text('Monthly', style: TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: 'yearly',
                        label: Text(
                          'Yearly (-17%)',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                    selected: {billingCycle},
                    onSelectionChanged: (s) =>
                        setD(() => billingCycle = s.first),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<PaymentGatewayProvider>(
                    isExpanded: true,
                    initialValue: provider,
                    decoration: const InputDecoration(
                      labelText: 'Payment Gateway',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: PaymentGatewayProvider.values.map((g) {
                      final live = liveGateways[g.code] ?? false;
                      final suffix = live ? '' : ' (Use PayPal for Cards)';
                      return DropdownMenuItem(
                        value: g,
                        child: Text('${g.label}$suffix'),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setD(() {
                          provider = v;
                          statusBanner = null;
                          statusIsError = false;
                        });
                      }
                    },
                  ),
                  if (!isGatewayLive) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: TmgColors.warningSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: TmgColors.warningSurface),
                      ),
                      child: const Text(
                        'Direct Stripe/Flutterwave API keys are not active on this server yet. Select PayPal above to pay securely with Visa, Mastercard, Amex, or PayPal Balance.',
                        style: TextStyle(
                          fontSize: 11,
                          color: TmgColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  if (provider == PaymentGatewayProvider.mobileMoney) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: momoPhoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Mobile Money Phone Number',
                        hintText: '+256 7XX XXX XXX',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: TmgColors.bgLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Total Due: ${CurrencyService.format(converted, currencyCode)} (\$$usdBase USD)\nPlan activates automatically as soon as ${provider.name.toUpperCase()} confirms payment.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (statusBanner != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: statusIsError
                            ? TmgColors.negativeSurface
                            : TmgColors.activeSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: statusIsError
                              ? TmgColors.negativeSurface
                              : TmgColors.activeSurface,
                        ),
                      ),
                      child: Row(
                        children: [
                          if (pollingActive && !statusIsError) ...[
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                              statusBanner!,
                              style: TextStyle(
                                fontSize: 12,
                                color: statusIsError
                                    ? TmgColors.negative
                                    : TmgColors.statusGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  pollingActive = false;
                  Navigator.pop(ctx);
                },
                child: const Text('Close'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: (submitting || !isGatewayLive)
                    ? null
                    : () async {
                        setD(() {
                          submitting = true;
                          statusBanner = null;
                          statusIsError = false;
                        });
                        if (provider == PaymentGatewayProvider.mobileMoney) {
                          final momoRes = await SubscriptionPaymentService
                              .instance
                              .requestMobileMoneyPayment(
                                user: user,
                                targetPlan: plan,
                                billingCycle: billingCycle,
                                phoneNumber: momoPhoneController.text,
                                displayAmount: converted,
                                displayCurrency: currencyCode,
                              );
                          setD(() {
                            submitting = false;
                            statusIsError = momoRes.error != null;
                            pollingActive = momoRes.error == null;
                            statusBanner =
                                momoRes.error ??
                                'MoMo prompt sent (Ref: ${momoRes.referenceId})! Approve on your phone\u2014waiting for confirmation...';
                          });
                          if (momoRes.error == null &&
                              momoRes.referenceId != null) {
                            for (
                              int i = 0;
                              i < 18 && pollingActive && ctx.mounted;
                              i++
                            ) {
                              await Future.delayed(const Duration(seconds: 4));
                              final st = await SubscriptionPaymentService
                                  .instance
                                  .checkMobileMoneyStatus(
                                    referenceId: momoRes.referenceId!,
                                  );
                              if (st == 'SUCCESSFUL' || st == 'COMPLETED') {
                                SubscriptionPaymentService.instance
                                    .applyLocalPlanActivation(
                                      uid: user.uid,
                                      planId: plan.planId,
                                    );
                                onPlanActivated?.call();
                                if (ctx.mounted) {
                                  setD(() {
                                    pollingActive = false;
                                    statusIsError = false;
                                    statusBanner =
                                        '\u2705 Mobile Money payment confirmed! Your ${plan.name} plan is now ACTIVE.';
                                  });
                                }
                                break;
                              } else if (st == 'FAILED' || st == 'REJECTED') {
                                if (ctx.mounted) {
                                  setD(() {
                                    pollingActive = false;
                                    statusIsError = true;
                                    statusBanner = '\u274C Mobile Money payment was declined or timed out. No funds were deducted.';
                                  });
                                }
                                break;
                              }
                            }
                          }
                          return;
                        }
                        if (provider == PaymentGatewayProvider.pesapal) {
                          const pesapalSupported = {
                            'UGX',
                            'KES',
                            'TZS',
                            'RWF',
                            'USD',
                            'GBP',
                            'EUR',
                          };
                          final useNativeCurr = pesapalSupported.contains(
                            currencyCode.toUpperCase(),
                          );
                          final pspRes = await SubscriptionPaymentService
                              .instance
                              .createPesapalCheckoutOrder(
                                user: user,
                                targetPlan: plan,
                                billingCycle: billingCycle,
                                displayAmount: useNativeCurr
                                    ? converted
                                    : usdBase.toDouble(),
                                displayCurrency: useNativeCurr
                                    ? currencyCode.toUpperCase()
                                    : 'USD',
                              );
                          setD(() {
                            submitting = false;
                            statusIsError = pspRes.error != null;
                            pollingActive = pspRes.error == null;
                            statusBanner = pspRes.error ?? 'Pesapal checkout opened! Complete payment (MoMo / Card) in the window\u2014this screen will unlock automatically.';
                          });
                          if (pspRes.error == null &&
                              pspRes.approvalUrl != null &&
                              pspRes.approvalUrl!.isNotEmpty) {
                            final uri = Uri.tryParse(pspRes.approvalUrl!);
                            if (uri != null) {
                              await launchUrl(
                                uri,
                                mode: kIsWeb
                                    ? LaunchMode.platformDefault
                                    : LaunchMode.externalApplication,
                                webOnlyWindowName: '_blank',
                              );
                            }
                            final orderId = pspRes.paymentId ?? '';
                            if (orderId.isNotEmpty) {
                              for (
                                int i = 0;
                                i < 45 && pollingActive && ctx.mounted;
                                i++
                              ) {
                                await Future.delayed(
                                  const Duration(seconds: 3),
                                );
                                final check = await SubscriptionPaymentService
                                    .instance
                                    .checkOrderStatus(reference: orderId);
                                if (check.status == 'VERIFIED' ||
                                    check.status == 'COMPLETED') {
                                  SubscriptionPaymentService.instance
                                      .applyLocalPlanActivation(
                                        uid: user.uid,
                                        planId: check.planId,
                                      );
                                  onPlanActivated?.call();
                                  if (ctx.mounted) {
                                    setD(() {
                                      pollingActive = false;
                                      statusIsError = false;
                                      statusBanner =
                                          '\u2705 Pesapal payment confirmed! Your ${plan.name} plan is now ACTIVE.';
                                    });
                                  }
                                  break;
                                } else if (check.status == 'FAILED') {
                                  if (ctx.mounted) {
                                    setD(() {
                                      pollingActive = false;
                                      statusIsError = true;
                                      statusBanner = '\u274C Pesapal payment was declined or cancelled.';
                                    });
                                  }
                                  break;
                                }
                              }
                            }
                          }
                          return;
                        }
                        if (provider == PaymentGatewayProvider.paypal) {
                          final pp = await SubscriptionPaymentService.instance
                              .createPayPalCheckoutOrder(
                                user: user,
                                targetPlan: plan,
                                billingCycle: billingCycle,
                                usdAmount: usdBase.toDouble(),
                                displayAmount: converted,
                                displayCurrency: currencyCode,
                              );
                          setD(() {
                            submitting = false;
                            statusIsError = pp.error != null;
                            pollingActive = pp.error == null;
                            statusBanner =
                                pp.error ??
                                'PayPal Order ${pp.paymentId} opened! Complete payment in the PayPal window\u2014this screen will unlock automatically.';
                          });
                          if (pp.error == null &&
                              pp.approvalUrl != null &&
                              pp.approvalUrl!.isNotEmpty) {
                            final uri = Uri.tryParse(pp.approvalUrl!);
                            if (uri != null) {
                              await launchUrl(
                                uri,
                                mode: kIsWeb
                                    ? LaunchMode.platformDefault
                                    : LaunchMode.externalApplication,
                                webOnlyWindowName: '_blank',
                              );
                            }
                            final orderId = pp.paymentId ?? '';
                            if (orderId.isNotEmpty) {
                              for (
                                int i = 0;
                                i < 45 && pollingActive && ctx.mounted;
                                i++
                              ) {
                                await Future.delayed(
                                  const Duration(seconds: 3),
                                );
                                final check = await SubscriptionPaymentService
                                    .instance
                                    .checkOrderStatus(reference: orderId);
                                if (check.status == 'VERIFIED' ||
                                    check.status == 'COMPLETED') {
                                  SubscriptionPaymentService.instance
                                      .applyLocalPlanActivation(
                                        uid: user.uid,
                                        planId: check.planId,
                                      );
                                  onPlanActivated?.call();
                                  if (ctx.mounted) {
                                    setD(() {
                                      pollingActive = false;
                                      statusIsError = false;
                                      statusBanner =
                                          '\u2705 PayPal payment confirmed! Your ${plan.name} plan is now ACTIVE.';
                                    });
                                  }
                                  break;
                                } else if (check.status == 'CANCELLED') {
                                  if (ctx.mounted) {
                                    setD(() {
                                      pollingActive = false;
                                      statusIsError = true;
                                      statusBanner = '\u26A0\uFE0F PayPal checkout was cancelled. No charge was made\u2014you can retry anytime.';
                                    });
                                  }
                                  break;
                                } else if (check.status == 'FAILED') {
                                  if (ctx.mounted) {
                                    setD(() {
                                      pollingActive = false;
                                      statusIsError = true;
                                      statusBanner = '\u274C PayPal payment was declined. Please check your card or try Mobile Money.';
                                    });
                                  }
                                  break;
                                }
                              }
                            }
                          }
                          return;
                        }
                      },
                icon: const Icon(Icons.verified_user, size: 16),
                label: Text(
                  submitting ? 'Connecting...' : 'Proceed to Checkout',
                ),
              ),
            ],
          );
        },
      ),
    );
  } finally {
    momoPhoneController.dispose();
  }
}
