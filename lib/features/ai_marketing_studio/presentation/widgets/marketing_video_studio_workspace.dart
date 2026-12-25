import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/repositories/marketing_media_repository.dart';
import '../../data/repositories/marketing_video_timeline_repository.dart';
import '../../domain/models/marketing_models.dart';
import 'marketing_media_library.dart';
import 'marketing_timeline_editor.dart';

class MarketingVideoStudioWorkspace extends StatelessWidget {
  final String businessId;
  final MarketingBrandProfile brand;
  final MarketingVideoTimelineController timelineController;
  final MarketingMediaRepository? mediaRepository;
  final VoidCallback? onExportMp4Requested;

  const MarketingVideoStudioWorkspace({
    super.key,
    required this.businessId,
    required this.brand,
    required this.timelineController,
    this.mediaRepository,
    this.onExportMp4Requested,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: TmgColors.primaryNavy.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            children: [
              Icon(Icons.video_library, size: 18, color: TmgColors.primaryNavy),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Unified Video Ad Studio: Tap any imported photo/video below to add it directly to your timeline.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.primaryNavy,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        MarketingMediaLibrary(
          businessId: businessId,
          repository: mediaRepository,
          onAssetSelected: (asset) {
            timelineController.appendMediaAsset(
              asset,
              overlayText: brand.tagline.isNotEmpty
                  ? brand.tagline
                  : brand.businessName,
            );
          },
        ),
        const SizedBox(height: 12),
        MarketingTimelineEditor(
          controller: timelineController,
          brand: brand,
          onExportRequested: onExportMp4Requested,
        ),
      ],
    );
  }
}
