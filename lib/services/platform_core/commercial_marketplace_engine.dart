import '../../core/models/money_amount.dart';
import '../../core/utils/currency_service.dart';
import '../integrations/enterprise_api_integration_hub.dart';
import '../security/audit_log_service.dart';
import 'enterprise_blueprint_and_editions.dart';
import 'enterprise_tenant_health_and_routing.dart';

class TenantSubscriptionRecord {
  final String businessId;
  final String businessName;
  final EnterpriseEditionTier edition;
  final double monthlyFee;
  final String currencyCode;
  final DateTime nextRenewalUtc;
  final bool autoRenew;

  const TenantSubscriptionRecord({
    required this.businessId,
    required this.businessName,
    required this.edition,
    double? monthlyFee,
    double? monthlyFeeUsd,
    this.currencyCode = 'USD',
    required this.nextRenewalUtc,
    this.autoRenew = true,
  }) : monthlyFee = monthlyFee ?? monthlyFeeUsd ?? 0.0;

  double get monthlyFeeUsd => monthlyFee;
  MoneyAmount get monthlyFeeMoney =>
      MoneyAmount(amount: monthlyFee, currencyCode: currencyCode);
}

class SaasRevenueSummary {
  final int activeTenantsCount;
  final double mrr;
  final double arr;
  final String currencyCode;
  final int renewalsDueIn30Days;
  final int atRiskChurnTenants;
  final int upgradeCandidatesCount;

  const SaasRevenueSummary({
    required this.activeTenantsCount,
    double? mrr,
    double? mrrUsd,
    double? arr,
    double? arrUsd,
    this.currencyCode = 'USD',
    required this.renewalsDueIn30Days,
    required this.atRiskChurnTenants,
    required this.upgradeCandidatesCount,
  }) : mrr = mrr ?? mrrUsd ?? 0.0,
       arr = arr ?? arrUsd ?? 0.0;

  double get mrrUsd => mrr;
  double get arrUsd => arr;
  MoneyAmount get mrrMoney =>
      MoneyAmount(amount: mrr, currencyCode: currencyCode);
  MoneyAmount get arrMoney =>
      MoneyAmount(amount: arr, currencyCode: currencyCode);
}

class MarketplaceConnectorDefinition {
  final String connectorId;
  final String name;
  final String category; // PAYMENT_GATEWAY | ACCOUNTING_SYNC | MESSAGING
  final String regionFocus;
  final Set<ApiScope> requiredScopes;
  final Set<String> webhookEvents;

  const MarketplaceConnectorDefinition({
    required this.connectorId,
    required this.name,
    required this.category,
    required this.regionFocus,
    required this.requiredScopes,
    required this.webhookEvents,
  });
}

class ActivatedConnectorInstance {
  final String businessId;
  final String connectorId;
  final String connectorName;
  final String apiKeyId;
  final String webhookId;
  final DateTime activatedAtUtc;

  const ActivatedConnectorInstance({
    required this.businessId,
    required this.connectorId,
    required this.connectorName,
    required this.apiKeyId,
    required this.webhookId,
    required this.activatedAtUtc,
  });
}

/// v5.0.0: SaaS Revenue Intelligence (MRR/ARR) & Pre-Built Integration Marketplace
class CommercialMarketplaceEngine {
  static const List<MarketplaceConnectorDefinition> catalog = [
    MarketplaceConnectorDefinition(
      connectorId: 'PAYMOB_MENA',
      name: 'Paymob (Qatar & MENA Cards / Wallets)',
      category: 'PAYMENT_GATEWAY',
      regionFocus: 'Qatar, UAE, Saudi Arabia, Egypt (QAR/AED/SAR)',
      requiredScopes: {
        ApiScope.readPos,
        ApiScope.writePos,
        ApiScope.readAccounting,
      },
      webhookEvents: {'sale.completed', 'invoice.paid'},
    ),
    MarketplaceConnectorDefinition(
      connectorId: 'FLUTTERWAVE_AFRICA',
      name: 'Flutterwave (Uganda & East Africa Mobile Money)',
      category: 'PAYMENT_GATEWAY',
      regionFocus: 'Uganda, Kenya, Tanzania, Rwanda (UGX/KES/TZS)',
      requiredScopes: {
        ApiScope.readPos,
        ApiScope.writePos,
        ApiScope.readAccounting,
      },
      webhookEvents: {'sale.completed', 'invoice.paid'},
    ),
    MarketplaceConnectorDefinition(
      connectorId: 'STRIPE_GLOBAL',
      name: 'Stripe Enterprise Payments',
      category: 'PAYMENT_GATEWAY',
      regionFocus: 'Global Multi-Currency (USD/EUR/QAR)',
      requiredScopes: {ApiScope.readPos, ApiScope.readAccounting},
      webhookEvents: {'sale.completed', 'subscription.renewed'},
    ),
    MarketplaceConnectorDefinition(
      connectorId: 'QUICKBOOKS_ONLINE',
      name: 'QuickBooks Online GL Connector',
      category: 'ACCOUNTING_SYNC',
      regionFocus: 'Global SME & Mid-Market Accounting',
      requiredScopes: {ApiScope.readAccounting, ApiScope.readInventory},
      webhookEvents: {'gl.journal_posted', 'grn.received'},
    ),
    MarketplaceConnectorDefinition(
      connectorId: 'XERO_CLOUD',
      name: 'Xero Cloud Accounting Sync',
      category: 'ACCOUNTING_SYNC',
      regionFocus: 'Commonwealth, MENA & International Auditors',
      requiredScopes: {ApiScope.readAccounting},
      webhookEvents: {'gl.journal_posted'},
    ),
    MarketplaceConnectorDefinition(
      connectorId: 'WHATSAPP_BUSINESS_API',
      name: 'WhatsApp Business Cloud Notifications',
      category: 'MESSAGING',
      regionFocus: 'Doha & East Africa Digital Receipts & Approvals',
      requiredScopes: {ApiScope.readPos, ApiScope.readCrm},
      webhookEvents: {'sale.completed', 'approval.due', 'crm.deal_won'},
    ),
  ];

