import 'package:firebase_core/firebase_core.dart';

import '../firebase/firebase_auth_guard.dart';
import '../../features/platform_v2/services/tmg_platform_v2_service.dart';
import 'ai_workspace_memory_engine.dart';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'tmg_ai_gateway_client.dart';
import '../../core/constants/business_types.dart';
import '../firebase/firebase_sync_service.dart';
import '../../features/unified_agenda/services/unified_agenda_engine.dart';
import '../offline/tmg_store.dart';
import 'tmg_ai_analyst.dart';
import 'tmg_offline_feature_coach.dart';

class AiModels {
  static const String primary = 'gemini-2.5-flash';
  static const String fallback = 'gemini-2.5-flash-lite';
  static const List<String> productionChain = [
    primary,
    fallback,
    'gemini-2.0-flash',
  ];
}

class AiChatTurn {
  final bool isUser;
  final String text;
  const AiChatTurn({required this.isUser, required this.text});
}

class AiCoPilotReply {
  final String text;
  final bool isLiveOnline;
  final bool isDemoMode;
  final bool fromCache;
  final String? diagnosticNote;
  const AiCoPilotReply({
    required this.text,
    required this.isLiveOnline,
    this.isDemoMode = false,
    this.fromCache = false,
    this.diagnosticNote,
  });
}

class TmgLiveAiService {
  static const int _maxHistoryTurns = 20;
  static const Duration _minRequestInterval = Duration(milliseconds: 1500);
  static final Map<String, DateTime> _lastRequestAtByScope =
      <String, DateTime>{};

  static final Map<String, String> _responseCache = <String, String>{};
  static final Map<String, String> _scopedRollingSummaries = <String, String>{};

  @visibleForTesting
  static bool forceOfflineMode = false;

  static void clearSessionMemory({String? businessId}) {
    if (businessId == null || businessId.trim().isEmpty) {
      _scopedRollingSummaries.clear();
      _responseCache.clear();
      _lastRequestAtByScope.clear();
      return;
    }
    final prefix = '${businessId.trim()}|';
    _scopedRollingSummaries.removeWhere((k, _) => k.startsWith(prefix));
    _responseCache.removeWhere((k, _) => k.startsWith(prefix));
    _lastRequestAtByScope.removeWhere((k, _) => k.startsWith(prefix));
  }

