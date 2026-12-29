import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../models/pos_receipt_model.dart';

class TaxBreakdown {
  final double taxableBase;
  final double taxRatePercent;
  final double taxAmount;
  final double grossTotal;
  final bool taxInclusive;

  const TaxBreakdown({
    required this.taxableBase,
    required this.taxRatePercent,
    required this.taxAmount,
    required this.grossTotal,
    required this.taxInclusive,
  });
}

class PosReceiptSecurityService {
  static double _round2(double v) => (v * 100).roundToDouble() / 100.0;

  static TaxBreakdown calculateTaxBreakdown({
    required double netAfterDiscount,
    double taxRatePercent = 0.0,
    bool taxInclusive = false,
  }) {
    final cleanNet = netAfterDiscount < 0 ? 0.0 : netAfterDiscount;
    final cleanRate = taxRatePercent < 0 ? 0.0 : taxRatePercent;
    if (cleanRate == 0.0 || cleanNet == 0.0) {
      return TaxBreakdown(
        taxableBase: _round2(cleanNet),
        taxRatePercent: 0.0,
        taxAmount: 0.0,
        grossTotal: _round2(cleanNet),
        taxInclusive: taxInclusive,
      );
    }

    if (taxInclusive) {
      final base = _round2(cleanNet / (1.0 + (cleanRate / 100.0)));
      final tax = _round2(cleanNet - base);
      return TaxBreakdown(
        taxableBase: base,
        taxRatePercent: cleanRate,
        taxAmount: tax,
        grossTotal: _round2(cleanNet),
        taxInclusive: true,
      );
    } else {
      final tax = _round2(cleanNet * (cleanRate / 100.0));
      final gross = _round2(cleanNet + tax);
      return TaxBreakdown(
        taxableBase: _round2(cleanNet),
        taxRatePercent: cleanRate,
        taxAmount: tax,
        grossTotal: gross,
        taxInclusive: false,
      );
    }
  }

  static String computeReceiptSignature({
    required String receiptNumber,
    required String businessId,
    required String branchId,
    required String currencyCode,
    required double subtotal,
    required double discount,
    required double taxAmount,
    required double finalTotal,
    required DateTime createdAt,
  }) {
    final canonical = [
      receiptNumber.trim(),
      businessId.trim(),
      branchId.trim(),
      currencyCode.trim().toUpperCase(),
      subtotal.toStringAsFixed(2),
      discount.toStringAsFixed(2),
      taxAmount.toStringAsFixed(2),
      finalTotal.toStringAsFixed(2),
      createdAt.toUtc().toIso8601String(),
    ].join('|');

    final digest = sha256
        .convert(utf8.encode('TMG_POS_SIG_V1:$canonical'))
        .toString();
    return digest.substring(0, 24).toUpperCase();
  }

  static bool verifyReceiptSignature(PosReceiptModel receipt) {
    final sig = (receipt.receiptSignature ?? '').trim();
    if (sig.isEmpty) return false;
    final expected = computeReceiptSignature(
      receiptNumber: receipt.receiptNumber,
      businessId: receipt.businessId,
      branchId: receipt.branchId,
      currencyCode: receipt.currencyCode,
      subtotal: receipt.subtotalUGX,
      discount: receipt.discountUGX,
      taxAmount: receipt.taxAmount,
      finalTotal: receipt.finalTotalUGX,
      createdAt: receipt.createdAt,
    );
    return sig == expected;
  }

  static String maskPhoneForReceipt(String? phone) {
    final raw = (phone ?? '').trim();
    if (raw.isEmpty) return '';
    if (raw.length <= 4) return '****';
    final prefix = raw.startsWith('+') && raw.length >= 6
        ? raw.substring(0, 4)
        : '';
    final suffix = raw.substring(raw.length - 4);
    return prefix.isNotEmpty ? '$prefix **** $suffix' : '**** $suffix';
  }
}
