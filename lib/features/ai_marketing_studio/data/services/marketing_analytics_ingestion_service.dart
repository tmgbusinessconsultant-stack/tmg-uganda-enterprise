import 'dart:convert';

import 'package:hive/hive.dart';

import '../../domain/models/marketing_campaign_metrics.dart';
import 'marketing_publishing_service.dart';

typedef MarketingProviderTelemetryFetcher =
    Future<Map<String, dynamic>?> Function({
      required String businessId,
      required String campaignId,
      required String providerPublicationId,
      required String platform,
    });

class MarketingAnalyticsIngestionService {
  const MarketingAnalyticsIngestionService._();

  static const String _boxName = 'tmg_marketing_studio_v1';

  static Future<Box<String>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<String>(_boxName);
    }
    return Hive.openBox<String>(_boxName);
  }

  static String _storageKey(String businessId, String campaignId) =>
      'verified_metrics_${businessId.trim()}_${campaignId.trim()}';

  /// Retrieves and persists verified campaign metrics ONLY when backed by an authentic
  /// publication receipt and verified telemetry source. Never invents metrics.
  static Future<MarketingCampaignMetrics> syncVerifiedMetrics({
    required MarketingPublicationReceipt receipt,
    required String verifiedDataSource,
    required MarketingProviderTelemetryFetcher fetcher,
  }) async {
    final cleanBiz = receipt.businessId.trim();
    final cleanCampaignId = receipt.campaignId.trim();
    final cleanProviderId = receipt.providerPublicationId.trim();
    final cleanSource = verifiedDataSource.trim();

    if (cleanBiz.isEmpty ||
        cleanCampaignId.isEmpty ||
        cleanProviderId.isEmpty ||
        cleanSource.isEmpty) {
      throw StateError(
        'Verified publication receipt and data source are required before ingesting analytics.',
      );
    }

    final raw = await fetcher(
      businessId: cleanBiz,
      campaignId: cleanCampaignId,
      providerPublicationId: cleanProviderId,
      platform: receipt.platform,
    );

    if (raw == null || raw.isEmpty) {
      return MarketingCampaignMetrics.unverified(
        businessId: cleanBiz,
        campaignId: cleanCampaignId,
      );
    }

    final metrics = MarketingCampaignMetrics(
      businessId: cleanBiz,
      campaignId: cleanCampaignId,
      providerReceiptId: cleanProviderId,
      verifiedDataSource: cleanSource,
      impressions: (raw['impressions'] as num?)?.toInt() ?? 0,
      reach: (raw['reach'] as num?)?.toInt() ?? 0,
      clicks: (raw['clicks'] as num?)?.toInt() ?? 0,
      engagement: (raw['engagement'] as num?)?.toInt() ?? 0,
      leads: (raw['leads'] as num?)?.toInt() ?? 0,
      conversions: (raw['conversions'] as num?)?.toInt() ?? 0,
      adSpend: (raw['adSpend'] as num?)?.toDouble() ?? 0,
      attributedRevenue: (raw['attributedRevenue'] as num?)?.toDouble() ?? 0,
      currency: raw['currency']?.toString().trim().isNotEmpty == true
          ? raw['currency'].toString().trim()
          : 'USD',
      syncedAtUtc: DateTime.now().toUtc(),
    );

    final box = await _openBox();
    await box.put(
      _storageKey(cleanBiz, cleanCampaignId),
      jsonEncode({
        'businessId': metrics.businessId,
        'campaignId': metrics.campaignId,
        'providerReceiptId': metrics.providerReceiptId,
        'verifiedDataSource': metrics.verifiedDataSource,
        'impressions': metrics.impressions,
        'reach': metrics.reach,
        'clicks': metrics.clicks,
        'engagement': metrics.engagement,
        'leads': metrics.leads,
        'conversions': metrics.conversions,
        'adSpend': metrics.adSpend,
        'attributedRevenue': metrics.attributedRevenue,
        'currency': metrics.currency,
        'syncedAtUtc': metrics.syncedAtUtc!.toIso8601String(),
      }),
    );
    return metrics;
  }

  static Future<MarketingCampaignMetrics> loadMetrics({
    required String businessId,
    required String campaignId,
  }) async {
    final cleanBiz = businessId.trim();
    final cleanCampaignId = campaignId.trim();
    if (cleanBiz.isEmpty || cleanCampaignId.isEmpty) {
      return MarketingCampaignMetrics.unverified(
        businessId: cleanBiz,
        campaignId: cleanCampaignId,
      );
    }
    final box = await _openBox();
    final raw = box.get(_storageKey(cleanBiz, cleanCampaignId));
    if (raw == null || raw.trim().isEmpty) {
      return MarketingCampaignMetrics.unverified(
        businessId: cleanBiz,
        campaignId: cleanCampaignId,
      );
    }
    final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (m['businessId']?.toString().trim() != cleanBiz) {
      return MarketingCampaignMetrics.unverified(
        businessId: cleanBiz,
        campaignId: cleanCampaignId,
      );
    }
    return MarketingCampaignMetrics(
      businessId: cleanBiz,
      campaignId: cleanCampaignId,
      providerReceiptId: m['providerReceiptId']?.toString(),
      verifiedDataSource: m['verifiedDataSource']?.toString(),
      impressions: (m['impressions'] as num?)?.toInt() ?? 0,
      reach: (m['reach'] as num?)?.toInt() ?? 0,
      clicks: (m['clicks'] as num?)?.toInt() ?? 0,
      engagement: (m['engagement'] as num?)?.toInt() ?? 0,
      leads: (m['leads'] as num?)?.toInt() ?? 0,
      conversions: (m['conversions'] as num?)?.toInt() ?? 0,
      adSpend: (m['adSpend'] as num?)?.toDouble() ?? 0,
      attributedRevenue: (m['attributedRevenue'] as num?)?.toDouble() ?? 0,
      currency: m['currency']?.toString() ?? 'USD',
      syncedAtUtc: DateTime.tryParse(m['syncedAtUtc']?.toString() ?? ''),
    );
  }
}
