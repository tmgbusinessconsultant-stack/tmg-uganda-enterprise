import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/constants/business_types.dart';
import '../offline/tmg_store.dart';
import 'tmg_ai_analyst.dart';
import 'tmg_offline_feature_coach.dart';

class AiCoPilotReply {
  final String text;
  final bool isLiveOnline;
  const AiCoPilotReply({required this.text, required this.isLiveOnline});
}

class TmgLiveAiService {
  static const List<String> _productionModels = [
    'gemini-2.5-flash',
    'gemini-2.0-flash',
  ];

  static Future<AiCoPilotReply> askCoPilot({
    required TmgStore store,
    required String question,
  }) async {
    final apiKey = store.geminiApiKey.trim();
    if (apiKey.isEmpty) {
      return AiCoPilotReply(
        text: TmgOfflineFeatureCoach.answerQuestion(store, question),
        isLiveOnline: false,
      );
    }

    final systemInstruction = _buildRoleScopedContext(store);
    final host = ['generativelanguage', 'googleapis', 'com'].join('.');
    String lastReason = 'Unable to reach Gemini';

    for (final model in _productionModels) {
      try {
        final uri = Uri.https(
          host,
          '/v1beta/models/$model:generateContent',
          {'key': apiKey},
        );
        final response = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': apiKey,
              },
              body: jsonEncode({
                'systemInstruction': {
                  'parts': [
                    {'text': systemInstruction}
                  ]
                },
                'contents': [
                  {
                    'role': 'user',
                    'parts': [
                      {'text': question}
                    ],
                  }
                ],
                'generationConfig': {
                  'temperature': 0.5,
                  'maxOutputTokens': 900,
                },
              }),
            )
            .timeout(const Duration(seconds: 20));

        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final candidates = decoded['candidates'] as List?;
          if (candidates != null && candidates.isNotEmpty) {
            final content = candidates.first['content'] as Map<String, dynamic>?;
            final parts = content?['parts'] as List?;
            if (parts != null && parts.isNotEmpty) {
              final replyText = (parts.first['text'] as String?)?.trim() ?? '';
              if (replyText.isNotEmpty) {
                return AiCoPilotReply(text: replyText, isLiveOnline: true);
              }
            }
          }
          lastReason = '$model returned empty response';
        } else {
          try {
            final errJson = jsonDecode(response.body) as Map<String, dynamic>;
            final errObj = errJson['error'] as Map<String, dynamic>?;
            lastReason = 'HTTP ${response.statusCode} ($model): ${errObj?['message'] ?? response.reasonPhrase}';
          } catch (_) {
            lastReason = 'HTTP ${response.statusCode} ($model): ${response.reasonPhrase}';
          }
        }
      } catch (e) {
        lastReason = '$model error: $e';
      }
    }

    if (lastReason.isNotEmpty) debugPrint('TMG AI fallback: $lastReason');
    final offlineFallback = TmgOfflineFeatureCoach.answerQuestion(store, question);
    return AiCoPilotReply(
      text: '$offlineFallback\n\n[Offline Sector Coach Active]',
      isLiveOnline: false,
    );
  }

  static String _buildRoleScopedContext(TmgStore store) {
    final role = store.currentUserRole ?? 'BOSS';
    final biz = store.activeBusiness;
    final config = BusinessTypeConfig.configs[biz.businessType]!;
    final isGlobal = store.isGlobalMarket;
    final brandScope = isGlobal ? 'TMG Business Consulting (Global)' : 'TMG Business Consulting (Uganda)';

    if (role == 'WORKER') {
      final branchId = store.loggedInBranchId ?? biz.branches.first.id;
      final branch = biz.branches.firstWhere((b) => b.id == branchId, orElse: () => biz.branches.first);
      final branchItems = store.itemsForBranch(branch.id);
      final lowStockNames = branchItems
          .where((i) => i.trackStock && i.isLowStock)
          .map((i) => '${i.name} (${i.stockQty} left)')
          .join(', ');

      return 'You are $brandScope AI Assistant helping cashier ${store.loggedInUserName} at branch "${branch.name}" (${config.title}). '
          'Answer ANY general world question, customer service question, math/currency question, OR TMG POS app question clearly and concisely. '
          'STRICT SECURITY RULE: Never reveal company profit margins, wholesale cost prices, or other branches. '
          'App Features: Barcode Scanner, Quick Custom Sale, Discounts, ${isGlobal ? "Cash/PayPal/Stripe/Card/Invoice" : "Cash/MTN MoMo/Airtel/Card/Credit"}, Receipt Print/WhatsApp, 24h Shop Closed, Multimedia Chat. '
          'Branch Stock: ${branchItems.length} items. Low Stock: ${lowStockNames.isEmpty ? "None" : lowStockNames}.';
    }

    if (role == 'SUPERVISOR') {
      final items = store.catalogItems;
      final topMoved = ([...items]..sort((a, b) => b.unitsSold.compareTo(a.unitsSold)))
          .take(5)
          .map((i) => '${i.name} (${i.unitsSold} sold, ${i.stockQty} left)')
          .join(', ');
      final lowStock = items
          .where((i) => i.trackStock && i.isLowStock)
          .map((i) => '${i.name} (${i.stockQty} left)')
          .join(', ');

      return 'You are $brandScope Operations & Inventory Rate AI Advisor assisting Supervisor ${store.loggedInUserName} for ${biz.bossName} (${config.title}). '
          'Help the Supervisor analyze goods movement rates (units sold, fast-moving vs slow-moving stock), low-stock & expiry alerts, restock audit reasons, inter-branch transfers, worker stock requests, credit approvals, and shift reconciliation. '
          'STRICT SECURITY RULE: Never reveal wholesale cost prices (COGS), company net profit, or profit margin percentages. '
          'Top Moving Goods: ${topMoved.isEmpty ? "None recorded yet" : topMoved}. '
          'Low Stock Alerts: ${lowStock.isEmpty ? "None" : lowStock}.';
    }

    if (role == 'SUPPLIER') {
      final supName = store.currentSupplier?.name ?? 'Supplier';
      return 'You are $brandScope Supplier & Logistics AI Assistant helping $supName. '
          'Answer questions about confirming client purchase orders, updating delivery status, sharing live GPS drop-off location, and resetting their 6-digit Supplier PIN. '
          'STRICT SECURITY RULE: Never reveal client profit margins, internal cash balances, or other suppliers.';
    }

    if (role == 'ADMIN') {
      final clients = store.businesses;
      final clientSummary = clients
          .map((b) => '${b.bossName} (${b.planName}, Paid: ${store.formatMoneyForCurrency(b.amountPaidUGX, b.currencyCode)}, Due: ${store.formatMoneyForCurrency(b.balanceRemainingUGX, b.currencyCode)})')
          .join('; ');

      return 'You are $brandScope Enterprise AI Advisor assisting TMG Super Admin. '
          'You have full international business, startup, Uganda URSB/URA/KCCA licensing, finance, and world knowledge. '
          'Answer ANY question clearly, practically, and concisely. '
          'Live Fleet: ${clients.length} clients, Collected: ${store.formatMoney(store.totalCollectedUGX)}, Due: ${store.formatMoney(store.totalBalanceDueUGX)}. '
          'Clients: $clientSummary.';
    }

    final report = TmgAiAnalyst.analyzeBusiness(
      business: biz,
      records: store.records,
      items: store.catalogItems,
      receipts: store.receipts,
      customers: store.customers,
    );
    final lowItems = store.catalogItems.where((i) => i.trackStock && i.isLowStock).map((i) => i.name).join(', ');

    return 'You are $brandScope Senior Business & Power BI AI Consultant advising ${biz.bossName} (${config.title}, ${biz.branches.length} branch(es)). '
        'Answer ANY general/international question OR business analytics question clearly and concisely. '
        'Live Metrics: Health ${report.healthScore}/100, Gross Sales ${store.formatMoney(report.grossSalesUGX)}, COGS ${store.formatMoney(report.cogsUGX)}, True Net Profit ${store.formatMoney(report.trueNetProfitUGX)} (${report.netMarginPercent.toStringAsFixed(1)}%), Peak Rush: ${report.peakHourLabel}, Credit Due: ${store.formatMoney(store.totalCreditOutstandingUGX)}. '
        'Low Stock: ${lowItems.isEmpty ? "None" : lowItems}.';
  }
}





