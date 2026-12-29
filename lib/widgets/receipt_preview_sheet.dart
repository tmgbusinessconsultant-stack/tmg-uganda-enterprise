// F4 family: docs/families/F4.md
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../core/localization/language_governance_engine.dart';
import '../models/business_model.dart';
import '../services/analytics/enterprise_effectiveness_scorecard.dart';
import '../services/customers/customer_service_hub_engine.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../core/theme/app_theme.dart';
import '../models/pos_receipt_model.dart';
import '../services/exports/receipt_print_service.dart';
import '../services/offline/tmg_store.dart';

enum PosReceiptRegistrationState { notAttempted, pending, confirmed, failed }

final Map<String, PosReceiptRegistrationState> _receiptRegistrationStates =
    <String, PosReceiptRegistrationState>{};

PosReceiptRegistrationState receiptRegistrationStateFor(
  String businessId,
  String receiptId,
) {
  return _receiptRegistrationStates['$businessId:$receiptId'] ??
      PosReceiptRegistrationState.notAttempted;
}

Future<void> _registerPosReceiptPassport(
  BusinessModel biz,
  PosReceiptModel receipt,
) async {
  final key = '${biz.id}:${receipt.id}';
  final current = _receiptRegistrationStates[key];
  if (current == PosReceiptRegistrationState.pending ||
      current == PosReceiptRegistrationState.confirmed) {
    return;
  }
  _receiptRegistrationStates[key] = PosReceiptRegistrationState.pending;
  try {
    final res = await http
        .post(
          Uri.parse(
            'https://tmg-render-backend.onrender.com/api/pos/receipts/register',
          ),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'receiptId': receipt.id,
            'receiptNumber': receipt.receiptNumber,
            'businessId': biz.id,
            'businessName': biz.businessName,
            'branchName': receipt.branchName,
            'cashierName': receipt.cashierName,
            'customerName': receipt.customerName,
            'currencyCode': receipt.currencyCode.isEmpty
                ? biz.currencyCode
                : receipt.currencyCode,
            'subtotal': receipt.subtotalUGX,
            'discount': receipt.discountUGX,
            'taxAmount': receipt.taxAmount,
            'finalTotal': receipt.finalTotalUGX,
            'paymentMethod': receipt.paymentMethod.displayName,
            'status': receipt.status.name.toUpperCase(),
            'receiptSignature': receipt.receiptSignature ?? '',
            'createdAt': receipt.createdAt.toIso8601String(),
            'items': receipt.items.map((e) => e.toMap()).toList(),
          }),
        )
        .timeout(const Duration(seconds: 7));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      _receiptRegistrationStates[key] = PosReceiptRegistrationState.confirmed;
    } else {
      _receiptRegistrationStates[key] = PosReceiptRegistrationState.failed;
    }
  } catch (_) {
    _receiptRegistrationStates[key] = PosReceiptRegistrationState.failed;
  }
}

