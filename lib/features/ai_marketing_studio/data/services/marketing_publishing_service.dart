import '../../domain/models/marketing_models.dart';

class MarketingPublishAuthorization {
  final String businessId;
  final String campaignId;
  final String platform;
  final String authorizedByUid;
  final String idempotencyKey;

  const MarketingPublishAuthorization({
    required this.businessId,
    required this.campaignId,
    required this.platform,
    required this.authorizedByUid,
    required this.idempotencyKey,
  });
}

class MarketingPublicationReceipt {
  final String businessId;
  final String campaignId;
  final int campaignRevision;
  final String approvedContentHash;
  final String platform;
  final String providerPublicationId;
  final String publishedByUid;
  final DateTime publishedAtUtc;

  const MarketingPublicationReceipt({
    required this.businessId,
    required this.campaignId,
    required this.campaignRevision,
    required this.approvedContentHash,
    required this.platform,
    required this.providerPublicationId,
    required this.publishedByUid,
    required this.publishedAtUtc,
  });
}

typedef MarketingPlatformPublishAdapter = Future<String?> Function({
  required MarketingCampaign campaign,
  required MarketingBrandProfile brand,
  required MarketingPublishAuthorization authorization,
});

class MarketingPublishingService {
  const MarketingPublishingService._();

  /// Publishes an approved campaign only after receiving an authoritative provider publication ID.
  static Future<MarketingPublicationReceipt> publishApprovedCampaign({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
    required MarketingPublishAuthorization authorization,
    required MarketingPlatformPublishAdapter adapter,
  }) async {
    if (campaign.businessId.trim().isEmpty ||
        campaign.businessId.trim() != brand.businessId.trim() ||
        authorization.businessId.trim() != campaign.businessId.trim()) {
      throw StateError(
        'Tenant mismatch denied during social publishing authorization.',
      );
    }
    if (authorization.campaignId.trim() != campaign.campaignId.trim()) {
      throw StateError('Authorization campaignId does not match campaign.');
    }
    if (authorization.authorizedByUid.trim().isEmpty ||
        authorization.idempotencyKey.trim().isEmpty) {
      throw StateError(
        'Explicit user authorization UID and idempotency key are required.',
      );
    }
    if (!campaign.hasValidApproval) {
      throw StateError(
        'Cannot publish unapproved or modified campaign (approval hash invalid or missing).',
      );
    }

    final providerId = await adapter(
      campaign: campaign,
      brand: brand,
      authorization: authorization,
    );
    if (providerId == null || providerId.trim().isEmpty) {
      throw StateError(
        'Publishing failed: platform adapter did not return an authoritative publication ID.',
      );
    }

    return MarketingPublicationReceipt(
      businessId: campaign.businessId.trim(),
      campaignId: campaign.campaignId.trim(),
      campaignRevision: campaign.revision,
      approvedContentHash: campaign.approvedContentHash!,
      platform: authorization.platform.trim(),
      providerPublicationId: providerId.trim(),
      publishedByUid: authorization.authorizedByUid.trim(),
      publishedAtUtc: DateTime.now().toUtc(),
    );
  }
}
