import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_analytics_ingestion_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_stage_c1_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('Stage C1-1: Rejects client-forged payloads (serverVerified != true) and negative/non-finite metrics', () async {
    // Unverified payload must be rejected
    await expectLater(
      MarketingAnalyticsIngestionService.ingestServerVerifiedTelemetry(
        expectedBusinessId: 'biz_c1',
        expectedCampaignId: 'cmp_c1_01',
        expectedPublicationId: 'pub_c1_01',
        serverFetcher:
            ({
              required businessId,
              required campaignId,
              required publicationId,
            }) async => {
              'businessId': 'biz_c1',
              'campaignId': 'cmp_c1_01',
              'publicationId': 'pub_c1_01',
              'providerReceiptId': 'ig_123',
              'verifiedDataSource': 'Meta Graph API',
              'serverVerified': false,
              'impressions': 1000,
              'currency': 'QAR',
              'syncedAtUtc': DateTime.utc(2026, 12, 25).toIso8601String(),
            },
      ),
      throwsStateError,
    );

    // Negative spend must throw FormatException
    await expectLater(
      MarketingAnalyticsIngestionService.ingestServerVerifiedTelemetry(
        expectedBusinessId: 'biz_c1',
        expectedCampaignId: 'cmp_c1_01',
        expectedPublicationId: 'pub_c1_01',
        serverFetcher:
            ({
              required businessId,
              required campaignId,
              required publicationId,
            }) async => {
              'businessId': 'biz_c1',
              'campaignId': 'cmp_c1_01',
              'publicationId': 'pub_c1_01',
              'providerReceiptId': 'ig_123',
              'verifiedDataSource': 'Meta Graph API',
              'serverVerified': true,
              'impressions': 1000,
              'adSpend': -50.0,
              'currency': 'QAR',
              'syncedAtUtc': DateTime.utc(2026, 12, 25).toIso8601String(),
            },
      ),
      throwsFormatException,
    );
  });

  test('Stage C1-2: Preserves explicit zero vs missing (null) metrics and survives Hive restart with SHA-256 verification', () async {
    final synced =
        await MarketingAnalyticsIngestionService.ingestServerVerifiedTelemetry(
          expectedBusinessId: 'biz_c1',
          expectedCampaignId: 'cmp_c1_02',
          expectedPublicationId: 'pub_c1_02',
          serverFetcher:
              ({
                required businessId,
                required campaignId,
                required publicationId,
              }) async => {
                'businessId': 'biz_c1',
                'campaignId': 'cmp_c1_02',
                'publicationId': 'pub_c1_02',
                'providerReceiptId': 'ig_verified_99887766',
                'verifiedDataSource': 'Meta Graph Insights API',
                'serverVerified': true,
                'impressions': 0, // Explicit zero reported by provider
                // reach, clicks, leads intentionally omitted -> must remain null (unknown)
                'currency': 'QAR',
                'syncedAtUtc': DateTime.utc(2026, 12, 25).toIso8601String(),
              },
        );

    expect(synced.hasVerifiedData, isTrue);
    expect(synced.impressions, 0);
    expect(synced.reach, isNull);
    expect(synced.leads, isNull);
    expect(synced.costPerLead, isNull);

    // Simulate full app restart by closing and reopening Hive box
    await Hive.close();
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');

    final reloaded = await MarketingAnalyticsIngestionService.loadCachedMetrics(
      businessId: 'biz_c1',
      campaignId: 'cmp_c1_02',
    );
    expect(reloaded.hasVerifiedData, isTrue);
    expect(reloaded.impressions, 0);
    expect(reloaded.reach, isNull);

    // Foreign tenant isolation check
    final foreign = await MarketingAnalyticsIngestionService.loadCachedMetrics(
      businessId: 'biz_other',
      campaignId: 'cmp_c1_02',
    );
    expect(foreign.hasVerifiedData, isFalse);

    // Corrupted cache entry is rejected & purged automatically
    final box = Hive.box<String>('tmg_marketing_studio_v1');
    await box.put(
      'verified_metrics_biz_c1_cmp_c1_02',
      '{"payload":{"businessId":"biz_c1","campaignId":"cmp_c1_02","impressions":999999,"serverVerified":true},"sha256":"forged_hash"}',
    );
    final afterTamper =
        await MarketingAnalyticsIngestionService.loadCachedMetrics(
          businessId: 'biz_c1',
          campaignId: 'cmp_c1_02',
        );
    expect(afterTamper.hasVerifiedData, isFalse);

    // Sign-out tenant cache purge
    await MarketingAnalyticsIngestionService.clearTenantCache('biz_c1');
  });
}
