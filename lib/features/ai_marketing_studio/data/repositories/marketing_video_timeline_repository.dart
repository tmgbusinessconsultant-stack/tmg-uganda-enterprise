import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_media_asset.dart';
import '../../domain/models/marketing_video_timeline.dart';

class MarketingVideoTimelineController extends ChangeNotifier {
  MarketingVideoTimeline _current;
  final List<MarketingVideoTimeline> _undoStack = [];
  final List<MarketingVideoTimeline> _redoStack = [];
  final MarketingVideoTimelineRepository? autosaveRepository;
  Future<void> _pendingSave = Future<void>.value();

  MarketingVideoTimelineController({
    required MarketingVideoTimeline initialTimeline,
    this.autosaveRepository,
  }) : _current = initialTimeline;

  MarketingVideoTimeline get current => _current;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  Future<void> flushAutosave() => _pendingSave;

  void _commit(MarketingVideoTimeline next) {
    _undoStack.add(_current);
    if (_undoStack.length > 50) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
    _current = next.copyWith(updatedAtUtc: DateTime.now().toUtc());
    notifyListeners();
    if (autosaveRepository != null) {
      final snap = _current;
      _pendingSave = _pendingSave.then(
        (_) => autosaveRepository!.saveTimeline(snap),
      );
    }
  }

  void undo() {
    if (!canUndo) return;
    _redoStack.add(_current);
    _current = _undoStack.removeLast();
    notifyListeners();
    if (autosaveRepository != null) {
      final snap = _current;
      _pendingSave = _pendingSave.then(
        (_) => autosaveRepository!.saveTimeline(snap),
      );
    }
  }

  void redo() {
    if (!canRedo) return;
    _undoStack.add(_current);
    _current = _redoStack.removeLast();
    notifyListeners();
    if (autosaveRepository != null) {
      final snap = _current;
      _pendingSave = _pendingSave.then(
        (_) => autosaveRepository!.saveTimeline(snap),
      );
    }
  }

  void setAspectRatio(MarketingCreativeAspectRatio ratio) {
    if (_current.aspectRatio == ratio) return;
    _commit(_current.copyWith(aspectRatio: ratio));
  }

  void appendMediaAsset(MarketingMediaAsset asset, {String? overlayText}) {
    if (asset.businessId.trim() != _current.businessId.trim()) {
      throw StateError('Cross-tenant media asset rejected by timeline editor.');
    }
    if (asset.mediaType == MarketingMediaType.audio) {
      attachAudioAsset(asset);
      return;
    }
    final clip = MarketingTimelineClip(
      clipId: 'clip_${DateTime.now().microsecondsSinceEpoch}',
      title: asset.originalFileName,
      mediaAssetId: asset.assetId,
      mediaLocalPath: asset.localFilePath,
      mediaType: asset.mediaType,
      durationMs: (asset.durationMs ?? 4000).clamp(1000, 30000),
      textOverlay: overlayText ?? '',
      showBrandLogo: true,
      transition: MarketingSceneTransition.crossfade,
    );
    _commit(_current.copyWith(videoClips: [..._current.videoClips, clip]));
  }

  void attachAudioAsset(
    MarketingMediaAsset asset, {
    bool isVoiceover = false,
    double volume = 0.85,
  }) {
    if (asset.businessId.trim() != _current.businessId.trim()) {
      throw StateError('Cross-tenant audio asset rejected by timeline editor.');
    }
    if (asset.mediaType != MarketingMediaType.audio) {
      throw StateError('Only audio assets can be attached to the audio track.');
    }
    final audioClip = MarketingTimelineAudioClip(
      audioClipId: 'aud_${DateTime.now().microsecondsSinceEpoch}',
      mediaAssetId: asset.assetId,
      mediaLocalPath: asset.localFilePath,
      title: asset.originalFileName,
      isVoiceover: isVoiceover,
      durationMs:
          (asset.durationMs ?? _current.totalDurationMs.clamp(3000, 60000)),
      volume: volume,
    );
    _commit(_current.copyWith(audioClips: [..._current.audioClips, audioClip]));
  }