void showReceiptPreviewSheet(
  BuildContext context,
  TmgStore store,
  PosReceiptModel receipt,
) {
  _registerPosReceiptPassport(store.activeBusiness, receipt);
  final biz = store.activeBusiness;
  final isGlobal = store.isGlobalMarket;
  final fmt = NumberFormat('#,##0', 'en_US');
  final waDigits = ReceiptPrintService.normalizeUgandaWhatsAppDigits(
    receipt.customerPhone,
    currencyCode: biz.currencyCode,
  );
  CustomerModel? customer;
  for (final x in store.allCustomers) {
    if (x.id == receipt.customerId) customer = x;
  }
  var selectedLang = LanguagePrecedenceEngine.resolve(
    customerManualSelection: SupportedLanguage.tryParse(
      customer?.preferredLanguage,
    ),
    staffManualSelection: SupportedLanguage.tryParse(
      store.preferredLanguageCode,
    ),
    aiDetectedLanguage: LanguagePrecedenceEngine.detectFromText(
      receipt.customerName,
    ),
    businessDefaultLanguage: SupportedLanguage.tryParse(biz.defaultLanguage),
  );
  AdoptionTelemetryStore.recordLanguageUsage(language: selectedLang);
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'RECEIPT \u2022 ${receipt.receiptNumber}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            Text(
              '${receipt.businessName ?? biz.businessName} (${receipt.branchName}) \u2022 Cashier: ${receipt.cashierName}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: TmgColors.textPrimary,
              ),
            ),
            Text(
              'Customer: ${receipt.customerName}${receipt.maskedCustomerPhone.isNotEmpty ? " (${receipt.maskedCustomerPhone})" : ""} \u2022 ${DateFormat('dd MMM yyyy HH:mm').format(receipt.createdAt)}',
              style: const TextStyle(
                fontSize: 12,
                color: TmgColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Client language:',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
                for (final lang in SupportedLanguage.values)
                  ChoiceChip(
                    label: Text(lang.code.toUpperCase()),
                    selected: selectedLang == lang,
                    onSelected: (_) {
                      setSheetState(() => selectedLang = lang);
                      store.setCustomerPreferredLanguage(
                        receipt.customerId,
                        lang.code,
                      );
                    },
                  ),
              ],
            ),
            const Divider(),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: receipt.items.length,
                itemBuilder: (_, i) {
                  final line = receipt.items[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${line.quantity}x ${line.name} (@ ${fmt.format(line.unitPriceUGX)})',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        Text(
                          store.formatMoney(line.lineTotalUGX),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Subtotal:'),
                Text(store.formatMoney(receipt.subtotalUGX)),
              ],
            ),
            if (receipt.discountUGX > 0)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Discount (${receipt.discountLabel ?? "Promo"}):',
                    style: const TextStyle(color: TmgColors.warning),
                  ),
                  Text(
                    '-${store.formatMoney(receipt.discountUGX)}',
                    style: const TextStyle(color: TmgColors.warning),
                  ),
                ],
              ),
            if (receipt.taxAmount > 0)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Tax / VAT (${receipt.taxRatePercent.toStringAsFixed(1)}%${receipt.taxInclusive ? " incl." : ""}):',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(
                    store.formatMoney(receipt.taxAmount),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'FINAL TOTAL:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                Text(
                  store.formatMoney(receipt.finalTotalUGX),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: TmgColors.statusGreen,
                  ),
                ),
              ],
            ),
            if (receipt.paymentTenders.isNotEmpty) ...[
              const SizedBox(height: 4),
              ...receipt.paymentTenders.map(
                (t) => Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Paid via ${t.method.displayNameFor(isGlobal: isGlobal)}:',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      store.formatMoney(t.amount),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  backgroundColor: receipt.isCreditSale
                      ? TmgColors.warningSurface
                      : TmgColors.activeSurface,
                  label: Text(
                    'Payment: ${receipt.paymentMethod.displayNameFor(isGlobal: isGlobal)}${receipt.isCreditSale ? " (BALANCE DUE)" : " (PAID)"}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (receipt.receiptSignature != null &&
                    receipt.receiptSignature!.isNotEmpty)
                  Chip(
                    backgroundColor: TmgColors.bgLight,
                    label: Text(
                      'Sig: ${receipt.receiptSignature}',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                ActionChip(
                  avatar: const Icon(
                    Icons.qr_code_2,
                    size: 16,
                    color: Color(0xFF0F766E),
                  ),
                  label: const Text(
                    'QR Product Passport',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => launchUrl(
                    Uri.parse(receipt.qrPassportUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: TmgColors.onBrand,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: () {
                      CustomerDeliveryIntelligenceEngine.recordOutboundDelivery(
                        businessId: biz.id,
                        branchId: receipt.branchId,
                        customerId: receipt.customerId ?? 'GUEST',
                        recipient: receipt.customerName,
                        channel: 'PDF',
                        templateUsed: 'RECEIPT',
                        actorRole: store.currentUserRole ?? 'WORKER',
                        actorName: receipt.cashierName,
                        customAuditEvent: 'CUSTOMER_RECEIPT_PRINTED',
                      );
                      ReceiptPrintService.printReceiptPdf(
                        business: biz,
                        receipt: receipt,
                        isGlobal: isGlobal,
                        language: selectedLang,
                      );
                    },
                    icon: const Icon(Icons.print, size: 20),
                    label: const Text('Print PDF'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.statusGreen,
                      foregroundColor: TmgColors.onBrand,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: () {
                      CustomerDeliveryIntelligenceEngine.recordOutboundDelivery(
                        businessId: biz.id,
                        branchId: receipt.branchId,
                        customerId: receipt.customerId ?? 'GUEST',
                        recipient: receipt.customerName,
                        channel: 'PDF',
                        templateUsed: 'RECEIPT',
                        actorRole: store.currentUserRole ?? 'WORKER',
                        actorName: receipt.cashierName,
                        customAuditEvent: 'CUSTOMER_RECEIPT_SHARED',
                      );
                      ReceiptPrintService.shareReceiptPdf(
                        business: biz,
                        receipt: receipt,
                        isGlobal: isGlobal,
                        language: selectedLang,
                      );
                    },
                    icon: const Icon(Icons.picture_as_pdf, size: 20),
                    label: const Text('Share PDF'),
                  ),
                ),
              ],
            ),
            if (waDigits != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF15803D),
                    side: const BorderSide(color: Color(0xFF16A34A)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () {
                    final text =
                        ReceiptPrintService.buildLocalizedWhatsAppReceiptText(
                          business: biz,
                          receipt: receipt,
                          language: selectedLang,
                          isGlobal: isGlobal,
                        );
                    CustomerDeliveryIntelligenceEngine.recordOutboundDelivery(
                      businessId: biz.id,
                      branchId: receipt.branchId,
                      customerId: receipt.customerId ?? 'GUEST',
                      recipient: '+$waDigits',
                      channel: 'WHATSAPP',
                      templateUsed: 'RECEIPT',
                      actorRole: store.currentUserRole ?? 'WORKER',
                      actorName: receipt.cashierName,
                    );
                    final uri = Uri.https('wa.me', '/$waDigits', {
                      'text': text,
                    });
                    launchUrl(
                      uri,
                      mode: kIsWeb
                          ? LaunchMode.platformDefault
                          : LaunchMode.externalApplication,
                      webOnlyWindowName: '_blank',
                    );
                  },
                  icon: const Icon(Icons.chat, size: 16),
                  label: Text(
                    'Send Direct WhatsApp to ${receipt.customerPhone}',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
