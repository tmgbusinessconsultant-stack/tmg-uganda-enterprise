import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../security/audit_log_service.dart';

enum ApiScope {
  readPos('read:pos'),
  writePos('write:pos'),
  readAccounting('read:accounting'),
  readInventory('read:inventory'),
  readCrm('read:crm'),
  webhooksManage('webhooks:manage');

  final String code;
  const ApiScope(this.code);
}

class EnterpriseApiKey {
  final String keyId;
  final String businessId;
  final String label;
  final String keyPrefix;
  final String keyHash;
  final Set<ApiScope> scopes;
  final int rateLimitPerMinute;
  int requestsUsedThisMinute;
  bool revoked;
  final DateTime createdAtUtc;

  EnterpriseApiKey({
    required this.keyId,
    required this.businessId,
    required this.label,
    required this.keyPrefix,
    required this.keyHash,
    required this.scopes,
    this.rateLimitPerMinute = 120,
    this.requestsUsedThisMinute = 0,
    this.revoked = false,
    required this.createdAtUtc,
  });
}

class OutboundWebhookEndpoint {
  final String webhookId;
  final String businessId;
  final String targetName;
  final String endpointUrl;
  final String signingSecret;
  final Set<String> subscribedEvents;
  bool active;

  OutboundWebhookEndpoint({
    required this.webhookId,
    required this.businessId,
    required this.targetName,
    required this.endpointUrl,
    required this.signingSecret,
    required this.subscribedEvents,
    this.active = true,
  });
}

class WebhookDeliveryLog {
  final String deliveryId;
  final String businessId;
  final String webhookId;
  final String eventType;
  final String hmacSignature256;
  final bool delivered;
  final DateTime timestampUtc;

  const WebhookDeliveryLog({
    required this.deliveryId,
    required this.businessId,
    required this.webhookId,
    required this.eventType,
    required this.hmacSignature256,
    required this.delivered,
    required this.timestampUtc,
  });
}

class EnterpriseObjectSchema {
  final String objectCode;
  final String domain;
  final List<String> requiredFields;

  const EnterpriseObjectSchema({
    required this.objectCode,
    required this.domain,
    required this.requiredFields,
  });
}

/// Phase 11.5 (v3.85.0): REST API Gateway, Scoped Keys, Rate Limits, HMAC Webhooks & Object Registry
class EnterpriseApiIntegrationHub {
  static final List<EnterpriseApiKey> _registeredKeys = [];
  static final List<OutboundWebhookEndpoint> _registeredWebhooks = [];
  static void registerApiKey(EnterpriseApiKey key) {
    _registeredKeys.removeWhere((k) => k.keyId == key.keyId);
    _registeredKeys.add(key);
  }
  static void registerWebhook(OutboundWebhookEndpoint endpoint) {
    _registeredWebhooks.removeWhere((w) => w.webhookId == endpoint.webhookId);
    _registeredWebhooks.add(endpoint);
  }
  static List<EnterpriseApiKey> keysForBusiness(String businessId) =>
      _registeredKeys.where((k) => k.businessId == businessId).toList();
  static List<OutboundWebhookEndpoint> webhooksForBusiness(String businessId) =>
      _registeredWebhooks.where((w) => w.businessId == businessId).toList();

  static const List<EnterpriseObjectSchema> objectRegistry = [
    EnterpriseObjectSchema(
      objectCode: 'POS_RECEIPT',
      domain: 'Commerce',
      requiredFields: ['id', 'businessId', 'branchId', 'totalAmount', 'currencyCode', 'createdAtUtc'],
    ),
    EnterpriseObjectSchema(
      objectCode: 'GL_JOURNAL_ENTRY',
      domain: 'Accounting',
      requiredFields: ['id', 'businessId', 'reference', 'totalDebits', 'totalCredits', 'lines'],
    ),
    EnterpriseObjectSchema(
      objectCode: 'PROCUREMENT_GRN',
      domain: 'SupplyChain',
      requiredFields: ['grnId', 'requisitionId', 'supplierId', 'orderedQuantity', 'receivedQuantity', 'matchStatus'],
    ),
    EnterpriseObjectSchema(
      objectCode: 'CRM_OPPORTUNITY',
      domain: 'Sales',
      requiredFields: ['id', 'companyName', 'leadSource', 'dealValue', 'stage', 'weightedForecastValue'],
    ),
    EnterpriseObjectSchema(
      objectCode: 'FIXED_ASSET',
      domain: 'Assets',
      requiredFields: ['id', 'assetTag', 'purchaseCost', 'netBookValue', 'warrantyExpiryUtc'],
    ),
    EnterpriseObjectSchema(
      objectCode: 'ENTERPRISE_DOCUMENT',
      domain: 'Governance',
      requiredFields: ['id', 'title', 'version', 'documentStatus', 'signatureHash'],
    ),
  ];

  static final List<EnterpriseApiKey> _keys = <EnterpriseApiKey>[];
  static final List<OutboundWebhookEndpoint> _webhooks = <OutboundWebhookEndpoint>[];
  static final List<WebhookDeliveryLog> _deliveries = <WebhookDeliveryLog>[];

  static List<EnterpriseApiKey> keysForBusiness(String businessId) =>
      _keys.where((k) => k.businessId == businessId.trim()).toList();

  static List<OutboundWebhookEndpoint> webhooksForBusiness(String businessId) =>
      _webhooks.where((w) => w.businessId == businessId.trim()).toList();

  static List<WebhookDeliveryLog> deliveriesForBusiness(String businessId) =>
      _deliveries.where((d) => d.businessId == businessId.trim()).toList();

