import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/governance/tenant_data_context.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/graph/business_graph_engine.dart';
import 'package:tmg_app/services/intelligence/ask_business_copilot.dart';

void main() {
  late TenantDataContext tenant;
  late BusinessKnowledgeGraph graph;

  setUp(() {
    tenant = TenantDataContext(
      businessId: 'biz_lusail_01',
      workspaceId: 'ws_lusail_01',
      countryCode: 'QA',
      currencyCode: 'QAR',
      actorRole: 'CEO',
      featureFlags: IntelligenceFeatureFlags.forPlan('Enterprise Plan'),
    );

    final biz = BusinessModel(
      id: 'biz_lusail_01',
      bossName: 'Tariq Al-Mansoori',
      businessName: 'Lusail Roasters',
      phone: '+97470454450',
      bossPin: '1234',
      businessType: BusinessType.restaurant,
      currencyCode: 'QAR',
      planName: 'Enterprise Plan',
      monthlyFeeUGX: 499.0,
      amountPaidUGX: 499.0,
      branches: [
        BranchModel(
          id: 'b_lusail',
          name: 'Lusail',
          openTime: '07:00',
          closeTime: '23:00',
          workers: [],
        ),
        BranchModel(
          id: 'b_doha',
          name: 'Doha',
          openTime: '07:00',
          closeTime: '23:00',
          workers: [],
        ),
      ],
    );

    final items = [
      CatalogItemModel(
        id: 'item_latte',
        branchId: 'b_lusail',
        name: 'Spanish Latte',
        category: 'Beverages',
        costPriceUGX: 8.0,
        sellingPriceUGX: 25.0,
        stockQty: 100,
        unitsSold: 40,
      ),
      CatalogItemModel(
        id: 'item_loss',
        branchId: 'b_doha',
        name: 'Promo Croissant',
        category: 'Bakery',
        costPriceUGX: 18.0,
        sellingPriceUGX: 12.0,
        stockQty: 50,
        unitsSold: 10,
      ),
    ];

    final receipts = <PosReceiptModel>[
      PosReceiptModel(
        id: 'rec_1',
        receiptNumber: 'INV-1001',
        businessId: 'biz_lusail_01',
        branchId: 'b_lusail',
        branchName: 'Lusail',
        cashierName: 'Amina',
        customerName: 'Corporate Client A',
        paymentMethod: PaymentMethod.bankCard,
        subtotalUGX: 250.0,
        finalTotalUGX: 250.0,
        currencyCode: 'QAR',
        createdAt: DateTime.now(),
        items: const [
          ReceiptLineItem(
            itemId: 'item_latte',
            name: 'Spanish Latte',
            category: 'Beverages',
            quantity: 10,
            unitPriceUGX: 25.0,
          ),
        ],
      ),
      PosReceiptModel(
        id: 'rec_2',
        receiptNumber: 'INV-1002',
        businessId: 'biz_lusail_01',
        branchId: 'b_doha',
        branchName: 'Doha',
        cashierName: 'Omar',
        customerName: 'Walk-in',
        paymentMethod: PaymentMethod.cash,
        subtotalUGX: 120.0,
        finalTotalUGX: 120.0,
        currencyCode: 'QAR',
        createdAt: DateTime.now(),
        items: const [
          ReceiptLineItem(
            itemId: 'item_loss',
            name: 'Promo Croissant',
            category: 'Bakery',
            quantity: 10,
            unitPriceUGX: 12.0,
          ),
        ],
      ),
    ];

    graph = BusinessGraphEngine.buildGraph(
      tenant: tenant,
      business: biz,
      internalRecords: const <DailyRecordModel>[],
      internalItems: items,
      internalReceipts: receipts,
    );
  });

  test('routes root-cause, forecast What-If, branch, product, tax, and executive summary intents', () {
    final rcAns = AskBusinessCopilot.ask(
      tenant: tenant,
      graph: graph,
      question: 'Why did our margin drop?',
    );
    expect(rcAns.intent, CopilotIntent.rootCauseDiagnostics);
    expect(rcAns.citations, isNotEmpty);

    final fcAns = AskBusinessCopilot.ask(
      tenant: tenant,
      graph: graph,
      question: 'What if we raise prices by 5%? Show forecast',
    );
    expect(fcAns.intent, CopilotIntent.forecastAndWhatIf);
    expect(fcAns.headline, contains('+5.0%'));

    final cutAns = AskBusinessCopilot.ask(
      tenant: tenant,
      graph: graph,
      question: 'Simulate if we cut expenses by 10%',
    );
    expect(cutAns.intent, CopilotIntent.forecastAndWhatIf);
    expect(cutAns.headline, contains('-10.0% opex'));

    final brAns = AskBusinessCopilot.ask(
      tenant: tenant,
      graph: graph,
      question: 'Compare branch revenue performance',
    );
    expect(brAns.intent, CopilotIntent.branchComparison);
    expect(brAns.headline, contains('Lusail'));

    final prodAns = AskBusinessCopilot.ask(
      tenant: tenant,
      graph: graph,
      question: 'Which product generates the most revenue?',
    );
    expect(prodAns.intent, CopilotIntent.productPerformance);
    expect(prodAns.headline, contains('Spanish Latte'));

    final taxAns = AskBusinessCopilot.ask(
      tenant: tenant,
      graph: graph,
      question: 'What is our VAT and tax exposure?',
    );
    expect(taxAns.intent, CopilotIntent.taxAndCompliance);
    expect(taxAns.headline, contains('QA'));

    final sumAns = AskBusinessCopilot.ask(
      tenant: tenant,
      graph: graph,
      question: 'Give me a general overview',
    );
    expect(sumAns.intent, CopilotIntent.executiveSummary);
    expect(sumAns.citations, hasLength(3));
  });

  test('rejects empty questions and blocks Starter Plan tenants', () {
    expect(
      () =>
          AskBusinessCopilot.ask(tenant: tenant, graph: graph, question: '   '),
      throwsArgumentError,
    );

    final starterTenant = TenantDataContext(
      businessId: 'biz_starter',
      workspaceId: 'ws_starter',
      countryCode: 'UG',
      currencyCode: 'UGX',
      featureFlags: IntelligenceFeatureFlags.forPlan('Starter Plan'),
    );
    expect(
      () => AskBusinessCopilot.ask(
        tenant: starterTenant,
        graph: graph,
        question: 'Why did margin drop?',
      ),
      throwsUnsupportedError,
    );
  });
}
