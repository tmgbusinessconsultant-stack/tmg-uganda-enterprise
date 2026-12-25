import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:hive/hive.dart';

import '../../domain/models/marketing_campaign_metrics.dart';

typedef MarketingServerAnalyticsFetcher =
    Future<Map<String, dynamic>?> Function({
      required String businessId,
      required String campaignId,
      required String publicationId,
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

  static int? _validateNonNegativeInt(dynamic value, String fieldName) {
    if (value == null) return null;
    if (value is! num || !value.isFinite) {
      throw FormatException('Invalid non-finite numeric value for $fieldName.');
    }
    final asInt = value.toInt();
    if (asInt < 0 || asInt != value) {
      throw FormatException(
        'Metric $fieldName must be a non-negative integer (got $value).',
      );
    }
    return asInt;
  }

  static double? _validateNonNegativeDouble(dynamic value, String fieldName) {
    if (value == null) return null;
    if (value is! num || !value.isFinite) {
      throw FormatException(
        'Invalid non-finite monetary value for $fieldName.',
      );
    }
    final asDouble = value.toDouble();
    if (asDouble < 0) {
      throw FormatException(
        'Monetary metric $fieldName cannot be negative (got $value).',
      );
    }
    return asDouble;
  }

  static String _computeCacheDigest(Map<String, dynamic> payload) {
    final canonical = jsonEncode(payload);
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  /// Validates and caches server-verified analytics telemetry.
  /// Rejects client-forged payloads (serverVerified must be true) and negative/non-finite values.
  static Future<MarketingCampaignMetrics> ingestServerVerifiedTelemetry({
    required String expectedBusinessId,
    required String expectedCampaignId,
    required String expectedPublicationId,
    required MarketingServerAnalyticsFetcher serverFetcher,
  }) async {
    final cleanBiz = expectedBusinessId.trim();
    final cleanCampaignId = expectedCampaignId.trim();
    final cleanPubId = expectedPublicationId.trim();

    if (cleanBiz.isEmpty || cleanCampaignId.isEmpty || cleanPubId.isEmpty) {
      throw StateError(
        'businessId, campaignId, and publicationId are required for verified analytics.',
      );
    }

    final raw = await serverFetcher(
      businessId: cleanBiz,
      campaignId: cleanCampaignId,
      publicationId: cleanPubId,
    );

    if (raw == null || raw.isEmpty) {
      return MarketingCampaignMetrics.unverified(
        businessId: cleanBiz,
        campaignId: cleanCampaignId,
      );
    }

    if (raw['serverVerified'] != true) {
      throw StateError(
        'Analytics payload rejected: serverVerified flag is missing or false.',
      );
    }
    if (raw['businessId']?.toString().trim() != cleanBiz ||
        raw['campaignId']?.toString().trim() != cleanCampaignId ||
        raw['publicationId']?.toString().trim() != cleanPubId) {
      throw StateError(
        'Analytics payload rejected: tenant, campaign, or publication ID mismatch.',
      );
    }

    final providerReceiptId = raw['providerReceiptId']?.toString().trim() ?? '';
    final verifiedDataSource =
        raw['verifiedDataSource']?.toString().trim() ?? '';
    final syncedAt = DateTime.tryParse(raw['syncedAtUtc']?.toString() ?? '');
    if (providerReceiptId.isEmpty ||
        verifiedDataSource.isEmpty ||
        syncedAt == null) {
      throw StateError(
        'Analytics payload rejected: missing authoritative provider receipt, source, or timestamp.',
      );
    }

    final currency = (raw['currency']?.toString().trim() ?? '').toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      throw FormatException('Invalid 3-letter ISO currency code: "$currency".');
    }

    final impressions = _validateNonNegativeInt(
      raw['impressions'],
      'impressions',
    );
    final reach = _validateNonNegativeInt(raw['reach'], 'reach');
    final clicks = _validateNonNegativeInt(raw['clicks'], 'clicks');
    final engagement = _validateNonNegativeInt(raw['engagement'], 'engagement');
    final leads = _validateNonNegativeInt(raw['leads'], 'leads');
    final conversions = _validateNonNegativeInt(
      raw['conversions'],
      'conversions',
    );
    final adSpend = _validateNonNegativeDouble(raw['adSpend'], 'adSpend');
    final attributedRevenue = _validateNonNegativeDouble(
      raw['attributedRevenue'],
      'attributedRevenue',
    );

    final metrics = MarketingCampaignMetrics(
      businessId: cleanBiz,
      campaignId: cleanCampaignId,
      publicationId: cleanPubId,
      providerReceiptId: providerReceiptId,
      verifiedDataSource: verifiedDataSource,
      serverVerified: true,
      impressions: impressions,
      reach: reach,
      clicks: clicks,
      engagement: engagement,
      leads: leads,
      conversions: conversions,
      adSpend: adSpend,
      attributedRevenue: attributedRevenue,
      currency: currency,
      syncedAtUtc: syncedAt.toUtc(),
    );

    final mapPayload = metrics.toMap();
    final digest = _computeCacheDigest(mapPayload);
    final box = await _openBox();
    await box.put(
      _storageKey(cleanBiz, cleanCampaignId),
      jsonEncode({'payload': mapPayload, 'sha256': digest}),
    );
    return metrics;
  }

  /// Loads locally cached verified analytics, rejecting corrupted or tampered entries.
  static Future<MarketingCampaignMetrics> loadCachedMetrics({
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
    final storageKey = _storageKey(cleanBiz, cleanCampaignId);
    final raw = box.get(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return MarketingCampaignMetrics.unverified(
        businessId: cleanBiz,
        campaignId: cleanCampaignId,
      );
    }
    try {
      final envelope = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final payload = Map<String, dynamic>.from(envelope['payload'] as Map);
      final storedHash = envelope['sha256']?.toString() ?? '';
      if (storedHash.isEmpty || _computeCacheDigest(payload) != storedHash) {
        await box.delete(storageKey);
        return MarketingCampaignMetrics.unverified(
          businessId: cleanBiz,
          campaignId: cleanCampaignId,
        );
      }
      final parsed = MarketingCampaignMetrics.fromMap(payload);
      if (parsed.businessId.trim() != cleanBiz ||
          parsed.campaignId.trim() != cleanCampaignId ||
          !parsed.hasVerifiedData) {
        return MarketingCampaignMetrics.unverified(
          businessId: cleanBiz,
          campaignId: cleanCampaignId,
        );
      }
      return parsed;
    } catch (_) {
      await box.delete(storageKey);
      return MarketingCampaignMetrics.unverified(
        businessId: cleanBiz,
        campaignId: cleanCampaignId,
      );
    }
  }

  /// Clears cached analytics for a tenant on sign-out or tenant switch.
  static Future<void> clearTenantCache(String businessId) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return;
    final prefix = 'verified_metrics_${cleanBiz}_';
    final box = await _openBox();
    final keysToRemove = box.keys
        .whereType<String>()
        .where((k) => k.startsWith(prefix))
        .toList(growable: false);
    if (keysToRemove.isNotEmpty) {
      await box.deleteAll(keysToRemove);
    }
  }
}