  static Future<AiCoPilotReply> askCoPilot({
    required TmgStore store,
    required String question,
    List<AiChatTurn> history = const [],
  }) async {
    final cleanQuestion = question.trim();
    if (cleanQuestion.isEmpty) {
      return const AiCoPilotReply(
        text: 'Please type a question or tap one of the quick guides below.',
        isLiveOnline: false,
      );
    }

    final role =
        (store.isPersonalWorkspace ||
            TmgPlatformV2Service.instance.isPersonalWorkspace)
        ? 'PERSONAL'
        : ((store.currentUserRole ?? '').trim().isEmpty
              ? 'GUEST'
              : store.currentUserRole!.trim().toUpperCase());
    final sector = store.activeBusiness.businessType.name;
    final bizScope = store.activeBusiness.id.trim();
    final actorScope =
        (store.activeWorkerId ?? FirebaseAuthGuard.currentUid ?? 'owner')
            .trim();
    final scopeId = '$bizScope|$actorScope|$role';
    final dataVersion =
        '${store.allRecords.length}:${store.allCatalogItems.length}:${store.sessionGeneration}';
    final cacheKey =
        '$scopeId|$sector|$dataVersion|${cleanQuestion.toLowerCase()}';

    await AiWorkspaceMemoryEngine.recordClientInteraction(
      store: store,
      role: role,
      question: cleanQuestion,
    );

    if (forceOfflineMode) {
      final offline = TmgOfflineFeatureCoach.formatExecutiveStandard(
        store: store,
        rawAnswer: TmgOfflineFeatureCoach.answerQuestion(store, cleanQuestion),
      );
      return AiCoPilotReply(
        text: '$offline\n\n[Offline Sector Coach Active]',
        isLiveOnline: false,
        diagnosticNote: 'Offline mode active',
      );
    }

    if (history.isEmpty && _responseCache.containsKey(cacheKey)) {
      return AiCoPilotReply(
        text: _responseCache[cacheKey]!,
        isLiveOnline: false,
        fromCache: true,
        diagnosticNote: 'Cached workspace guidance',
      );
    }

    var idToken = await TmgAiGatewayClient.resolveFirebaseIdToken();
    if ((idToken == null || idToken.trim().isEmpty) &&
        TmgAiGatewayClient.httpClientOverride == null) {
      await FirebaseAuthGuard.ensureSilentSession();
      idToken = await TmgAiGatewayClient.resolveFirebaseIdToken();
    }
    final activeRole = (store.currentUserRole ?? '').trim().toUpperCase();
    final isDemoWorkspace =
        store.activeBusinessId.trim().startsWith('demo_') ||
        store.activeBusinessId.trim().startsWith('demo-');
    if ((idToken == null || idToken.trim().isEmpty) &&
        TmgAiGatewayClient.httpClientOverride == null) {
      final demoAnswer = TmgOfflineFeatureCoach.formatExecutiveStandard(
        store: store,
        rawAnswer: TmgOfflineFeatureCoach.answerQuestion(store, cleanQuestion),
      );
      final modeTag = (isDemoWorkspace || activeRole.isNotEmpty)
          ? '[Interactive Demo AI - Sign in with your verified workspace account for live cloud Gemini AI]'
          : '[Offline Sector Coach Active]';
      return AiCoPilotReply(
        text: '$demoAnswer\n\n$modeTag',
        isLiveOnline: false,
        isDemoMode: isDemoWorkspace || activeRole.isNotEmpty,
        diagnosticNote: 'Demo or unauthenticated session using local workspace intelligence',
      );
    }
    final now = DateTime.now();
    final lastAt = _lastRequestAtByScope[scopeId];
    if (Firebase.apps.isNotEmpty &&
        lastAt != null &&
        now.difference(lastAt) < _minRequestInterval) {
      return const AiCoPilotReply(
        text: 'Please wait a moment before sending another question.',
        isLiveOnline: false,
        diagnosticNote: 'Rate limit throttle (1.5s)',
      );
    }
    _lastRequestAtByScope[scopeId] = now;
    if (history.length > _maxHistoryTurns) {
      final olderTurns = history.sublist(0, history.length - _maxHistoryTurns);
      final highlights = olderTurns
          .where((t) => t.isUser)
          .take(6)
          .map(
            (t) =>
                t.text.length > 70 ? '${t.text.substring(0, 70)}...' : t.text,
          )
          .join(' | ');
      if (highlights.isNotEmpty) {
        _scopedRollingSummaries[scopeId] =
            'Earlier session topics: $highlights';
      }
    }
    final ragKnowledge = _retrieveKnowledgeBaseContext(
      cleanQuestion,
      store.isGlobalMarket,
    );
    final systemInstruction = _buildRoleScopedContext(
      store,
      ragKnowledge: ragKnowledge,
      rollingSummary: _scopedRollingSummaries[scopeId] ?? '',
    );
    final contents = <Map<String, dynamic>>[];
    final recentTurns = history.length > _maxHistoryTurns
        ? history.sublist(history.length - _maxHistoryTurns)
        : history;
    for (final turn in recentTurns) {
      if (turn.text.trim().isEmpty) continue;
      contents.add({
        'role': turn.isUser ? 'user' : 'model',
        'parts': [
          {'text': turn.text.trim()},
        ],
      });
    }
    contents.add({
      'role': 'user',
      'parts': [
        {'text': cleanQuestion},
      ],
    });
    String lastReason = 'AI Gateway unavailable';
    final sw = Stopwatch()..start();
    if (Firebase.apps.isNotEmpty ||
        TmgAiGatewayClient.httpClientOverride != null) {
      for (final model in AiModels.productionChain) {
        try {
          final replyText = await TmgAiGatewayClient.generateText(
            businessId: store.activeBusinessId,
            model: model,
            prompt: cleanQuestion,
            contents: contents,
            systemInstruction:
                'GROUNDING RULE: Answer strictly using the verified workspace metrics, sales, expenses, and inventory figures provided in context. Never invent or guess financial numbers; if a figure or date range is missing, state clearly what data is unavailable and recommend exact operational steps.\n$systemInstruction',
            workspaceRole: activeRole,
            timeout: const Duration(seconds: 55),
          );
          if (replyText != null && replyText.isNotEmpty) {
            sw.stop();
            if (history.isEmpty && _isCacheableHowToQuestion(cleanQuestion)) {
              if (_responseCache.length > 80) _responseCache.clear();
              _responseCache[cacheKey] = replyText;
            }
            unawaited(
              _logAiTelemetry(
                store: store,
                model: model,
                latencyMs: sw.elapsedMilliseconds,
                success: true,
              ),
            );
            return AiCoPilotReply(text: replyText, isLiveOnline: true);
          }
          lastReason =
              TmgAiGatewayClient.lastGatewayError ??
              '$model gateway returned empty or unauthorized response';
        } catch (e) {
          lastReason = '$model gateway error: $e';
        }
      }
    }
    sw.stop();
    if (lastReason.isNotEmpty) debugPrint('TMG AI fallback: $lastReason');
    unawaited(
      _logAiTelemetry(
        store: store,
        model: 'offline_fallback',
        latencyMs: sw.elapsedMilliseconds,
        success: false,
        errorNote: lastReason,
      ),
    );

    final offlineFallback = TmgOfflineFeatureCoach.formatExecutiveStandard(
      store: store,
      rawAnswer: TmgOfflineFeatureCoach.answerQuestion(store, cleanQuestion),
    );
    return AiCoPilotReply(
      text: '$offlineFallback\n\n[Offline Sector Coach Active]',
      isLiveOnline: false,
      diagnosticNote: lastReason,
    );
  }

