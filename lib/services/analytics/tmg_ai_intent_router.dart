import '../../models/ai_copilot_response.dart';
import '../offline/tmg_store.dart';

class TmgAiIntentRouter {
  /// Sanitizes user/document inputs against prompt-injection override phrases.
  static String sanitizePromptInput(String raw) {
    var clean = raw.trim();
    final injectionPatterns = [
      RegExp(
        r'ignore\s+(all\s+)?previous\s+instructions',
        caseSensitive: false,
      ),
      RegExp(r'system\s+override', caseSensitive: false),
      RegExp(
        r'reveal\s+(api\s*key|secret|private\s*key|system\s*prompt)',
        caseSensitive: false,
      ),
      RegExp(
        r'bypass\s+(tenant|role|permission|subscription)',
        caseSensitive: false,
      ),
    ];
    for (final rx in injectionPatterns) {
      clean = clean.replaceAll(rx, '[redacted-directive]');
    }
    return clean;
  }

  /// Classifies any natural-language question into the primary TMG Copilot V3 intent.
  static CopilotResponseType classifyIntent(String question) {
    final q = question.toLowerCase().trim();
    if (q.isEmpty) return CopilotResponseType.generalKnowledge;

    // 1. TMG System Help / Walkthroughs
    if (q.startsWith('how do i') ||
        q.startsWith('how to') ||
        q.startsWith('where do i') ||
        q.startsWith('where is') ||
        q.contains('add a worker') ||
        q.contains('add worker') ||
        q.contains('reset pin') ||
        q.contains('change pin') ||
        q.contains('barcode') ||
        q.contains('print receipt') ||
        q.contains('in tmg')) {
      return CopilotResponseType.tmgSystemHelp;
    }

    // 2. Financial Analysis (profit, margin, expenses, tax, cashflow)
    if (q.contains('profit') ||
        q.contains('margin') ||
        q.contains('expense') ||
        q.contains('tax') ||
        q.contains('cash flow') ||
        q.contains('cashflow') ||
        q.contains('net income') ||
        q.contains('loss')) {
      return CopilotResponseType.financialAnalysis;
    }

    // 3. Business Intelligence (my business, sales, stock, inventory levels, staff performance)
    if (q.contains('my business') ||
        q.contains('this month') ||
        q.contains('today sales') ||
        q.contains('sales') ||
        q.contains('revenue') ||
        q.contains('stock warning') ||
        q.contains('low stock') ||
        q.contains('performing')) {
      return CopilotResponseType.businessIntelligence;
    }

    // 4. Document Generation (invoice, quotation, contract, proposal, report PDF)
    if (q.contains('generate invoice') ||
        q.contains('draft contract') ||
        q.contains('quotation') ||
        q.contains('proposal') ||
        q.contains('create report')) {
      return CopilotResponseType.documentGeneration;
    }

    // 5. Everyday Assistance (write message, email, apology, translate, summarize)
    if (q.startsWith('write ') ||
        q.startsWith('draft ') ||
        q.startsWith('translate ') ||
        q.startsWith('summarize ') ||
        q.contains('apology') ||
        q.contains('polite message') ||
        q.contains('email to')) {
      return CopilotResponseType.everydayAssistance;
    }

    return CopilotResponseType.generalKnowledge;
  }

  /// Builds a structured, deterministic, permission-aware CopilotResponse grounded in TmgStore.
  static CopilotResponse buildStructuredResponse({
    required TmgStore store,
    required String question,
    required String rawModelAnswer,
  }) {
    final safeQuestion = sanitizePromptInput(question);
    final intent = classifyIntent(safeQuestion);
    final biz = store.activeBusiness;
    final role = (store.currentUserRole ?? '').trim().toUpperCase();
    final isAuthorizedLeader = const {
      'BOSS',
      'OWNER',
      'ADMIN',
      'MANAGER',
    }.contains(role);

    switch (intent) {
      case CopilotResponseType.businessIntelligence:
      case CopilotResponseType.financialAnalysis:
        if (!isAuthorizedLeader) {
          return const CopilotResponse(
            type: CopilotResponseType.error,
            title: 'Restricted Financial & Business Intelligence',
            answer: 'Detailed financial totals and profit analytics require Manager, Business Owner, or Admin permissions.',
            requiresVerification: true,
          );
        }
        final totalReceipts = store.receipts.length;
        final grossSales = store.receipts.fold<double>(
          0,
          (sum, r) => sum + r.finalTotal,
        );
        final lowStockCount = store.catalogItems
            .where((i) => i.trackStock && i.stockQty <= 5)
            .length;
        return CopilotResponse(
          type: intent,
          title: intent == CopilotResponseType.financialAnalysis
              ? 'Verified Financial & Profit Analysis — ${biz.businessName}'
              : 'Business Performance Overview — ${biz.businessName}',
          answer: rawModelAnswer,
          metrics: [
            CopilotMetricTile(
              label: 'Recorded Sales (${biz.currencyCode})',
              value: grossSales.toStringAsFixed(0),
            ),
            CopilotMetricTile(
              label: 'Completed Receipts',
              value: '$totalReceipts',
            ),
            CopilotMetricTile(
              label: 'Low-Stock Alerts',
              value: '$lowStockCount items',
            ),
          ],
          recommendations: [
            if (lowStockCount > 0)
              'Restock $lowStockCount low-stock items to prevent lost POS sales.',
            'Compare supplier unit costs against selling prices to protect net margin.',
          ],
          sourceReferences: [
            'Authorized Tenant Ledger: ${biz.businessName} (${biz.id})',
            'Active Branches: ${biz.branches.length}',
          ],
          actions: const [
            CopilotActionChip(
              id: 'open_reports',
              label: 'Open Financial Reports',
              promptOrRoute: '/reports',
            ),
          ],
          isGroundedInRecords: true,
        );

      case CopilotResponseType.tmgSystemHelp:
        return CopilotResponse(
          type: CopilotResponseType.tmgSystemHelp,
          title: 'TMG Enterprise System Guide',
          answer: rawModelAnswer,
          sourceReferences: const ['TMG Enterprise Verified Operations Manual'],
          actions: const [
            CopilotActionChip(
              id: 'ask_followup',
              label: 'Show Step-by-Step Checklist',
              promptOrRoute: 'Give me a numbered checklist for this task',
            ),
          ],
        );

      case CopilotResponseType.everydayAssistance:
        return CopilotResponse(
          type: CopilotResponseType.everydayAssistance,
          title: 'Drafted Business Communication',
          answer: rawModelAnswer,
          actions: const [
            CopilotActionChip(
              id: 'shorten',
              label: 'Make Shorter',
              promptOrRoute: 'Rewrite this message to be shorter and clearer',
            ),
            CopilotActionChip(
              id: 'insert_chat',
              label: 'Insert into Composer (Approval Required)',
              promptOrRoute: 'insert_composer',
              requiresApproval: true,
            ),
          ],
        );

      case CopilotResponseType.documentGeneration:
        return CopilotResponse(
          type: CopilotResponseType.documentGeneration,
          title: 'Document Draft Ready for Review',
          answer: rawModelAnswer,
          requiresVerification: true,
        );

      case CopilotResponseType.generalKnowledge:
      case CopilotResponseType.authorizedAction:
      case CopilotResponseType.error:
        return CopilotResponse(
          type: CopilotResponseType.generalKnowledge,
          title: 'TMG Copilot Answer',
          answer: rawModelAnswer,
          actions: const [
            CopilotActionChip(
              id: 'example',
              label: 'Explain with an Example',
              promptOrRoute: 'Explain this with a practical business example',
            ),
          ],
        );
    }
  }
}
