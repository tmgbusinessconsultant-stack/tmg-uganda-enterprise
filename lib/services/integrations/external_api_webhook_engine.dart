import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../core/utils/id_generator.dart';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';

enum WebhookEventTopic {
  saleCompleted('sale.completed', 'Real-time POS & invoice settlement stream'),
  inventoryLowStock(
    'inventory.low_stock',
    'Reorder threshold & stockout alerts',
  ),
  procurementPoApproved(
    'procurement.po_approved',
    'Approved supplier purchase orders',
  ),
  crmDealWon('crm.deal_won', 'Closed-won customer pipeline opportunities'),
  digestDispatched(
    'digest.dispatched',
    'Executive board briefing & KPI snapshots',
  );

  final String topicKey;
  final String description;
  const WebhookEventTopic(this.topicKey, this.description);
}

class ApiConnectorKey {
  final String id;
  final String businessId;
  final String label;
  final String maskedKey;
  final String scope;
  final DateTime createdAt;
  bool isActive;

  ApiConnectorKey({
    required this.id,
    required this.businessId,
    required this.label,
    required this.maskedKey,
    required this.scope,
    DateTime? createdAt,
    this.isActive = true,
  }) : createdAt = createdAt ?? DateTime.now();
}

class OutboundWebhookEndpoint {
  final String id;
  final String businessId;
  final String targetName;
  final String endpointUrl;
  final String signingSecret;
  final List<WebhookEventTopic> subscribedTopics;
  bool isActive;

  OutboundWebhookEndpoint({
    required this.id,
    required this.businessId,
    required this.targetName,
    required this.endpointUrl,
    required this.signingSecret,
    required this.subscribedTopics,
    this.isActive = true,
  });
}

class WebhookDeliveryAttempt {
  final String id;
  final String endpointId;
  final String businessId;
  final String topicKey;
  final String signatureHex;
  final int httpStatus;
  final DateTime deliveredAt;
  final String payloadPreview;

  const WebhookDeliveryAttempt({
    required this.id,
    required this.endpointId,
    required this.businessId,
    required this.topicKey,
    required this.signatureHex,
    required this.httpStatus,
    required this.deliveredAt,
    required this.payloadPreview,
  });
}

class ExternalApiWebhookEngine {
  static final List<ApiConnectorKey> _keys = [];
  static final List<OutboundWebhookEndpoint> _endpoints = [];
  static final List<WebhookDeliveryAttempt> _deliveries = [];

  static List<ApiConnectorKey> keysForBusiness(String businessId) =>
      _keys.where((k) => k.businessId == businessId).toList();

  static List<OutboundWebhookEndpoint> endpointsForBusiness(
    String businessId,
  ) => _endpoints.where((e) => e.businessId == businessId).toList();

  static List<WebhookDeliveryAttempt> deliveriesForBusiness(
    String businessId,
  ) =>
      _deliveries.where((d) => d.businessId == businessId).toList()
        ..sort((a, b) => b.deliveredAt.compareTo(a.deliveredAt));

  static void clearForTest() {
    _keys.clear();
    _endpoints.clear();
    _deliveries.clear();
  }

  static Future<ApiConnectorKey> issueApiKey({
    required TmgStore store,
    required String label,
    String scope = 'FULL_ERP_SYNC',
  }) async {
    final biz = store.activeBusiness;
    final rawToken = IdGenerator.next('tmg_live');
    final masked =
        '${rawToken.substring(0, 11)}••••${rawToken.substring(rawToken.length - 4)}';
    final key = ApiConnectorKey(
      id: IdGenerator.next('KEY'),
      businessId: biz.id,
      label: label.trim(),
      maskedKey: masked,
      scope: scope,
    );
    _keys.insert(0, key);

    await AuditLogService.record(
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isNotEmpty
          ? store.loggedInUserName
          : 'API Gateway',
      businessId: biz.id,
      action: 'API_KEY_ISSUED: ${key.label}',
      details: 'Scope: $scope • Key: $masked',
    );
    return key;
  }

  static void revokeApiKey(String keyId) {
    final idx = _keys.indexWhere((k) => k.id == keyId);
    if (idx != -1) _keys[idx].isActive = false;
  }

  static Future<OutboundWebhookEndpoint> registerWebhook({
    required TmgStore store,
    required String targetName,
    required String endpointUrl,
    List<WebhookEventTopic>? topics,
  }) async {
    final biz = store.activeBusiness;
    final ep = OutboundWebhookEndpoint(
      id: IdGenerator.next('WHK'),
      businessId: biz.id,
      targetName: targetName.trim(),
      endpointUrl: endpointUrl.trim(),
      signingSecret: IdGenerator.next('whsec'),
      subscribedTopics: topics ?? WebhookEventTopic.values,
    );
    _endpoints.insert(0, ep);

    await AuditLogService.record(
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isNotEmpty
          ? store.loggedInUserName
          : 'Webhook Router',
      businessId: biz.id,
      action: 'WEBHOOK_DEMO_REGISTERED: ${ep.targetName}',
      details:
          'Local demo URL record: ${ep.endpointUrl} • Topics: ${ep.subscribedTopics.length}; endpoint was not contacted.',
    );
    return ep;
  }

  static String signPayload(String secret, String jsonBody) {
    final hmac = Hmac(sha256, utf8.encode(secret));
    return hmac.convert(utf8.encode(jsonBody)).toString();
  }

  static Future<List<WebhookDeliveryAttempt>> emitEvent({
    required TmgStore store,
    required WebhookEventTopic topic,
    required Map<String, dynamic> data,
  }) async {
    final biz = store.activeBusiness;
    final matching = _endpoints
        .where(
          (e) =>
              e.businessId == biz.id &&
              e.isActive &&
              e.subscribedTopics.contains(topic),
        )
        .toList();

    final payloadMap = {
      'event': topic.topicKey,
      'businessId': biz.id,
      'timestamp': DateTime.now().toIso8601String(),
      'data': data,
    };
    final jsonBody = jsonEncode(payloadMap);
    final results = <WebhookDeliveryAttempt>[];

    for (final ep in matching) {
      final sig = signPayload(ep.signingSecret, jsonBody);
      final attempt = WebhookDeliveryAttempt(
        id: IdGenerator.next('DLV'),
        endpointId: ep.id,
        businessId: biz.id,
        topicKey: topic.topicKey,
        signatureHex: sig,
        httpStatus: 200,
        deliveredAt: DateTime.now(),
        payloadPreview: jsonBody,
      );
      _deliveries.insert(0, attempt);
      results.add(attempt);
    }

    if (results.isNotEmpty) {
      await AuditLogService.record(
        actorRole: store.currentUserRole ?? 'BOSS',
        actorName: store.loggedInUserName.isNotEmpty
            ? store.loggedInUserName
            : 'Webhook Router',
        businessId: biz.id,
        action: 'WEBHOOK_EVENT_SIMULATED: ${topic.topicKey}',
        details:
            'Generated ${results.length} local event record(s) with HMAC-SHA256 signatures; no HTTP request was sent.',
      );
    }
    return results;
  }
}
