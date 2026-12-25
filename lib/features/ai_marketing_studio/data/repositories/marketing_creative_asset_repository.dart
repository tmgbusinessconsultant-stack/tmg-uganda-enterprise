import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:hive/hive.dart';

import '../../domain/models/marketing_creative_asset.dart';

class MarketingCreativeAssetRepository {
  static const String _boxName = 'tmg_marketing_studio_v1';

  Future<Box<String>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<String>(_boxName);
    }
    return Hive.openBox<String>(_boxName);
  }

  String _storageKey(String businessId, String assetId) =>
      'creative_asset_${businessId.trim()}_${assetId.trim()}';

  Future<void> saveAsset(MarketingCreativeAsset asset) async {
    if (asset.businessId.trim().isEmpty || asset.assetId.trim().isEmpty) {
      throw StateError(
        'Valid businessId and assetId are required to persist asset.',
      );
    }
    final computedDigest = sha256.convert(asset.bytes).toString();
    if (computedDigest != asset.sha256Hash) {
      throw StateError('Creative asset SHA-256 integrity mismatch.');
    }
    final box = await _openBox();
    final payload = {
      'assetId': asset.assetId,
      'businessId': asset.businessId,
      'campaignId': asset.campaignId,
      'campaignRevision': asset.campaignRevision,
      'aspectRatio': asset.aspectRatio.name,
      'format': asset.format.name,
      'widthPx': asset.widthPx,
      'heightPx': asset.heightPx,
      'sha256Hash': asset.sha256Hash,
      'headline': asset.headline,
      'subheadline': asset.subheadline,
      if (asset.priceBadgeText != null) 'priceBadgeText': asset.priceBadgeText,
      'ctaText': asset.ctaText,
      'isApprovedCampaign': asset.isApprovedCampaign,
      'bytesBase64': base64Encode(asset.bytes),
      'createdAtUtc': asset.createdAtUtc.toIso8601String(),
    };
    await box.put(
      _storageKey(asset.businessId, asset.assetId),
      jsonEncode(payload),
    );
  }

  Future<List<MarketingCreativeAsset>> listAssets({
    required String businessId,
    String? campaignId,
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return const [];
    final prefix = 'creative_asset_${cleanBiz}_';
    final box = await _openBox();
    final results = <MarketingCreativeAsset>[];
    for (final key in box.keys.whereType<String>()) {
      if (!key.startsWith(prefix)) continue;
      final raw = box.get(key);
      if (raw == null || raw.trim().isEmpty) continue;
      final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (m['businessId']?.toString().trim() != cleanBiz) continue;
      if (campaignId != null &&
          campaignId.trim().isNotEmpty &&
          m['campaignId']?.toString().trim() != campaignId.trim()) {
        continue;
      }
      final bytes = Uint8List.fromList(
        base64Decode(m['bytesBase64']?.toString() ?? ''),
      );
      final ratio = MarketingCreativeAspectRatio.values.firstWhere(
        (e) => e.name == m['aspectRatio']?.toString(),
        orElse: () => MarketingCreativeAspectRatio.square1x1,
      );
      final format = MarketingCreativeFormat.values.firstWhere(
        (e) => e.name == m['format']?.toString(),
        orElse: () => MarketingCreativeFormat.png,
      );
      results.add(
        MarketingCreativeAsset(
          assetId: m['assetId']?.toString() ?? '',
          businessId: cleanBiz,
          campaignId: m['campaignId']?.toString() ?? '',
          campaignRevision: (m['campaignRevision'] as num?)?.toInt() ?? 1,
          aspectRatio: ratio,
          format: format,
          widthPx: (m['widthPx'] as num?)?.toInt() ?? ratio.widthPx,
          heightPx: (m['heightPx'] as num?)?.toInt() ?? ratio.heightPx,
          sha256Hash: m['sha256Hash']?.toString() ?? '',
          headline: m['headline']?.toString() ?? '',
          subheadline: m['subheadline']?.toString() ?? '',
          priceBadgeText: m['priceBadgeText']?.toString(),
          ctaText: m['ctaText']?.toString() ?? '',
          isApprovedCampaign: m['isApprovedCampaign'] == true,
          bytes: bytes,
          createdAtUtc:
              DateTime.tryParse(m['createdAtUtc']?.toString() ?? '') ??
              DateTime.now().toUtc(),
        ),
      );
    }
    results.sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
    return results;
  }
}
