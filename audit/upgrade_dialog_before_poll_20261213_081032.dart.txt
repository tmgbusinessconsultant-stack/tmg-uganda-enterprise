import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_service.dart';
import '../services/subscription_payment_service.dart';
import '../services/tmg_platform_v2_service.dart';

Future<void> showSubscriptionUpgradeDialog({
  required BuildContext context,
  required String currencyCode,
}) async {
  final v2 = TmgPlatformV2Service.instance;
  if (v2.activeUser == null) { v2.bindLegacyBusinessUser(businessId: 'personal_local', fullName: 'Personal Member', phone: '', planName: 'Personal Free', currencyCode: currencyCode, countryCode: 'US'); }
  final user = v2.activeUser!;

  final plans = v2.allPlans.where((p) => p.isEnabled && p.monthlyUsd > 0).toList();
  String selectedPlanId = plans.isNotEmpty ? plans.first.planId : 'personal';
  String billingCycle = 'monthly';
  PaymentGatewayProvider provider = PaymentGatewayProvider.paypal;
  final momoPhoneController = TextEditingController();
  bool submitting = false;
  String? statusBanner;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final plan = v2.planById(selectedPlanId);
        final usdMonthly = CurrencyService.planFeeForCurrency(selectedPlanId, 'USD');
        final usdBase = billingCycle == 'yearly' ? usdMonthly * 10 : usdMonthly;
        final monthlyLocal = CurrencyService.planFeeForCurrency(selectedPlanId, currencyCode); final converted = billingCycle == 'yearly' ? monthlyLocal * 10 : monthlyLocal;

        return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          title: const Text('Upgrade TMG Plan (Webhook Verified)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TmgColors.primaryNavy)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Current Plan: ${v2.activePlan.name} \u2022 Active Currency: $currencyCode', style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: selectedPlanId,
                  decoration: const InputDecoration(labelText: 'Select Subscription Plan', border: OutlineInputBorder(), isDense: true),
                  items: plans
                      .map((p) => DropdownMenuItem(value: p.planId, child: Text('${p.name} (\$${p.monthlyUsd.toStringAsFixed(0)}/mo)')))
                      .toList(),
                  onChanged: (v) { if (v != null) setD(() => selectedPlanId = v); },
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'monthly',
                      label: Text('Monthly', style: TextStyle(fontSize: 11.5)),
                    ),
                    ButtonSegment(
                      value: 'yearly',
                      label: Text('Yearly (-17%)', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                  selected: {billingCycle},
                  onSelectionChanged: (s) => setD(() => billingCycle = s.first),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<PaymentGatewayProvider>(
                  isExpanded: true,
                  initialValue: provider,
                  decoration: const InputDecoration(labelText: 'Payment Gateway', border: OutlineInputBorder(), isDense: true),
                  items: PaymentGatewayProvider.values
                      .map((g) => DropdownMenuItem(value: g, child: Text(g.label)))
                      .toList(),
                  onChanged: (v) { if (v != null) setD(() => provider = v); },
                ),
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
                  decoration: BoxDecoration(color: Colors.blueGrey.shade50, borderRadius: BorderRadius.circular(8)),
                  child: Text(
                    'Total Due: ${CurrencyService.format(converted, currencyCode)} (\$$usdBase USD)\nPlan activates automatically once ${provider.name.toUpperCase()} webhook confirms payment.',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
                if (statusBanner != null) ...[
                  const SizedBox(height: 8),
                  Text(statusBanner!, style: const TextStyle(fontSize: 11.5, color: TmgColors.statusGreen, fontWeight: FontWeight.bold)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
              onPressed: submitting
                  ? null
                  : () async {
                      setD(() => submitting = true);
                      if (provider == PaymentGatewayProvider.mobileMoney) {
                        final momoRes = await SubscriptionPaymentService.instance.requestMobileMoneyPayment(
                          user: user,
                          targetPlan: plan,
                          billingCycle: billingCycle,
                          phoneNumber: momoPhoneController.text,
                          displayAmount: converted,
                          displayCurrency: currencyCode,
                        );
                        setD(() {
                          submitting = false;
                          statusBanner = momoRes.error ??
                              'MoMo prompt sent (Ref: ${momoRes.referenceId})! Approve on your phone\u2014plan activates automatically.';
                        });
                        if (momoRes.error == null && momoRes.referenceId != null) {
                          for (int i = 0; i < 12; i++) {
                            await Future<void>.delayed(const Duration(seconds: 5));
                            final st = await SubscriptionPaymentService.instance.checkMobileMoneyStatus(
                              referenceId: momoRes.referenceId!,
                            );
                            if (st == 'SUCCESSFUL' || st == 'COMPLETED') {
                              if (ctx.mounted) {
                                setD(() => statusBanner = '\u2705 Mobile Money payment confirmed! Your ${plan.name} plan is now ACTIVE.');
                              }
                              break;
                            } else if (st == 'FAILED' || st == 'REJECTED') {
                              if (ctx.mounted) {
                                setD(() => statusBanner = '\u274C Mobile Money payment was declined or timed out.');
                              }
                              break;
                            }
                          }
                        }
                        return;
                      }
                      if (provider == PaymentGatewayProvider.paypal) {
                        final pp = await SubscriptionPaymentService.instance.createPayPalCheckoutOrder(
                          user: user,
                          targetPlan: plan,
                          billingCycle: billingCycle,
                          usdAmount: usdBase.toDouble(),
                          displayAmount: converted,
                          displayCurrency: currencyCode,
                        );
                        setD(() {
                          submitting = false;
                          statusBanner = pp.error ??
                              'PayPal Order ${pp.paymentId} created! Complete payment in browser\u2014plan activates automatically via webhook.';
                        });
                        if (pp.error == null && pp.approvalUrl != null && pp.approvalUrl!.isNotEmpty) {
                          final uri = Uri.tryParse(pp.approvalUrl!);
                          if (uri != null) {
                            await launchUrl(uri, mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication);
                          }
                        }
                        return;
                      }
                      final res = await SubscriptionPaymentService.instance.createPendingCheckoutIntent(
                        user: user,
                        targetPlan: plan,
                        provider: provider,
                        billingCycle: billingCycle,
                        displayAmount: converted,
                        displayCurrency: currencyCode,
                      );
                      setD(() {
                        submitting = false;
                        statusBanner = res.error ??
                            'Checkout intent ${res.paymentId} created! Awaiting ${provider.name.toUpperCase()} webhook confirmation.';
                      });
                    },
              icon: const Icon(Icons.verified_user, size: 16),
              label: Text(submitting ? 'Creating Intent...' : 'Proceed to Checkout'),
            ),
          ],
        );
      },
    ),
  );
}



