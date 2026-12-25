import 'dart:convert';

import 'package:hive/hive.dart';

import '../../../../services/security/enterprise_rbac_engine.dart';
import '../../domain/models/marketing_models.dart';
import '../repositories/marketing_repository.dart';

class MarketingPublishAuthorization {
  final String businessId;
  final String campaignId;
  final String platform;
  final String idempotencyKey;

  const MarketingPublishAuthorization({
    required this.businessId,
    required this.campaignId,
    required this.platform,
    required this.idempotencyKey,
  });
}

class MarketingPublicationReceipt {
  final String businessId;
  final String campaignId;
  final int campaignRevision;
  final String approvedContentHash;
  final String platform;
  final String idempotencyKey;
  final String providerPublicationId;
  final String publishedByUid;
  final DateTime publishedAtUtc;

  const MarketingPublicationReceipt({
    required this.businessId,
    required this.campaignId,
    required this.campaignRevision,
    required this.approvedContentHash,
    required this.platform,
    required this.idempotencyKey,
    required this.providerPublicationId,
    required this.publishedByUid,
    required this.publishedAtUtc,
  });

  Map<String, dynamic> toMap() => {
    'businessId': businessId,
    'campaignId': campaignId,
    'campaignRevision': campaignRevision,
    'approvedContentHash': approvedContentHash,
    'platform': platform,
    'idempotencyKey': idempotencyKey,
    'providerPublicationId': providerPublicationId,
    'publishedByUid': publishedByUid,
    'publishedAtUtc': publishedAtUtc.toIso8601String(),
  };

  factory MarketingPublicationReceipt.fromMap(Map<String, dynamic> m) =>
      MarketingPublicationReceipt(
        businessId: m['businessId']?.toString() ?? '',
        campaignId: m['campaignId']?.toString() ?? '',
        campaignRevision: (m['campaignRevision'] as num?)?.toInt() ?? 1,
        approvedContentHash: m['approvedContentHash']?.toString() ?? '',
        platform: m['platform']?.toString() ?? '',
        idempotencyKey: m['idempotencyKey']?.toString() ?? '',
        providerPublicationId: m['providerPublicationId']?.toString() ?? '',
        publishedByUid: m['publishedByUid']?.toString() ?? '',
        publishedAtUtc:
            DateTime.tryParse(m['publishedAtUtc']?.toString() ?? '') ??
            DateTime.now().toUtc(),
      );
}

typedef MarketingPlatformPublishAdapter = Future<String?> Function({
  required MarketingCampaign campaign,
  required MarketingBrandProfile brand,
  required MarketingPublishAuthorization authorization,
  required VerifiedMarketingActor verifiedActor,
});

class MarketingPublishingService {
  const MarketingPublishingService._();

  static const String _boxName = 'tmg_marketing_studio_v1';

  static Future<Box<String>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<String>(_boxName);
    }
    return Hive.openBox<String>(_boxName);
  }

  /// Publishes an approved campaign only after:
  /// 1) Independent verified actor & RBAC authorization check
  /// 2) SHA-256 campaign approval hash verification
  /// 3) Durable idempotency check (returns existing receipt if identical key was already published)
  /// 4) Authoritative provider publication ID confirmation
  static Future<MarketingPublicationReceipt> publishApprovedCampaign({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
    required MarketingPublishAuthorization authorization,
    required VerifiedActorResolver actorResolver,
    required MarketingPlatformPublishAdapter adapter,
  }) async {
    final cleanBiz = campaign.businessId.trim();
    final cleanCampaignId = campaign.campaignId.trim();
    final cleanKey = authorization.idempotencyKey.trim();
    final cleanPlatform = authorization.platform.trim();

    if (cleanBiz.isEmpty ||
        cleanBiz != brand.businessId.trim() ||
        authorization.businessId.trim() != cleanBiz) {
      throw StateError(
        'Tenant mismatch denied during social publishing authorization.',
      );
    }
    if (authorization.campaignId.trim() != cleanCampaignId) {
      throw StateError('Authorization campaignId does not match campaign.');
    }
    if (cleanKey.isEmpty || cleanPlatform.isEmpty) {
      throw StateError(
        'Platform and durable idempotency key are required for publishing.',
      );
    }

    // 1. Independent server/actor verification (never trust caller-supplied UID)
    final actor = await actorResolver(cleanBiz);
    if (actor == null ||
        actor.uid.trim().isEmpty ||
        !actor.isActiveMember ||
        actor.businessId.trim() != cleanBiz) {
      throw StateError(
        'Authenticated active tenant membership is required to publish campaigns.',
      );
    }
    final canPublish = EnterpriseRbacEngine.canPerform(
      businessId: cleanBiz,
      role: actor.role,
      module: EnterpriseModule.documentCenter,
      action: PermissionAction.approve,
    );
    if (!canPublish) {
      throw RbacAccessDeniedException(
        'Role ${actor.role.code} is not authorized to publish marketing campaigns.',
      );
    }

    // 2. Cryptographic approval & revision check
    if (!campaign.hasValidApproval) {
      throw StateError(
        'Cannot publish unapproved or modified campaign (approval hash invalid or missing).',
      );
    }

    // 3. Durable idempotency guard
    final box = await _openBox();
    final storageKey = 'pub_receipt_${cleanBiz}_$cleanKey';
    final existingRaw = box.get(storageKey);
    if (existingRaw != null && existingRaw.trim().isNotEmpty) {
      final existing = MarketingPublicationReceipt.fromMap(
        Map<String, dynamic>.from(jsonDecode(existingRaw) as Map),
      );
      if (existing.campaignId != cleanCampaignId ||
          existing.campaignRevision != campaign.revision ||
          existing.approvedContentHash != campaign.approvedContentHash ||
          existing.platform != cleanPlatform) {
        throw StateError(
          'Idempotency key "$cleanKey" already bound to a different campaign or revision.',
        );
      }
      return existing;
    }

    // 4. Execute provider adapter and verify authoritative receipt ID
    final providerId = await adapter(
      campaign: campaign,
      brand: brand,
      authorization: authorization,
      verifiedActor: actor,
    );
    if (providerId == null || providerId.trim().isEmpty) {
      throw StateError(
        'Publishing failed: platform adapter did not return an authoritative publication ID.',
      );
    }

    final receipt = MarketingPublicationReceipt(
      businessId: cleanBiz,
      campaignId: cleanCampaignId,
      campaignRevision: campaign.revision,
      approvedContentHash: campaign.approvedContentHash!,
      platform: cleanPlatform,
      idempotencyKey: cleanKey,
      providerPublicationId: providerId.trim(),
      publishedByUid: actor.uid.trim(),
      publishedAtUtc: DateTime.now().toUtc(),
    );
    await box.put(storageKey, jsonEncode(receipt.toMap()));
    return receipt;
  }
}
