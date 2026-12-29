import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/partners/partner_withdrawal_request.dart';

enum PartnerPaymentRail {
  mtnMomo,
  airtelMoney,
  flutterwave,
  qpayQatar,
  stripeConnect,
  bankTransfer,
}

extension PartnerPaymentRailX on PartnerPaymentRail {
  String get code {
    switch (this) {
      case PartnerPaymentRail.mtnMomo:
        return 'MTN_MOMO';
      case PartnerPaymentRail.airtelMoney:
        return 'AIRTEL_MONEY';
      case PartnerPaymentRail.flutterwave:
        return 'FLUTTERWAVE';
      case PartnerPaymentRail.qpayQatar:
        return 'QPAY_QATAR';
      case PartnerPaymentRail.stripeConnect:
        return 'STRIPE_CONNECT';
      case PartnerPaymentRail.bankTransfer:
        return 'BANK_TRANSFER';
    }
  }
}

class PartnerPayoutGatewayResult {
  final bool success;
  final PartnerPaymentRail rail;
  final String? providerReference;
  final String? errorMessage;

  const PartnerPayoutGatewayResult({
    required this.success,
    required this.rail,
    this.providerReference,
    this.errorMessage,
  });
}

typedef PartnerGatewayHttpExecutor =
    Future<PartnerPayoutGatewayResult> Function({
      required PartnerWithdrawalRequest request,
      required PartnerPaymentRail rail,
      required String idempotencyKey,
    });

class PartnerPaymentGatewayService {
  static const String _gatewayBaseUrl = String.fromEnvironment(
    'TMG_PAYMENT_GATEWAY_URL',
    defaultValue: '',
  );
  static const String _gatewayApiKey = String.fromEnvironment(
    'TMG_PAYMENT_GATEWAY_KEY',
    defaultValue: '',
  );

  /// Optional injectable executor for unit tests or custom enterprise settlement hooks.
  static PartnerGatewayHttpExecutor? customExecutor;

  /// Resolves the best regional payment rail from payoutMethod & currencyCode.
  static PartnerPaymentRail resolveRail({
    required String payoutMethod,
    required String currencyCode,
  }) {
    final m = payoutMethod.toLowerCase();
    final c = currencyCode.toUpperCase();
    if (m.contains('mtn')) return PartnerPaymentRail.mtnMomo;
    if (m.contains('airtel')) return PartnerPaymentRail.airtelMoney;
    if (m.contains('flutterwave')) return PartnerPaymentRail.flutterwave;
    if (m.contains('qpay') || m.contains('sadad') || c == 'QAR') {
      return PartnerPaymentRail.qpayQatar;
    }
    if (m.contains('stripe') || c == 'USD' || c == 'EUR' || c == 'GBP') {
      return PartnerPaymentRail.stripeConnect;
    }
    if (c == 'UGX' || c == 'KES' || c == 'TZS' || c == 'RWF') {
      return PartnerPaymentRail.flutterwave;
    }
    return PartnerPaymentRail.bankTransfer;
  }

  /// Disburses a verified withdrawal request through the configured payment rail.
  static Future<PartnerPayoutGatewayResult> disbursePayout({
    required PartnerWithdrawalRequest request,
    PartnerPaymentRail? overrideRail,
    http.Client? httpClient,
  }) async {
    final rail =
        overrideRail ??
        resolveRail(
          payoutMethod: request.payoutMethod,
          currencyCode: request.currencyCode,
        );

    if (customExecutor != null) {
      return customExecutor!(
        request: request,
        rail: rail,
        idempotencyKey: request.requestId,
      );
    }

    if (_gatewayBaseUrl.trim().isEmpty) {
      return PartnerPayoutGatewayResult(
        success: false,
        rail: rail,
        errorMessage: 'Live payment gateway endpoint (TMG_PAYMENT_GATEWAY_URL) is not configured.',
      );
    }

    final client = httpClient ?? http.Client();
    try {
      final uri = Uri.parse(
        '${_gatewayBaseUrl.replaceAll(RegExp(r'/+$'), '')}/v1/partners/payouts',
      );
      final response = await client.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Idempotency-Key': request.requestId,
          if (_gatewayApiKey.isNotEmpty)
            'Authorization': 'Bearer $_gatewayApiKey',
        },
        body: jsonEncode({
          'requestId': request.requestId,
          'partnerId': request.partnerId,
          'partnerName': request.partnerName,
          'amount': request.amount,
          'currencyCode': request.currencyCode,
          'rail': rail.code,
          'payoutMethod': request.payoutMethod,
          'payoutAccount': request.payoutAccount,
        }),
      );

      final decoded = response.body.isNotEmpty
          ? jsonDecode(response.body) as Map<String, dynamic>
          : <String, dynamic>{};

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final ref =
            (decoded['providerReference'] ??
                    decoded['transactionId'] ??
                    '${rail.code}-${request.requestId}')
                .toString();
        return PartnerPayoutGatewayResult(
          success: true,
          rail: rail,
          providerReference: ref,
        );
      }

      return PartnerPayoutGatewayResult(
        success: false,
        rail: rail,
        errorMessage:
            (decoded['error'] ?? 'Gateway HTTP ${response.statusCode}')
                .toString(),
      );
    } catch (e) {
      return PartnerPayoutGatewayResult(
        success: false,
        rail: rail,
        errorMessage: 'Gateway network error: $e',
      );
    } finally {
      if (httpClient == null) {
        client.close();
      }
    }
  }
}