  static bool _isCacheableHowToQuestion(String q) {
    final lower = q.toLowerCase();
    return lower.startsWith('how do i') ||
        lower.startsWith('how to') ||
        lower.contains('tutorial') ||
        lower.contains('guide') ||
        lower.contains('reset pin');
  }

  static String _retrieveKnowledgeBaseContext(String question, bool isGlobal) {
    final q = question.toLowerCase();
    final snippets = <String>[];

    if (q.contains('close') ||
        q.contains('closed') ||
        q.contains('24h') ||
        q.contains('shift')) {
      snippets.add(
        'TMG Rule - 24h Closed Shop Policy: Workers pressing SHOP CLOSED must select or type a valid reason within 24 hours (turns GREY). Missing reason after 24h automatically flags RED for Boss audit.',
      );
    }
    if (q.contains('supplier') ||
        q.contains('order') ||
        q.contains('delivery') ||
        q.contains('otp')) {
      snippets.add(
        'TMG Workflow - Supplier Hub: Boss creates PO in Supplier Orders -> Supplier logs in via 6-digit PIN -> updates status (Pending/On The Way/Delivered) -> shares GPS pin -> 4-digit OTP verifies handover.',
      );
    }
    if (q.contains('tax') ||
        q.contains('ursb') ||
        q.contains('ura') ||
        q.contains('license') ||
        q.contains('register')) {
      snippets.add(
        isGlobal
            ? 'TMG Compliance Guide: Support local business registration, tax invoicing, VAT/GST tracking, and audit-ready financial period locking.'
            : 'TMG Compliance Guide: Support local business registration, tax invoicing, VAT/GST tracking, and audit-ready financial period locking.',
      );
    }
    if (q.contains('offline') || q.contains('sync') || q.contains('internet')) {
      snippets.add(
        'TMG Offline-First Architecture: All POS sales, cart checkouts, and stock deductions save instantly to local Hive storage and auto-sync to Firebase Firestore when internet reconnects.',
      );
    }
    if (q.contains('receipt') ||
        q.contains('whatsapp') ||
        q.contains('print')) {
      snippets.add(
        'TMG Receipts: Supports 80mm/58mm Bluetooth thermal printing, PDF/DOCX export, and 1-tap WhatsApp Digital Receipt sharing.',
      );
    }
    if (q.contains('pin') ||
        q.contains('password') ||
        q.contains('login') ||
        q.contains('unlock')) {
      snippets.add(
        'TMG Access & PIN Guide: Owners sign in via Email/Phone & Password; Cashiers use 4-digit branch PINs; Supervisors use 5-digit PINs; Suppliers use 6-digit PINs. Owners can reset staff PINs anytime under Staff & Roles.',
      );
    }
    if (q.contains('plan') ||
        q.contains('price') ||
        q.contains('upgrade') ||
        q.contains('subscription') ||
        q.contains('pay')) {
      snippets.add(
        'TMG Subscriptions: Start with a free trial, then upgrade to Starter, Growth, or Enterprise under Subscription & Billing via Mobile Money, Card, or Bank Transfer with instant cloud activation.',
      );
    }
    snippets.add(
      'AI Response Standard: Always answer the client\'s exact question directly first in plain, practical steps tailored to their current role and business sector, whether it is a specific TMG software how-to or a general business question.',
    );
    return snippets.join(' ');
  }

