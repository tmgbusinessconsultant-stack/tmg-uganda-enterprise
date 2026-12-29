import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/repositories/marketing_video_timeline_repository.dart';
import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_media_asset.dart';
import '../../domain/models/marketing_models.dart';

class MarketingTimelineEditor extends StatefulWidget {
  final MarketingVideoTimelineController controller;
  final MarketingBrandProfile brand;
  final VoidCallback? onExportRequested;

  const MarketingTimelineEditor({
    super.key,
    required this.controller,
    required this.brand,
    this.onExportRequested,
  });

  @override
  State<MarketingTimelineEditor> createState() =>
      _MarketingTimelineEditorState();
}

class _MarketingTimelineEditorState extends State<MarketingTimelineEditor> {
  int _selectedClipIndex = 0;
  final TextEditingController _overlayCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTimelineChanged);
    _syncInspector();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTimelineChanged);
    _overlayCtrl.dispose();
    super.dispose();
  }

  void _onTimelineChanged() {
    if (!mounted) return;
    final count = widget.controller.current.videoClips.length;
    if (_selectedClipIndex >= count) {
      _selectedClipIndex = (count - 1).clamp(0, 999);
    }
    _syncInspector();
    setState(() {});
  }

  void _syncInspector() {
    final clips = widget.controller.current.videoClips;
    if (clips.isEmpty) return;
    final active = clips[_selectedClipIndex.clamp(0, clips.length - 1)];
    if (_overlayCtrl.text != active.textOverlay) {
      _overlayCtrl.text = active.textOverlay;
    }
  }

  Color _parseColor(String hex, Color fallback) {
    final clean = hex.trim().replaceFirst('#', '');
    if (clean.length != 6) return fallback;
    final val = int.tryParse(clean, radix: 16);
    if (val == null) return fallback;
    return Color(0xFF000000 | val);
  }

  @override
  Widget build(BuildContext context) {
    final tl = widget.controller.current;
    final clips = tl.videoClips;
    final activeClip = clips.isNotEmpty
        ? clips[_selectedClipIndex.clamp(0, clips.length - 1)]
        : null;
    final primaryColor = _parseColor(
      widget.brand.primaryHex,
      TmgColors.primaryNavy,
    );
    final accentColor = _parseColor(
      widget.brand.accentHex,
      const Color(0xFFD4AF37),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: TmgColors.primaryNavy.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top toolbar: Undo, Redo, Aspect Ratio, Total Duration, Export
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(
                Icons.movie_edit,
                color: TmgColors.primaryNavy,
                size: 20,
              ),
              const Text(
                'Video Timeline Editor',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: TmgColors.primaryNavy,
                ),
              ),
              IconButton(
                key: const Key('timeline_undo_button'),
                tooltip: 'Undo',
                onPressed: widget.controller.canUndo
                    ? widget.controller.undo
                    : null,
                icon: const Icon(Icons.undo, size: 20),
              ),
              IconButton(
                key: const Key('timeline_redo_button'),
                tooltip: 'Redo',
                onPressed: widget.controller.canRedo
                    ? widget.controller.redo
                    : null,
                icon: const Icon(Icons.redo, size: 20),
              ),
              DropdownButton<MarketingCreativeAspectRatio>(
                value: tl.aspectRatio,
                underline: const SizedBox.shrink(),
                items: MarketingCreativeAspectRatio.values
                    .map(
                      (r) => DropdownMenuItem(
                        value: r,
                        child: Text(
                          r.label,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (r) {
                  if (r != null) widget.controller.setAspectRatio(r);
                },
              ),
              Chip(
                label: Text(
                  'Total: ${tl.totalDurationSeconds.toStringAsFixed(1)}s',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (widget.onExportRequested != null)
                FilledButton.icon(
                  key: const Key('timeline_export_button'),
                  onPressed: widget.onExportRequested,
                  icon: const Icon(Icons.movie_creation_outlined, size: 16),
                  label: const Text('Export Video Ad'),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Center Preview Canvas
          if (activeClip != null)
            Container(
              width: double.infinity,
              height: 190,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accentColor, width: 2),
              ),
              child: Stack(
                children: [
                  if (activeClip.mediaLocalPath != null &&
                      activeClip.mediaType == MarketingMediaType.image &&
                      File(activeClip.mediaLocalPath!).existsSync())
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0.42,
                        child: Image.file(
                          File(activeClip.mediaLocalPath!),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (activeClip.showBrandLogo)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accentColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            widget.brand.businessName,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      const Spacer(),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: TmgColors.textPrimary.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          activeClip.textOverlay.isNotEmpty
                              ? activeClip.textOverlay
                              : activeClip.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: TmgColors.onBrand,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          const SizedBox(height: 12),

          // Video Track Strip
          const Text(
            'Video Track (Select clip to trim, split, reorder or edit text)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 78,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: clips.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final clip = clips[index];
                final selected = index == _selectedClipIndex;
                return InkWell(
                  key: Key('timeline_clip_tile_${clip.clipId}'),
                  onTap: () {
                    setState(() {
                      _selectedClipIndex = index;
                      _syncInspector();
                    });
                  },
                  child: Container(
                    width: 155,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: selected
                          ? TmgColors.primaryNavy.withValues(alpha: 0.1)
                          : TmgColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? TmgColors.primaryNavy
                            : TmgColors.border,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${index + 1}. ${clip.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${(clip.durationMs / 1000).toStringAsFixed(1)}s • ${clip.transition.label}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Audio Track Summary
          if (tl.audioClips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: tl.audioClips
                  .map(
                    (a) => Chip(
                      avatar: Icon(
                        a.isVoiceover ? Icons.mic : Icons.music_note,
                        size: 16,
                      ),
                      label: Text(
                        '${a.title} (${(a.durationMs / 1000).toStringAsFixed(1)}s)',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],

          // Active Clip Properties Inspector
          if (activeClip != null) ...[
            const Divider(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  key: const Key('timeline_split_button'),
                  onPressed: activeClip.durationMs >= 1000
                      ? () => widget.controller.splitClipAt(
                          activeClip.clipId,
                          splitOffsetMs: activeClip.durationMs ~/ 2,
                        )
                      : null,
                  icon: const Icon(Icons.content_cut, size: 16),
                  label: const Text('Split'),
                ),
                OutlinedButton.icon(
                  key: const Key('timeline_move_left_button'),
                  onPressed: _selectedClipIndex > 0
                      ? () {
                          final targetIdx = _selectedClipIndex - 1;
                          widget.controller.reorderClip(
                            _selectedClipIndex,
                            targetIdx,
                          );
                          setState(() => _selectedClipIndex = targetIdx);
                        }
                      : null,
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Move Earlier'),
                ),
                FilterChip(
                  label: const Text('Show Brand Logo'),
                  selected: activeClip.showBrandLogo,
                  onSelected: (val) => widget.controller.updateClipOverlay(
                    activeClip.clipId,
                    showBrandLogo: val,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('timeline_overlay_text_field'),
              controller: _overlayCtrl,
              decoration: const InputDecoration(
                labelText: 'Scene On-Screen Caption / Offer Text',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (val) => widget.controller.updateClipOverlay(
                activeClip.clipId,
                textOverlay: val,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
