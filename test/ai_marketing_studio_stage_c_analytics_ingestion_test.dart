import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_analytics_ingestion_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_publishing_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_stage_c_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  final receipt = MarketingPublicationReceipt(
    businessId: 'biz_stage_c',
    campaignId: 'cmp_stage_c_01',
    campaignRevision: 1,
    approvedContentHash: 'a' * 64,
    platform: 'instagram_reels',
    idempotencyKey: 'idem_stage_c_01',
    providerPublicationId: 'ig_verified_99887766',
    publishedByUid: 'uid_owner_01',
    publishedAtUtc: DateTime.utc(2026, 12, 25),
  );

  test('Stage C-1: Returns unverified state with No verified data available when provider telemetry is empty', () async {
    final result = await MarketingAnalyticsIngestionService.syncVerifiedMetrics(
      receipt: receipt,
      verifiedDataSource: 'Meta Graph Insights API',
      fetcher: ({
        required businessId,
        required campaignId,
        required providerPublicationId,
        required platform,
      }) async => null,
    );

    expect(result.hasVerifiedData, isFalse);
    expect(result.availabilityBanner, 'No verified data available');
    expect(result.impressions, 0);
    expect(result.roas, isNull);
  });

  test('Stage C-2: Persists and reloads tenant-isolated verified telemetry bound to publication receipt', () async {
    final synced = await MarketingAnalyticsIngestionService.syncVerifiedMetrics(
      receipt: receipt,
      verifiedDataSource: 'Meta Graph Insights API',
      fetcher:
          ({
            required businessId,
            required campaignId,
            required providerPublicationId,
            required platform,
          }) async => {
            'impressions': 15000,
            'reach': 11200,
            'clicks': 750,
            'engagement': 1040,
            'leads': 50,
            'conversions': 20,
            'adSpend': 250.0,
            'attributedRevenue': 2000.0,
            'currency': 'QAR',
          },
    );

    expect(synced.hasVerifiedData, isTrue);
    expect(synced.providerReceiptId, 'ig_verified_99887766');
    expect(synced.costPerLead, 5.0);
    expect(synced.roas, 8.0);

    final reloaded = await MarketingAnalyticsIngestionService.loadMetrics(
      businessId: 'biz_stage_c',
      campaignId: 'cmp_stage_c_01',
    );
    expect(reloaded.hasVerifiedData, isTrue);
    expect(reloaded.impressions, 15000);
    expect(reloaded.roas, 8.0);

    // Foreign tenant isolation check
    final foreign = await MarketingAnalyticsIngestionService.loadMetrics(
      businessId: 'biz_foreign',
      campaignId: 'cmp_stage_c_01',
    );
    expect(foreign.hasVerifiedData, isFalse);
  });
}
