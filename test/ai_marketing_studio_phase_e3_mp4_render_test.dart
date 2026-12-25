import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_cloud_render_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_render_job.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_video_timeline.dart';

void main() {
  final brand = MarketingBrandProfile(
    businessId: 'biz_e3_mp4',
    businessName: 'Doha Pearl Roastery',
    tagline: 'Specialty Arabic Coffee & Dates',
    primaryHex: '#0A192F',
    accentHex: '#D4AF37',
    contactPhone: '+97470454450',
    updatedAtUtc: DateTime.utc(2026, 12, 25),
  );

  test('Phase E3/E4-1: Produces verified H.264 + AAC MP4 result only when server probe confirms valid container/codec/hash', () async {
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_e3_mp4_01',
      businessId: 'biz_e3_mp4',
      platform: 'instagram_reels',
      language: 'en',
      objective: 'Product Promotion',
      durationSeconds: 15,
    );
    final campaign = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );
    final timeline = MarketingVideoTimeline.fromCampaign(campaign: campaign);

    final mockClient = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer valid_firebase_jwt');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['businessId'], 'biz_e3_mp4');
      expect((body['clips'] as List).length, timeline.videoClips.length);

      return http.Response(
        jsonEncode({
          'ok': true,
          'job': {
            'jobId': 'mp4_idem_e3_01',
            'businessId': 'biz_e3_mp4',
            'campaignId': 'cmp_e3_mp4_01',
            'status': 'READY',
            'outputMp4Url': '/api/marketing/render-mp4/mp4_idem_e3_01/download?businessId=biz_e3_mp4',
            'probe': {
              'verified': true,
              'container': 'mp4',
              'videoCodec': 'h264',
              'audioCodec': 'aac',
              'widthPx': 1080,
              'heightPx': 1920,
              'durationSeconds': 15.0,
              'fileSizeBytes': 184220,
              'sha256Hash': 'a' * 64,
            },
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final result = await MarketingCloudRenderService.renderVerifiedMp4(
      renderBackendBaseUrl: 'https://onrender.com',
      firebaseIdToken: 'valid_firebase_jwt',
      campaign: campaign,
      brand: brand,
      timeline: timeline,
      idempotencyKey: 'idem_e3_01',
      preset: MarketingMp4Preset.vertical9x16,
      httpClient: mockClient,
    );

    expect(result.state, MarketingRenderLifecycleState.ready);
    expect(result.hasVerifiedMp4, isTrue);
    expect(result.outputMp4Url, endsWith('/download?businessId=biz_e3_mp4'));
    expect(result.probe!.videoCodec, 'h264');
    expect(result.probe!.audioCodec, 'aac');
  });

  test('Phase E3/E4-2: Rejects unverified server responses lacking valid H.264/AAC probe metadata', () async {
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_e3_mp4_02',
      businessId: 'biz_e3_mp4',
      platform: 'instagram_reels',
      language: 'en',
      objective: 'Product Promotion',
      durationSeconds: 15,
    );
    final campaign = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );
    final timeline = MarketingVideoTimeline.fromCampaign(campaign: campaign);

    final badProbeClient = MockClient((_) async {
      return http.Response(
        jsonEncode({
          'ok': true,
          'job': {
            'jobId': 'mp4_idem_e3_02',
            'status': 'READY',
            'outputMp4Url': '/fake.mp4',
            'probe': {
              'container': 'gif',
              'videoCodec': 'gif',
              'audioCodec': '',
            },
          },
        }),
        200,
      );
    });

    final failedResult = await MarketingCloudRenderService.renderVerifiedMp4(
      renderBackendBaseUrl: 'https://onrender.com',
      firebaseIdToken: 'valid_firebase_jwt',
      campaign: campaign,
      brand: brand,
      timeline: timeline,
      idempotencyKey: 'idem_e3_02',
      httpClient: badProbeClient,
    );

    expect(failedResult.state, MarketingRenderLifecycleState.failed);
    expect(failedResult.hasVerifiedMp4, isFalse);
    expect(failedResult.outputMp4Url, isNull);
  });
}