  static final Map<String, TenantSubscriptionRecord> _subscriptions =
      <String, TenantSubscriptionRecord>{};
  static final List<ActivatedConnectorInstance> _activatedConnectors =
      <ActivatedConnectorInstance>[];

  static double defaultMonthlyPriceUsd(EnterpriseEditionTier tier) {
    switch (tier) {
      case EnterpriseEditionTier.starter:
        return 49.0;
      case EnterpriseEditionTier.professional:
        return 149.0;
      case EnterpriseEditionTier.enterprise:
        return 399.0;
      case EnterpriseEditionTier.government:
        return 899.0;
    }
  }

  static void registerTenantSubscription({
    required String businessId,
    required String businessName,
    required EnterpriseEditionTier edition,
    double? customMonthlyUsd,
    DateTime? nextRenewalUtc,
  }) {
    final clean = businessId.trim();
    EnterpriseEditionCatalog.setEditionForBusiness(clean, edition);
    _subscriptions[clean] = TenantSubscriptionRecord(
      businessId: clean,
      businessName: businessName.trim(),
      edition: edition,
      monthlyFeeUsd: customMonthlyUsd ?? defaultMonthlyPriceUsd(edition),
      nextRenewalUtc:
          (nextRenewalUtc ??
                  DateTime.now().toUtc().add(const Duration(days: 30)))
              .toUtc(),
    );
  }

  static SaasRevenueSummary summarizeSaasRevenue({DateTime? nowOverride}) {
    final now = (nowOverride ?? DateTime.now()).toUtc();
    double mrr = 0.0;
    int renewals30d = 0;
    int atRisk = 0;
    int upgrades = 0;

    for (final sub in _subscriptions.values) {
      mrr += sub.monthlyFeeUsd;
      if (sub.nextRenewalUtc.difference(now).inDays <= 30) {
        renewals30d++;
      }
      final health = EnterpriseTenantHealthEngine.evaluate(sub.businessId);
      if (health.healthStatus == 'DORMANT' ||
          health.healthStatus == 'AT_RISK') {
        atRisk++;
      }
      if (sub.edition == EnterpriseEditionTier.starter ||
          sub.edition == EnterpriseEditionTier.professional) {
        upgrades++;
      }
    }

    return SaasRevenueSummary(
      activeTenantsCount: _subscriptions.length,
      mrrUsd: double.parse(mrr.toStringAsFixed(2)),
      arrUsd: double.parse((mrr * 12.0).toStringAsFixed(2)),
      renewalsDueIn30Days: renewals30d,
      atRiskChurnTenants: atRisk,
      upgradeCandidatesCount: upgrades,
    );
  }

  static List<ActivatedConnectorInstance> activeConnectorsForBusiness(
    String businessId,
  ) => _activatedConnectors
      .where((c) => c.businessId == businessId.trim())
      .toList();

  /// Provisions API key + HMAC webhook automatically for any marketplace connector.
  static Future<ActivatedConnectorInstance?> activateConnector({
    required String businessId,
    required String connectorId,
    required String activatedBy,
  }) async {
    MarketplaceConnectorDefinition? def;
    for (final item in catalog) {
      if (item.connectorId == connectorId.trim().toUpperCase()) {
        def = item;
        break;
      }
    }
    if (def == null) return null;

    final cleanBiz = businessId.trim();
    final (apiKey, _) = await EnterpriseApiIntegrationHub.issueApiKey(
      businessId: cleanBiz,
      label: 'Connector: ${def.name}',
      scopes: def.requiredScopes,
      issuedBy: activatedBy,
    );
    final webhook = await EnterpriseApiIntegrationHub.registerWebhook(
      businessId: cleanBiz,
      targetName: def.name,
      endpointUrl:
          'https://tmg-enterprise.app/${def.connectorId.toLowerCase()}',
      subscribedEvents: def.webhookEvents,
      registeredBy: activatedBy,
    );
    final instance = ActivatedConnectorInstance(
      businessId: cleanBiz,
      connectorId: def.connectorId,
      connectorName: def.name,
      apiKeyId: apiKey.keyId,
      webhookId: webhook.webhookId,
      activatedAtUtc: DateTime.now().toUtc(),
    );
    _activatedConnectors.insert(0, instance);
    await AuditLogService.record(
      businessId: cleanBiz,
      actorName: activatedBy,
      actorRole: 'BOSS',
      action: 'MARKETPLACE_CONNECTOR_ACTIVATED',
      details:
          'Activated ${def.name} (API Key: ${apiKey.keyId}, Webhook: ${webhook.webhookId})',
    );
    return instance;
  }

  static void resetForTesting() {
    _subscriptions.clear();
    _activatedConnectors.clear();
  }
}
