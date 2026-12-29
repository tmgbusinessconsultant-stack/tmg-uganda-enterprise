import '../../services/governance/tmg_dynamic_quota_service.dart';
import '../../services/offline/tmg_store.dart';

class OcrReceiptIngestionResult {
  final TmgQuotaCheckResult quotaResult;
  final String detectedCategory;
  final double? detectedAmount;
  final String detectedCurrency;
  final bool transactionLogged;

  const OcrReceiptIngestionResult({
    required this.quotaResult,
    required this.detectedCategory,
    this.detectedAmount,
    this.detectedCurrency = 'USD',
    this.transactionLogged = false,
  });
}

class PersonalAutomationService {
  static String suggestCategory(String text, {String type = 'expense'}) {
    if (type == 'income') {
      final lower = text.toLowerCase();
      if (lower.contains('salary') || lower.contains('payroll')) {
        return 'Salary';
      }
      if (lower.contains('client') ||
          lower.contains('invoice') ||
          lower.contains('consult')) {
        return 'Freelance & Consulting';
      }
      if (lower.contains('dividend') || lower.contains('interest')) {
        return 'Investments';
      }
      return 'Income';
    }

    final q = text.toLowerCase();
    if (q.contains('uber') ||
        q.contains('bolt') ||
        q.contains('fuel') ||
        q.contains('petrol') ||
        q.contains('bus') ||
        q.contains('flight') ||
        q.contains('taxi') ||
        q.contains('karwa')) {
      return 'Transport';
    }
    if (q.contains('supermarket') ||
        q.contains('grocery') ||
        q.contains('groceries') ||
        q.contains('market') ||
        q.contains('carrefour') ||
        q.contains('shoprite') ||
        q.contains('lulu') ||
        q.contains('tesco')) {
      return 'Groceries';
    }
    if (q.contains('restaurant') ||
        q.contains('cafe') ||
        q.contains('coffee') ||
        q.contains('lunch') ||
        q.contains('dinner') ||
        q.contains('pizza')) {
      return 'Dining';
    }
    if (q.contains('electric') ||
        q.contains('water') ||
        q.contains('internet') ||
        q.contains('wifi') ||
        q.contains('airtime') ||
        q.contains('utility') ||
        q.contains('kahramaa') ||
        q.contains('umeme')) {
      return 'Utilities';
    }
    if (q.contains('rent') ||
        q.contains('landlord') ||
        q.contains('apartment') ||
        q.contains('mortgage')) {
      return 'Housing & Rent';
    }
    if (q.contains('pharmacy') ||
        q.contains('hospital') ||
        q.contains('clinic') ||
        q.contains('doctor') ||
        q.contains('dental')) {
      return 'Healthcare';
    }
    if (q.contains('netflix') ||
        q.contains('spotify') ||
        q.contains('cloud') ||
        q.contains('subscription') ||
        q.contains('software')) {
      return 'Subscriptions';
    }
    return 'General';
  }

  static String detectCurrency(String ocrText, {String fallback = 'USD'}) {
    final upper = ocrText.toUpperCase();
    if (upper.contains('QAR') || upper.contains('QR ')) return 'QAR';
    if (upper.contains('UGX') || upper.contains('USH')) return 'UGX';
    if (upper.contains('EUR') || ocrText.contains('\u20AC')) return 'EUR';
    if (upper.contains('GBP') || ocrText.contains('\u00A3')) return 'GBP';
    if (upper.contains('USD') || ocrText.contains(r'$')) return 'USD';
    return fallback;
  }

  static double? extractPrimaryAmount(String ocrText) {
    final totalLine = RegExp(
      r'(?:grand\s*total|amount\s*paid|total|amount|paid|sum|due)\s*[:\-]?\s*(?:usd|ugx|qar|eur|gbp|\$|\u20AC|\u00A3)?\s*([0-9]+(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\s*(?:usd|ugx|qar|eur|gbp)?',
      caseSensitive: false,
    ).firstMatch(ocrText);
    if (totalLine != null) {
      final raw = totalLine.group(1)!.replaceAll(',', '');
      final val = double.tryParse(raw);
      if (val != null) return val;
    }

    final prefixMatch = RegExp(
      r'(?:usd|ugx|qar|eur|gbp|\$|\u20AC|\u00A3)\s*([0-9]+(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    ).firstMatch(ocrText);
    if (prefixMatch != null) {
      final raw = prefixMatch.group(1)!.replaceAll(',', '');
      final val = double.tryParse(raw);
      if (val != null) return val;
    }

    final suffixMatch = RegExp(
      r'([0-9]+(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\s*(?:usd|ugx|qar|eur|gbp)\b',
      caseSensitive: false,
    ).firstMatch(ocrText);
    if (suffixMatch != null) {
      final raw = suffixMatch.group(1)!.replaceAll(',', '');
      return double.tryParse(raw);
    }

    return null;
  }

  static OcrReceiptIngestionResult ingestScannedReceipt({
    required TmgStore store,
    required String userId,
    required String title,
    required String ocrText,
    String? autoExpenseWalletId,
    int fileSizeBytes = 2048,
  }) {
    final category = suggestCategory('$title $ocrText', type: 'expense');
    final amount = extractPrimaryAmount(ocrText);
    final currency = detectCurrency(ocrText);

    final quotaCheck = store.addVaultDocument(
      title: title,
      scope: 'personal',
      ownerId: userId,
      folder: 'Receipts',
      mimeType: 'image/jpeg',
      fileSizeBytes: fileSizeBytes,
      isScannedOcr: true,
      extractedText: ocrText,
      tags: ['ocr', 'receipt', category.toLowerCase(), currency.toLowerCase()],
    );

    if (!quotaCheck.allowed) {
      return OcrReceiptIngestionResult(
        quotaResult: quotaCheck,
        detectedCategory: category,
        detectedAmount: amount,
        detectedCurrency: currency,
        transactionLogged: false,
      );
    }

    var logged = false;
    if (autoExpenseWalletId != null &&
        autoExpenseWalletId.isNotEmpty &&
        amount != null &&
        amount > 0) {
      final err = store.recordPersonalTransaction(
        walletId: autoExpenseWalletId,
        type: 'expense',
        amount: amount,
        category: category,
        note: 'OCR Scan ($currency): $title',
        userId: userId,
      );
      logged = (err == null);
    }

    return OcrReceiptIngestionResult(
      quotaResult: quotaCheck,
      detectedCategory: category,
      detectedAmount: amount,
      detectedCurrency: currency,
      transactionLogged: logged,
    );
  }
}
