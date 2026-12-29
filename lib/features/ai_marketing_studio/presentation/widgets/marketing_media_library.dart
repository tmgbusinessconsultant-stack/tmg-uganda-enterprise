import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/repositories/marketing_media_repository.dart';
import '../../data/services/marketing_media_import_service.dart';
import '../../domain/models/marketing_media_asset.dart';

class MarketingMediaLibrary extends StatefulWidget {
  final String businessId;
  final MarketingMediaRepository? repository;
  final ValueChanged<MarketingMediaAsset>? onAssetSelected;

  const MarketingMediaLibrary({
    super.key,
    required this.businessId,
    this.repository,
    this.onAssetSelected,
  });

  @override
  State<MarketingMediaLibrary> createState() => _MarketingMediaLibraryState();
}

class _MarketingMediaLibraryState extends State<MarketingMediaLibrary> {
  late final MarketingMediaRepository _repo;
  late final MarketingMediaImportService _importService;
  MarketingMediaType? _filter;
  List<MarketingMediaAsset> _assets = const [];
  bool _loading = true;
  bool _importing = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? const MarketingMediaRepository();
    _importService = MarketingMediaImportService(repository: _repo);
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final list = await _repo.listAssets(
        businessId: widget.businessId,
        filterType: _filter,
      );
      if (!mounted) return;
      setState(() {
        _assets = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorText = e.toString();
      });
    }
  }

  Future<void> _handleImport() async {
    setState(() {
      _importing = true;
      _errorText = null;
    });
    try {
      await _importService.pickAndImportMedia(
        businessId: widget.businessId,
        restrictToType: _filter,
      );
      await _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
          Row(
            children: [
              const Icon(
                Icons.perm_media_outlined,
                color: TmgColors.primaryNavy,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Media Library (Offline Photos, Videos & Audio)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: TmgColors.primaryNavy,
                  ),
                ),
              ),
              FilledButton.icon(
                key: const Key('marketing_import_media_button'),
                onPressed: _importing ? null : _handleImport,
                icon: const Icon(Icons.upload_file_outlined, size: 16),
                label: Text(_importing ? 'Importing...' : 'Import Media'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _filter == null,
                onSelected: (_) {
                  _filter = null;
                  _reload();
                },
              ),
              for (final t in MarketingMediaType.values)
                ChoiceChip(
                  label: Text(t.label),
                  selected: _filter == t,
                  onSelected: (_) {
                    _filter = t;
                    _reload();
                  },
                ),
            ],
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 8),
            Text(
              _errorText!,
              style: const TextStyle(
                color: TmgColors.negative,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (_assets.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No imported media yet. Import photos, videos, or audio from your device to build offline ads.',
                style: TextStyle(fontSize: 12, color: TmgColors.textSecondary),
              ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _assets.map((asset) {
                return InkWell(
                  key: Key('media_asset_card_${asset.assetId}'),
                  onTap: widget.onAssetSelected == null
                      ? null
                      : () => widget.onAssetSelected!(asset),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 170,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: TmgColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: TmgColors.primaryNavy.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 86,
                          width: double.infinity,
                          child: asset.thumbnailPngBytes != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(
                                    asset.thumbnailPngBytes!,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: TmgColors.primaryNavy.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    asset.mediaType == MarketingMediaType.video
                                        ? Icons.videocam_outlined
                                        : Icons.audiotrack_outlined,
                                    color: TmgColors.primaryNavy,
                                    size: 32,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          asset.originalFileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            asset.mediaType.label,
                            asset.formattedSize,
                            if (asset.resolutionLabel.isNotEmpty)
                              asset.resolutionLabel,
                          ].join(' • '),
                          style: const TextStyle(
                            fontSize: 11,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
