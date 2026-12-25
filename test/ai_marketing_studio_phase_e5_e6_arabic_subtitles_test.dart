import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_subtitle_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_unicode_graphic_renderer.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_creative_asset.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_video_timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Pure ASCII \uXXXX escapes representing genuine Arabic strings:
  // "مشويات الكورنيش - الدوحة"
  const arBizName =
      '\u0645\u0634\u0648\u064A\u0627\u062A \u0627\u0644\u0643\u0648\u0631\u0646\u064A\u0634 - \u0627\u0644\u062F\u0648\u062D\u0629';
  const arTagline =
      '\u0623\u0634\u0647\u0649 \u0627\u0644\u0645\u0634\u0648\u064A\u0627\u062A \u0627\u0644\u0639\u0631\u0628\u064A\u0629';
  const arObjective =
      '\u0639\u0631\u0636 \u062E\u0627\u0635 \u0641\u064A \u0627\u0644\u062F\u0648\u062D\u0629';
  const arClip1Text =
      '\u062E\u0635\u0645 30% \u0639\u0644\u0649 \u0648\u062C\u0628\u0627\u062A \u0627\u0644\u0639\u0627\u0626\u0644\u0629';
  const arClip2Text =
      '\u0627\u0637\u0644\u0628 \u0627\u0644\u0622\u0646 \u0639\u0628\u0631 \u0648\u0627\u062A\u0633\u0627\u0628 +97470454450';

  final dohaArabicBrand = MarketingBrandProfile(
    businessId: 'biz_doha_ar_01',
    businessName: arBizName,
    tagline: arTagline,
    primaryHex: '#0A192F',
    accentHex: '#D4AF37',
    contactPhone: '+97470454450',
    updatedAtUtc: DateTime.utc(2026, 12, 25),
  );

  testWidgets(
    'Phase E5: Renders shaped Arabic + mixed English RTL graphic via HarfBuzz/Skia canvas with non-blank glyph pixels',
    (tester) async {
      const req = MarketingCampaignRequest(
        campaignId: 'cmp_ar_e5_01',
        businessId: 'biz_doha_ar_01',
        platform: 'instagram_reels',
        language: 'ar',
        objective: arObjective,
        durationSeconds: 15,
      );
      final campaign = await MarketingAiService.generateCampaign(
        request: req,
        brand: dohaArabicBrand,
        forceOffline: true,
      );

      final rendered = await tester.runAsync(
        () => MarketingUnicodeGraphicRenderer.renderUnicodeGraphic(
          campaign: campaign,
          brand: dohaArabicBrand,
          aspectRatio: MarketingCreativeAspectRatio.square1x1,
          format: MarketingCreativeFormat.png,
          previewScale: true,
        ),
      );

      expect(rendered, isNotNull);
      expect(rendered!.sha256Hash.length, 64);
      expect(rendered.widthPx, 540);
      expect(rendered.heightPx, 540);

      final decoded = img.decodePng(rendered.bytes);
      expect(decoded, isNotNull);

      int lightGlyphPixels = 0;
      for (int y = 0; y < decoded!.height; y += 2) {
        for (int x = 0; x < decoded.width; x += 2) {
          final p = decoded.getPixel(x, y);
          if (p.r > 180 && p.g > 150) {
            lightGlyphPixels++;
          }
        }
      }
      expect(lightGlyphPixels, greaterThan(500));
    },
  );

  test('Phase E6: Generates synchronized SubRip (.srt) subtitles matching exact timeline clip timestamps', () {
    final timeline = MarketingVideoTimeline(
      timelineId: 'tl_srt_01',
      businessId: 'biz_doha_ar_01',
      campaignId: 'cmp_ar_e5_01',
      videoClips: const [
        MarketingTimelineClip(
          clipId: 'c1',
          title: 'Scene 1',
          durationMs: 4500,
          textOverlay: arClip1Text,
        ),
        MarketingTimelineClip(
          clipId: 'c2',
          title: 'Scene 2',
          durationMs: 5500,
          textOverlay: arClip2Text,
        ),
      ],
      updatedAtUtc: DateTime.utc(2026, 12, 25),
    );

    final srt = MarketingSubtitleService.generateSrtFromTimeline(timeline);
    expect(srt, contains('1\n00:00:00,000 --> 00:00:04,500'));
    expect(srt, contains(arClip1Text));
    expect(srt, contains('2\n00:00:04,500 --> 00:00:10,000'));
    expect(srt, contains(arClip2Text));
  });
}