  void trimClip(String clipId, {int? trimStartMs, required int durationMs}) {
    final updated = _current.videoClips.map((c) {
      if (c.clipId != clipId) return c;
      return c.copyWith(
        trimStartMs: (trimStartMs ?? c.trimStartMs).clamp(0, 60000),
        durationMs: durationMs.clamp(500, 30000),
      );
    }).toList();
    _commit(_current.copyWith(videoClips: updated));
  }

  void splitClipAt(String clipId, {required int splitOffsetMs}) {
    final idx = _current.videoClips.indexWhere((c) => c.clipId == clipId);
    if (idx < 0) return;
    final target = _current.videoClips[idx];
    if (splitOffsetMs < 500 || target.durationMs - splitOffsetMs < 500) {
      return;
    }
    final firstHalf = target.copyWith(
      title: '${target.title} (Part 1)',
      durationMs: splitOffsetMs,
    );
    final secondHalf = target.copyWith(
      clipId: '${target.clipId}_split_${DateTime.now().microsecondsSinceEpoch}',
      title: '${target.title} (Part 2)',
      trimStartMs: target.trimStartMs + splitOffsetMs,
      durationMs: target.durationMs - splitOffsetMs,
    );
    final nextClips = [..._current.videoClips];
    nextClips.replaceRange(idx, idx + 1, [firstHalf, secondHalf]);
    _commit(_current.copyWith(videoClips: nextClips));
  }

  void reorderClip(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= _current.videoClips.length ||
        newIndex < 0 ||
        newIndex >= _current.videoClips.length ||
        oldIndex == newIndex) {
      return;
    }
    final next = [..._current.videoClips];
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    _commit(_current.copyWith(videoClips: next));
  }

  void updateClipOverlay(
    String clipId, {
    String? textOverlay,
    MarketingOverlayPosition? textPosition,
    bool? showBrandLogo,
    MarketingSceneTransition? transition,
  }) {
    final updated = _current.videoClips.map((c) {
      if (c.clipId != clipId) return c;
      return c.copyWith(
        textOverlay: textOverlay,
        textPosition: textPosition,
        showBrandLogo: showBrandLogo,
        transition: transition,
      );
    }).toList();
    _commit(_current.copyWith(videoClips: updated));
  }

  void removeClip(String clipId) {
    if (_current.videoClips.length <= 1) return;
    final next = _current.videoClips.where((c) => c.clipId != clipId).toList();
    _commit(_current.copyWith(videoClips: next));
  }
}

class MarketingVideoTimelineRepository {
  static const String _boxName = 'tmg_marketing_studio_v1';

  const MarketingVideoTimelineRepository();

  Future<Box<String>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<String>(_boxName);
    }
    return Hive.openBox<String>(_boxName);
  }

  String _storageKey(String businessId, String campaignId) =>
      'video_timeline_${businessId.trim()}_${campaignId.trim()}';

  Future<void> saveTimeline(MarketingVideoTimeline timeline) async {
    final cleanBiz = timeline.businessId.trim();
    final cleanCampaign = timeline.campaignId.trim();
    if (cleanBiz.isEmpty || cleanCampaign.isEmpty) {
      throw StateError(
        'Valid businessId and campaignId required to save timeline.',
      );
    }
    final box = await _openBox();
    await box.put(
      _storageKey(cleanBiz, cleanCampaign),
      jsonEncode(timeline.toMap()),
    );
  }

  Future<MarketingVideoTimeline?> loadTimeline({
    required String businessId,
    required String campaignId,
  }) async {
    final cleanBiz = businessId.trim();
    final cleanCampaign = campaignId.trim();
    if (cleanBiz.isEmpty || cleanCampaign.isEmpty) return null;
    final box = await _openBox();
    final raw = box.get(_storageKey(cleanBiz, cleanCampaign));
    if (raw == null || raw.trim().isEmpty) return null;
    final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (map['businessId']?.toString().trim() != cleanBiz) return null;
    return MarketingVideoTimeline.fromMap(map);
  }
}
