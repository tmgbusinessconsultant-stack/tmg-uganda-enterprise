import '../../core/constants/bos_architecture.dart';
import '../../core/constants/business_types.dart';
import '../../core/utils/currency_service.dart';
import '../customers/customer_service_hub_engine.dart';
import '../offline/tmg_store.dart';
import 'performance_inspector_engine.dart';

class ClosedLoopExecutionResult {
  final String verdictId;
  final BosModule targetPillar;
  final String actionTitle;
  final String documentTitle;
  final String documentBody;
  final int notificationsQueued;
  final String marketplaceIntent;

  const ClosedLoopExecutionResult({
    required this.verdictId,
    required this.targetPillar,
    required this.actionTitle,
    required this.documentTitle,
    required this.documentBody,
    required this.notificationsQueued,
    required this.marketplaceIntent,
  });
}

class ClosedLoopWorkflowEngine {
  static ClosedLoopExecutionResult executeVerdict(
    TmgStore store,
    InspectorVerdict verdict,
  ) {
    final biz = store.activeBusiness;
    final curr = biz.currencyCode;
    final cfg =
        BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;

    if (verdict.documentIntent == 'purchase_order') {
      final lowItems = store.allCatalogItems
          .where(
            (item) =>
                item.businessId == biz.id &&
                item.trackStock &&
                item.stockQty <= item.reorderLevel,
          )
          .toList();

      double totalPoCost = 0;
      final lines = <String>[];
      for (final item in lowItems) {
        final orderQty = (item.reorderLevel * 3).clamp(10, 500);
        final lineCost = orderQty * item.costPriceUGX;
        totalPoCost += lineCost;
        lines.add(
          '- ${item.name}: Current ${item.stockQty} -> Reorder $orderQty units (${CurrencyService.format(lineCost, curr)})',
        );
      }
      if (lines.isEmpty) {
        lines.add('- Standard replenishment order for ${cfg.title}');
      }

      final poNumber = 'PO-${DateTime.now().millisecondsSinceEpoch % 100000}';
      final docBody = [
        'PURCHASE ORDER: $poNumber',
        'Buyer: ${biz.bossName} (${cfg.title})',
        'Total Estimated Value: ${CurrencyService.format(totalPoCost, curr)}',
        '----------------------------------------',
        ...lines,
        '----------------------------------------',
        'Action: Ready to dispatch to verified TMG Marketplace supplier.',
      ].join('\n');

      store.queueNotificationOutbox(
        channel: 'WHATSAPP',
        recipient: biz.phone,
        title: 'Purchase Order $poNumber Drafted',
        body: docBody,
      );

      return ClosedLoopExecutionResult(
        verdictId: verdict.id,
        targetPillar: BosModule.marketplace,
        actionTitle: 'Purchase Order $poNumber Created & Queued',
        documentTitle: 'Supplier Purchase Order ($poNumber)',
        documentBody: docBody,
        notificationsQueued: 1,
        marketplaceIntent: verdict.marketplaceIntent,
      );
    }

    if (verdict.documentIntent == 'debt_statement') {
      final debtors =
          store.allCustomers
              .where((c) => c.businessId == biz.id && c.creditBalanceUGX > 0)
              .toList()
            ..sort((a, b) => b.creditBalanceUGX.compareTo(a.creditBalanceUGX));

      int queued = 0;
      double totalRecoveredTarget = 0;
      final statementLines = <String>[];

      for (final debtor in debtors) {
        totalRecoveredTarget += debtor.creditBalanceUGX;
        final msg = CustomerServiceHubEngine.composeMessage(
          store: store,
          customer: debtor,
          templateType: 'payment_reminder',
          channel: 'whatsapp',
        );
        store.queueNotificationOutbox(
          channel: 'WHATSAPP',
          recipient: debtor.phone.isNotEmpty ? debtor.phone : debtor.name,
          title: 'Payment Reminder: ${debtor.name}',
          body: msg.messageBody,
        );
        queued++;
        statementLines.add(
          '- ${debtor.name} (${debtor.phone}): ${CurrencyService.format(debtor.creditBalanceUGX, curr)} [Reminder Queued]',
        );
      }

      if (statementLines.isEmpty) {
        statementLines.add('- Zero overdue customer balances pending.');
      }

      final docBody = [
        'COLLECTION CAMPAIGN & ARREARS STATEMENT',
        'Business: ${biz.bossName} (${cfg.title})',
        'Total Target Recovery: ${CurrencyService.format(totalRecoveredTarget, curr)}',
        'Reminders Queued: $queued',
        '----------------------------------------',
        ...statementLines,
      ].join('\n');

      return ClosedLoopExecutionResult(
        verdictId: verdict.id,
        targetPillar: BosModule.customers,
        actionTitle: 'Collection Campaign Queued ($queued reminders)',
        documentTitle: 'Customer Arrears & Collection Statement',
        documentBody: docBody,
        notificationsQueued: queued,
        marketplaceIntent: verdict.marketplaceIntent,
      );
    }

    final briefBody = [
      'EXECUTIVE ACTION BRIEF: ${verdict.headline}',
      'Sector: ${cfg.title}',
      'Diagnosis: ${verdict.diagnosis}',
      'Recommended Action: ${verdict.recommendation}',
      'Financial Impact: ${verdict.financialImpactLabel}',
    ].join('\n');

    store.queueNotificationOutbox(
      channel: 'IN_APP',
      recipient: biz.phone,
      title: 'Inspector Action: ${verdict.headline}',
      body: briefBody,
    );

    return ClosedLoopExecutionResult(
      verdictId: verdict.id,
      targetPillar: BosModule.inspectorAi,
      actionTitle: 'Executive Action Brief Generated',
      documentTitle: verdict.documentActionLabel,
      documentBody: briefBody,
      notificationsQueued: 1,
      marketplaceIntent: verdict.marketplaceIntent,
    );
  }
}