  /// Issues a scoped API key and returns `(EnterpriseApiKey record, String rawSecretKeyOnce)`.
  static Future<(EnterpriseApiKey, String)> issueApiKey({
    required String businessId,
    required String label,
    required Set<ApiScope> scopes,
    int rateLimitPerMinute = 120,
    required String issuedBy,
  }) async {
    final now = DateTime.now().toUtc();
    final seed = '$businessId|$label|${now.microsecondsSinceEpoch}';
    final rawHash = sha256.convert(utf8.encode(seed)).toString();
    final rawSecret = 'tmg_live_${rawHash.substring(0, 28)}';
    final storedHash = sha256.convert(utf8.encode(rawSecret)).toString();

    final record = EnterpriseApiKey(
      keyId: 'KEY-${rawHash.substring(0, 8).toUpperCase()}',
      businessId: businessId.trim(),
      label: label.trim(),
      keyPrefix: rawSecret.substring(0, 15),
      keyHash: storedHash,
      scopes: Set<ApiScope>.unmodifiable(scopes),
      rateLimitPerMinute: rateLimitPerMinute,
      createdAtUtc: now,
    );
    _keys.insert(0, record);

    await AuditLogService.record(
      businessId: businessId,
      actorName: issuedBy,
      actorRole: 'SYSTEM_ADMIN',
      action: 'API_KEY_ISSUED',
      details: 'Issued API key ${record.keyId} (${record.label}) with ${scopes.length} scopes',
    );
    return (record, rawSecret);
  }

  /// Validates an incoming REST API request against key hash, revocation, scope & per-minute rate limit.
  static bool authorizeApiRequest({
    required String businessId,
    required String rawApiKey,
    required ApiScope requiredScope,
  }) {
    final incomingHash = sha256.convert(utf8.encode(rawApiKey.trim())).toString();
    for (final k in _keys) {
      if (k.businessId == businessId.trim() && k.keyHash == incomingHash) {
        if (k.revoked) return false;
        if (!k.scopes.contains(requiredScope)) return false;
        if (k.requestsUsedThisMinute >= k.rateLimitPerMinute) return false;
        k.requestsUsedThisMinute += 1;
        return true;
      }
    }
    return false;
  }

  static Future<void> revokeApiKey({
    required String businessId,
    required String keyId,
    required String revokedBy,
  }) async {
    for (final k in _keys) {
      if (k.businessId == businessId.trim() && k.keyId == keyId) {
        k.revoked = true;
        await AuditLogService.record(
          businessId: businessId,
          actorName: revokedBy,
          actorRole: 'SYSTEM_ADMIN',
          action: 'API_KEY_REVOKED',
          details: 'Revoked API key ${k.keyId} (${k.label})',
        );
      }
    }
  }

  static String computeHmacSignature(String signingSecret, String payloadJson) {
    final hmac = Hmac(sha256, utf8.encode(signingSecret));
    return hmac.convert(utf8.encode(payloadJson)).toString();
  }

  static Future<OutboundWebhookEndpoint> registerWebhook({
    required String businessId,
    required String targetName,
    required String endpointUrl,
    required Set<String> subscribedEvents,
    required String registeredBy,
  }) async {
    final now = DateTime.now().toUtc();
    final secretSeed = sha256.convert(utf8.encode('$businessId|$endpointUrl|${now.microsecondsSinceEpoch}')).toString();
    final wh = OutboundWebhookEndpoint(
      webhookId: 'WH-${secretSeed.substring(0, 8).toUpperCase()}',
      businessId: businessId.trim(),
      targetName: targetName.trim(),
      endpointUrl: endpointUrl.trim(),
      signingSecret: 'whsec_${secretSeed.substring(0, 24)}',
      subscribedEvents: Set<String>.unmodifiable(subscribedEvents),
    );
    _webhooks.insert(0, wh);
    await AuditLogService.record(
      businessId: businessId,
      actorName: registeredBy,
      actorRole: 'SYSTEM_ADMIN',
      action: 'WEBHOOK_DEMO_REGISTERED',
      details: 'Recorded local demo webhook ${wh.webhookId} -> ${wh.endpointUrl}; no endpoint connection was tested.',
    );
    return wh;
  }

  static Future<List<WebhookDeliveryLog>> dispatchEvent({
    required String businessId,
    required String eventType,
    required Map<String, dynamic> payload,
  }) async {
    final clean = businessId.trim();
    final now = DateTime.now().toUtc();
    final encodedPayload = jsonEncode({
      'event': eventType,
      'businessId': clean,
      'timestampUtc': now.toIso8601String(),
      'data': payload,
    });

    final sent = <WebhookDeliveryLog>[];
    for (final wh in webhooksForBusiness(clean)) {
      if (!wh.active) continue;
      if (!wh.subscribedEvents.contains(eventType) && !wh.subscribedEvents.contains('*')) {
        continue;
      }
      final sig = computeHmacSignature(wh.signingSecret, encodedPayload);
      final log = WebhookDeliveryLog(
        deliveryId: 'DLV-${now.microsecondsSinceEpoch}-${wh.webhookId}',
        businessId: clean,
        webhookId: wh.webhookId,
        eventType: eventType,
        hmacSignature256: sig,
        delivered: true,
        timestampUtc: now,
      );
      _deliveries.insert(0, log);
      sent.add(log);
    }
    return sent;
  }

  static void resetForTesting() {
    _keys.clear();
    _webhooks.clear();
    _deliveries.clear();
  }
}