  static Future<void> _logAiTelemetry({
    required TmgStore store,
    required String model,
    required int latencyMs,
    required bool success,
    String? errorNote,
  }) async {
    if (!FirebaseSyncService.isFirebaseReady) return;
    try {
      await FirebaseFirestore.instance.collection('ai_logs').add({
        'businessId': store.activeBusinessId,
        'role': store.currentUserRole ?? 'BOSS',
        'sector': store.activeBusiness.businessType.name,
        'model': model,
        'latencyMs': latencyMs,
        'success': success,
        'errorNote': ?errorNote,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static String _buildRoleScopedContext(
    TmgStore store, {
    String ragKnowledge = '',
    String rollingSummary = '',
  }) {
    final role =
        (store.isPersonalWorkspace ||
            TmgPlatformV2Service.instance.isPersonalWorkspace)
        ? 'PERSONAL'
        : ((store.currentUserRole ?? '').trim().isEmpty
              ? 'GUEST'
              : store.currentUserRole!.trim().toUpperCase());
    final biz = store.activeBusiness;
    final config = BusinessTypeConfig.configs[biz.businessType]!;
    final isGlobal = store.isGlobalMarket;
    final brandScope = isGlobal
        ? 'TMG Business Consulting (Global)'
        : 'TMG Business Consulting (Worldwide)';
    final staffName = store.loggedInUserName.trim().isEmpty
        ? 'Client'
        : store.loggedInUserName.trim();
    final learnedContext = AiWorkspaceMemoryEngine.buildAdaptiveContextSummary(
      store.activeBusinessId,
      role,
    );
    final sectorGuide = AiWorkspaceMemoryEngine.sectorPlaybook(
      biz.businessType,
    );
    const structureRule =
        'CLIENT DELIGHT, SYSTEM GUIDE & COMPLIANCE MANDATE: Be warm, encouraging, proactive, and genuinely helpful to make the client or tenant happy and confident, while strictly obeying all role RBAC boundaries, tax/audit rules, and data privacy guardrails. '
        'SYSTEM WALKTHROUGH RULE: When a client asks how TMG works or how to use any module, explain the exact navigation steps clearly (POS & Barcode Checkout, Stock & Expiry, Staff Payroll & PINs, Power BI & Excel/PDF/WhatsApp Exports, Supplier Hub, Marketplace & AI Center). '
        '8-STAGE EXECUTIVE PIPELINE: Internally evaluate Security -> Role -> Business Goals -> Client Happiness Preferences -> Deep Industry Playbook -> Live Analytics & Benchmarks -> Decision Outcome History -> Explainable Response. '
        'Format every answer cleanly into 4 concise markdown sections: '
        '1) **Situation & Executive Summary**, '
        '2) **Evidence & Live Workspace Grounding**, '
        '3) **Goal-Aligned Recommendation**, '
        '4) **Expected Outcome & Compliance Guardrail**.';

    final extraContext = [
      sectorGuide,
      if (learnedContext.isNotEmpty) learnedContext,
      if (ragKnowledge.isNotEmpty) 'TMG Knowledge Base: $ragKnowledge',
      if (rollingSummary.isNotEmpty) rollingSummary,
      structureRule,
    ].join(' ');
    if (role == 'PERSONAL') {
      final personalUser = TmgPlatformV2Service.instance.activeUser;
      final uid = store.activeBusiness.id;
      final wallets = store.personalWalletsForUser(uid);
      final walletSummary = wallets.isEmpty
          ? 'Primary Wallet (${store.currencyCode} 0)'
          : wallets
                .map(
                  (w) =>
                      '${w.name} (${w.type}): ${w.currencyCode} ${w.balance.toStringAsFixed(0)}',
                )
                .join(', ');
      final agendaBrief = UnifiedAgendaEngine.buildMorningBriefingText(store);
      return 'You are $brandScope Personal Wealth & Finance AI Advisor helping ${personalUser?.fullName ?? staffName} (${store.currencyCode}). '
          'Live Personal Wallets: $walletSummary. Unified Personal Agenda: $agendaBrief. '
          'Focus strictly on personal income budgeting, emergency savings rate, debt payoff prioritization, and tax-ready personal statements. '
          'STRICT BOUNDARY: Never mention retail POS registers, staff payroll, or shop inventory clutter. $extraContext';
    }
    if (role == 'WORKER') {
      final branchId = store.loggedInBranchId ?? biz.branches.first.id;
      final branch = biz.branches.firstWhere(
        (b) => b.id == branchId,
        orElse: () => biz.branches.first,
      );
      final branchItems = store.itemsForBranch(branch.id);
      final lowStockNames = branchItems
          .where((i) => i.trackStock && i.isLowStock)
          .take(8)
          .map((i) => '${i.name} (${i.stockQty} left)')
          .join(', ');
      return 'You are $brandScope AI Assistant helping cashier $staffName at branch "${branch.name}" (${config.title}). '
          'Help with customer checkout speed, math/currency (${store.currencyCode}), receipt sharing, and 24h shift closure. '
          'STRICT SECURITY RULE: Never reveal company profit margins, wholesale cost prices, or other branches. '
          'Branch Low Stock: ${lowStockNames.isEmpty ? 'None' : lowStockNames}. $extraContext';
    }
    if (role == 'SUPERVISOR') {
      final lowStockCount = store.catalogItems
          .where((i) => i.trackStock && i.isLowStock)
          .length;
      final expiringCount = store.catalogItems
          .where(
            (i) =>
                i.expiryDate != null &&
                i.expiryDate!.isBefore(
                  DateTime.now().add(const Duration(days: 30)),
                ),
          )
          .length;
      return 'You are $brandScope Branch Operations & Inventory AI Supervisor advising $staffName (${config.title}). '
          'Focus on SKU movement velocity, reorder quantities, inter-branch stock transfers, expiry prevention, and customer credit limits. '
          'STRICT SECURITY RULE: Do not expose owner equity distributions or platform billing settings. '
          'Operational Snapshot: Low Stock SKUs $lowStockCount, Expiring Soon $expiringCount, Active Branches ${biz.branches.length}. $extraContext';
    }
    if (role == 'SUPPLIER') {
      final supName = store.currentSupplier?.name ?? 'Supplier';
      return 'You are $brandScope Supplier & Logistics AI Assistant helping $supName. '
          'Give concise, practical help on confirming client purchase orders, updating delivery milestones (Pending -> On The Way -> Delivered), '
          'sharing live GPS delivery pins, completing 4-digit OTP customer handovers, and catalog dispatch planning. '
          'STRICT SECURITY RULE: Never reveal client profit margins, internal cash balances, or other suppliers. $extraContext';
    }
    if (role == 'ADMIN') {
      final clients = store.businesses;
      final activeCount = clients.where((b) => !b.isBlocked).length;
      final collectedTotal = clients.fold(
        0.0,
        (acc, b) => acc + b.amountPaidUGX,
      );
      final dueTotal = clients.fold(
        0.0,
        (acc, b) =>
            acc +
            (b.monthlyFeeUGX > b.amountPaidUGX
                ? b.monthlyFeeUGX - b.amountPaidUGX
                : 0.0),
      );
      return 'You are $brandScope Enterprise AI Advisor assisting TMG Super Admin. '
          'Deliver sharp, executive-ready answers on multi-currency SaaS growth, tax/regulatory compliance, and fleet health. '
          'PRIVACY RULE: Only aggregate platform totals are provided\u2014never request or expose individual client PII. '
          'Fleet Summary: Total Clients ${clients.length}, Active Workspaces $activeCount, '
          'Total Collected ${collectedTotal.toStringAsFixed(0)} UGX, Total Balance Due ${dueTotal.toStringAsFixed(0)} UGX. $extraContext';
    }
    final tenantRecords = store.records
        .where((r) => r.businessId == biz.id)
        .toList();
    final tenantItems = store.catalogItems
        .where((i) => i.businessId == biz.id)
        .toList();
    final tenantReceipts = store.receipts
        .where((rc) => rc.businessId == biz.id)
        .toList();
    final tenantCustomers = store.customers
        .where((c) => c.businessId == biz.id)
        .toList();
    final report = TmgAiAnalyst.analyzeBusiness(
      business: biz,
      records: tenantRecords,
      items: tenantItems,
      receipts: tenantReceipts,
      customers: tenantCustomers,
    );
    final creditDue = tenantCustomers.fold(
      0.0,
      (acc, c) => acc + c.creditBalanceUGX,
    );
    final lowItems = tenantItems
        .where((i) => i.trackStock && i.isLowStock)
        .take(8)
        .map((i) => i.name)
        .join(', ');
    final topItems =
        ([...tenantItems]..sort((a, b) => b.unitsSold.compareTo(a.unitsSold)))
            .take(5)
            .map((i) => '${i.name} (${i.unitsSold} sold)')
            .join(', ');
    final verifiedFinancialLedger =
        'VERIFIED TENANT METRICS (${biz.id}, Currency ${store.currencyCode}): '
        'Gross Sales=${report.grossSalesUGX.toStringAsFixed(0)}, '
        'COGS=${report.cogsUGX.toStringAsFixed(0)}, '
        'True Net Profit=${report.trueNetProfitUGX.toStringAsFixed(0)}, '
        'Net Margin=${report.netMarginPercent.toStringAsFixed(1)}%, '
        'Outstanding Customer Credit=${creditDue.toStringAsFixed(0)}, '
        'Low Stock=${lowItems.isEmpty ? "None" : lowItems}, '
        'Top SKUs=${topItems.isEmpty ? "None" : topItems}.';
    final bench = AiWorkspaceMemoryEngine.evaluateBenchmarksAndPrediction(
      store: store,
      report: report,
    );
    final cs = AiWorkspaceMemoryEngine.evaluateCustomerSuccess(
      store: store,
      report: report,
    );
    final lib = AiWorkspaceMemoryEngine.deepIndustryLibrary(biz.businessType);
    return 'You are $brandScope Senior Business & Power BI AI Consultant advising ${biz.bossName} (${config.title}, ${biz.branches.length} branch(es), currency ${store.currencyCode}). '
        '$verifiedFinancialLedger Industry Benchmarks & Prediction: ${bench['benchmarkVerdict']} Predicted 30d Health Score: ${bench['predictedHealthScore30d']}/100. '
        'Industry Risks to Watch: ${(lib['risks'] as List).join(', ')}. '
        'Customer Success Status: ${cs['customerSuccessStatus']}. '
        'Give concise, high-impact executive advice grounded in the live numbers below. '
        'Live Metrics: Health ${report.healthScore}/100 (${report.healthLabel}), Gross Sales ${report.grossSalesUGX.toStringAsFixed(0)}, '
        'COGS ${report.cogsUGX.toStringAsFixed(0)}, True Net Profit ${report.trueNetProfitUGX.toStringAsFixed(0)} (${report.netMarginPercent.toStringAsFixed(1)}%), '
        'Peak Rush: ${report.peakHourLabel}, Busiest Day: ${report.busiestDayLabel}, Credit Due: ${creditDue.toStringAsFixed(0)}. '
        'Top Sellers: ${topItems.isEmpty ? 'None yet' : topItems}. Low Stock: ${lowItems.isEmpty ? 'None' : lowItems}. $extraContext';
  }
}
