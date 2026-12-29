// F9 family: docs/families/F9.md
import 'dart:io';

import '../../data/services/marketing_cloud_studio_service.dart';
import '../../domain/models/studio_job.dart';
import '../../data/services/marketing_ffmpeg_service.dart';
import '../../data/services/marketing_studio_engine_router.dart';

import 'package:firebase_auth/firebase_auth.dart';

import '../../data/services/marketing_image_tool_service.dart';
import '../../data/services/marketing_home_media_service.dart';
import '../../data/services/marketing_studio_library_store.dart';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import 'marketing_folders_tab.dart';
import 'marketing_video_preview.dart';

import '../../../../widgets/tmg_messenger.dart';
import '../../../../core/theme/app_theme.dart';

class StudioTool {
  final String group;
  final String name;
  final String purpose;
  final IconData icon;
  final bool engineReady;

  const StudioTool(
    this.group,
    this.name,
    this.purpose,
    this.icon, {
    this.engineReady = false,
  });
}

const studioTools = <StudioTool>[
  StudioTool(
    'CONVERT & COMPRESS',
    'Compress',
    'Make a file smaller for email, chat or upload',
    Icons.compress,
  ),
  StudioTool(
    'CONVERT & COMPRESS',
    'Convert',
    'Change format, extract audio, make a GIF',
    Icons.swap_horiz,
  ),
  StudioTool(
    'AUDIO',
    'Remove noise',
    'Clean up hiss, hum and background noise',
    Icons.graphic_eq,
  ),
  StudioTool(
    'AUDIO',
    'Volume & loudness',
    "Fix audio that's too quiet, too loud or uneven",
    Icons.volume_up,
  ),
  StudioTool(
    'AUDIO',
    'Remove silence',
    'Cut out the dead air automatically',
    Icons.content_cut,
  ),
  StudioTool(
    'AUDIO',
    'Vocal remover',
    'Make a karaoke or instrumental track',
    Icons.mic_off,
  ),
  StudioTool(
    'AUDIO',
    'Background music',
    'Add a music track, or fade in and out',
    Icons.music_note,
  ),
  StudioTool(
    'EDIT',
    'Trim',
    'Keep only the part you want',
    Icons.cut,
    engineReady: true,
  ),
  StudioTool('EDIT', 'Speed', 'Play faster or slower (0.25x-4x)', Icons.speed),
  StudioTool(
    'EDIT',
    'Crop & rotate',
    'Reframe, straighten or flip the picture',
    Icons.crop_rotate,
  ),
  StudioTool(
    'EDIT',
    'Resize for social',
    'Fit a video to TikTok, Reels, Feed or YouTube',
    Icons.aspect_ratio,
    engineReady: true,
  ),
  StudioTool(
    'EDIT',
    'Loop & reverse',
    'Repeat a clip, or play it backwards',
    Icons.loop,
  ),
  StudioTool(
    'EDIT',
    'Merge',
    'Join several clips into one video',
    Icons.call_merge,
  ),
  StudioTool(
    'OVERLAY & EXTRACT',
    'Overlay',
    'Put captions or a logo on the picture',
    Icons.text_fields,
    engineReady: true,
  ),
  StudioTool(
    'OVERLAY & EXTRACT',
    'Blur region',
    'Hide faces, plates or private details',
    Icons.blur_on,
  ),
  StudioTool(
    'OVERLAY & EXTRACT',
    'Extract frames',
    'Save video frames as images',
    Icons.photo_library,
  ),
  StudioTool(
    'OVERLAY & EXTRACT',
    'Make video from audio',
    'Turn audio into an uploadable video',
    Icons.movie,
  ),
  StudioTool(
    'PHOTO',
    'Photo enhance',
    'Filters, adjust, text, logo, frame for product photos',
    Icons.auto_fix_high,
  ),
  StudioTool(
    'PHOTO',
    'Photo collage',
    '2-4 product photos in one square post. Tick Batch, pick photos',
    Icons.grid_view,
  ),
  StudioTool(
    'SUBTITLES',
    'Subtitles',
    'Edit, add or translate subtitle tracks',
    Icons.subtitles,
    engineReady: true,
  ),
];

class MarketingMediaStudioScreen extends StatefulWidget {
  final String businessId;
  const MarketingMediaStudioScreen({super.key, this.businessId = ''});

  @override
  State<MarketingMediaStudioScreen> createState() =>
      _MarketingMediaStudioScreenState();
}

class _MarketingMediaStudioScreenState
    extends State<MarketingMediaStudioScreen> {
  StudioTool _selected = studioTools.first;
  int _tab = 0;
  String? _sourceName;
  String? _sourcePath;
  String? _secondSourceName;
  String? _secondSourcePath;
  final List<String> _recentOutputs = [];
  int _failedCount = 0;
  final _trimStartCtrl = TextEditingController(text: '0');
  final _trimDurationCtrl = TextEditingController(text: '10');
  final _overlayTextCtrl = TextEditingController(text: 'TMG');
  double _speed = 1.0;
  String _resizePreset = '1080x1920';
  String _convertFormat = 'jpg';
  int _rotateDegrees = 90;
  String _blurPreset = 'top-left';
  double _compressQuality = 70;
  double _previewSeconds = 0;
  final List<List<double>> _blurBoxes = [
    [0.1, 0.1, 0.3, 0.25],
  ];
  int _blurSelected = 0;
  double _blurStrength = 20;
  bool _blurPixelate = false;
  double _cropRatio = 0;
  bool _flip = false;
  String _extractMode = 'every';
  double _extractEvery = 2;
  String _compressMode = 'quality';
  final _targetMbCtrl = TextEditingController(text: '10');
  int _compressHeight = 0;
  bool _h265 = false;
  String _level = 'balanced';
  bool _preserveBass = false;
  String _volumeMode = 'normalize';
  double _volumeDb = 0;
  double _musicVolume = 0.3;
  String _loopMode = 'reverse';
  int _loopCount = 2;
  bool _musicFade = true;
  String? _logoPath;
  String _logoPosition = 'bottom-right';
  String _photoFilter = 'auto';
  double _pBright = 0, _pContrast = 0, _pSat = 0, _pWarm = 0;
  bool _pVignette = false, _pBorder = false;
  bool _batchMode = false;
  bool _processing = false;
  bool _cancelBatch = false;
  double _batchProgress = 0;
  final Map<String, Map<String, Object>> _presets = {};
  bool _dragging = false;
  final List<String> _batchPaths = [];
  String _libraryGroup = 'Date';
  final _outputNameCtrl = TextEditingController();
  String? _saveDir;
  final _librarySearchCtrl = TextEditingController();
  final _libraryStore = MarketingStudioLibraryStore.defaultStore();
  late final Future<String?> _ffmpegVersion;

  @override
  void initState() {
    super.initState();
    _ffmpegVersion = MarketingFfmpegService.version();
    _libraryStore.loadPresets().then((presets) {
      if (mounted && presets.isNotEmpty) {
        setState(() => _presets.addAll(presets));
      }
    });
    _libraryStore.load().then((items) {
      if (!mounted || items.isEmpty) return;
      setState(() {
        _recentOutputs
          ..clear()
          ..addAll(items);
      });
    });
  }

  String? _lastResult;
  String? _lastOutputPath;

  void _addDroppedPaths(List<String> paths) {
    final media = paths.where((path) {
      final lower = path.toLowerCase();
      return const [
        '.mp4',
        '.mkv',
        '.mov',
        '.mp3',
        '.wav',
        '.gif',
        '.jpg',
        '.jpeg',
        '.png',
      ].any(lower.endsWith);
    }).toList();
    if (media.isEmpty) return;
    setState(() {
      if (_batchMode || _selected.name == 'Merge') {
        for (final path in media) {
          if (!_batchPaths.contains(path)) _batchPaths.add(path);
        }
        _sourcePath = _batchPaths.first;
        _sourceName = '${_batchPaths.length} files selected';
      } else {
        _batchPaths.clear();
        _sourcePath = media.first;
        _sourceName = media.first.split(Platform.pathSeparator).last;
      }
    });
  }

  Future<void> _chooseFile() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'mp4',
        'mkv',
        'mov',
        'mp3',
        'wav',
        'gif',
        'jpg',
        'jpeg',
        'png',
      ],
    );
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _sourceName = picked.first.name;
      _sourcePath = picked.first.path;
      if (_batchMode || _selected.name == 'Merge') {
        for (final file in picked) {
          final path = file.path;
          if (path != null && path.isNotEmpty && !_batchPaths.contains(path)) {
            _batchPaths.add(path);
          }
        }
        _sourceName = '${_batchPaths.length} files selected';
        _sourcePath = _batchPaths.isEmpty ? null : _batchPaths.first;
      } else {
        _batchPaths.clear();
      }
    });
  }

  Future<void> _chooseFromHome() async {
    final files = await MarketingHomeMediaService.listHomeMedia();
    if (!mounted) return;
    if (files.isEmpty) {
      TmgMessenger.info(
        context,
        'No media found in Downloads, Documents, Videos, Pictures or Music.',
      );
      return;
    }
    final multi = _batchMode || _selected.name == 'Merge';
    final checked = <String>{};
    final selected = await showDialog<List<File>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('From Home'),
          content: SizedBox(
            width: 480,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: files.length,
              itemBuilder: (_, index) {
                final file = files[index];
                final name = file.path.split(Platform.pathSeparator).last;
                if (!multi) {
                  return ListTile(
                    leading: const Icon(Icons.perm_media_outlined),
                    title: Text(name, overflow: TextOverflow.ellipsis),
                    subtitle: Text(file.path, overflow: TextOverflow.ellipsis),
                    onTap: () => Navigator.pop(ctx, [file]),
                  );
                }
                return CheckboxListTile(
                  key: Key('studio_home_check_$index'),
                  value: checked.contains(file.path),
                  secondary: const Icon(Icons.perm_media_outlined),
                  title: Text(name, overflow: TextOverflow.ellipsis),
                  subtitle: Text(file.path, overflow: TextOverflow.ellipsis),
                  onChanged: (value) => setDialogState(() {
                    if (value == true) {
                      checked.add(file.path);
                    } else {
                      checked.remove(file.path);
                    }
                  }),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            if (multi)
              FilledButton(
                key: const Key('studio_home_add'),
                onPressed: checked.isEmpty
                    ? null
                    : () => Navigator.pop(
                        ctx,
                        files.where((f) => checked.contains(f.path)).toList(),
                      ),
                child: Text('Add ${checked.length} files'),
              ),
          ],
        ),
      ),
    );
    if (selected == null || selected.isEmpty || !mounted) return;
    setState(() {
      if (multi) {
        for (final file in selected) {
          if (!_batchPaths.contains(file.path)) _batchPaths.add(file.path);
        }
        _sourcePath = _batchPaths.first;
        _sourceName = '${_batchPaths.length} files selected';
      } else {
        _batchPaths.clear();
        _sourcePath = selected.first.path;
        _sourceName = selected.first.path.split(Platform.pathSeparator).last;
      }
    });
  }

  Future<void> _chooseSecondFile() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'mp4',
        'mkv',
        'mov',
        'mp3',
        'wav',
        'gif',
        'jpg',
        'jpeg',
        'png',
        'srt',
      ],
    );
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _secondSourceName = picked.first.name;
      _secondSourcePath = picked.first.path;
    });
  }

  String _cleanOutputPath(String path, String toolSlug, String ext) {
    final dir = _saveDir ?? File(path).parent.path;
    final fileName = path.split(Platform.pathSeparator).last;
    final dot = fileName.lastIndexOf('.');
    final base = dot > 0 ? fileName.substring(0, dot) : fileName;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return '$dir${Platform.pathSeparator}${base}_tmg_${toolSlug}_$stamp.$ext';
  }

  Widget _blurOverlay() {
    return LayoutBuilder(
      builder: (context, c) => Stack(
        children: [
          for (var i = 0; i < _blurBoxes.length; i++)
            Positioned(
              left: _blurBoxes[i][0] * c.maxWidth,
              top: _blurBoxes[i][1] * c.maxHeight,
              width: _blurBoxes[i][2] * c.maxWidth,
              height: _blurBoxes[i][3] * c.maxHeight,
              child: GestureDetector(
                onTap: () => setState(() => _blurSelected = i),
                onPanUpdate: (d) => setState(() {
                  _blurSelected = i;
                  _blurBoxes[i][0] =
                      (_blurBoxes[i][0] + d.delta.dx / c.maxWidth).clamp(
                        0.0,
                        1 - _blurBoxes[i][2],
                      );
                  _blurBoxes[i][1] =
                      (_blurBoxes[i][1] + d.delta.dy / c.maxHeight).clamp(
                        0.0,
                        1 - _blurBoxes[i][3],
                      );
                }),
                child: Container(
                  decoration: BoxDecoration(
                    color: TmgColors.info.withValues(alpha: 0.35),
                    border: Border.all(
                      color: i == _blurSelected
                          ? TmgColors.statusYellow
                          : TmgColors.onBrand,
                      width: 2,
                    ),
                  ),
                  child: Text(
                    'Box ${i + 1}',
                    style: const TextStyle(color: TmgColors.onBrand),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _processWithFfmpeg(String path) async {
    final toolSlug = _selected.name.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '_',
    );
    final isAudioTool = const {
      'Remove noise',
      'Volume & loudness',
      'Remove silence',
      'Vocal remover',
    }.contains(_selected.name);
    final toolName = _selected.name;
    final customName = _outputNameCtrl.text.trim();
    final outputPath = _selected.name == 'Merge' && customName.isNotEmpty
        ? '${_saveDir ?? File(path).parent.path}${Platform.pathSeparator}$customName.mp4'
        : _selected.name == 'Extract frames'
        ? _cleanOutputPath(
            path,
            toolSlug,
            _extractMode == 'single' ? 'jpg' : '%04d.jpg',
          )
        : _cleanOutputPath(
            path,
            toolSlug,
            _selected.name == 'Convert'
                ? _convertFormat
                : isAudioTool
                ? 'mp3'
                : 'mp4',
          );
    if (!MarketingStudioEngineRouter.isDesktop) {
      final user = FirebaseAuth.instance.currentUser;
      final token = await user?.getIdToken() ?? '';
      if (widget.businessId.isEmpty || token.isEmpty) {
        throw StateError(
          'Sign in with your business bundle to process video on phone.',
        );
      }
      final job = StudioJobRequest(
        businessId: widget.businessId,
        tool: StudioToolId.fromLabel(_selected.name),
        inputs: [
          StudioInputAsset(StudioAssetRole.primary, path),
          if (_selected.name == 'Merge')
            for (final c in _batchPaths.where((c) => c != path))
              StudioInputAsset(StudioAssetRole.mergeClip, c),
          if ((_selected.name == 'Background music' ||
                  _selected.name == 'Subtitles') &&
              _secondSourcePath != null)
            StudioInputAsset(
              _selected.name == 'Subtitles'
                  ? StudioAssetRole.subtitle
                  : StudioAssetRole.music,
              _secondSourcePath!,
            ),
          if (_selected.name == 'Overlay' && _logoPath != null)
            StudioInputAsset(StudioAssetRole.logo, _logoPath!),
        ],
      )..validate();
      await MarketingCloudStudioService.runTool(
        businessId: widget.businessId,
        idToken: token,
        tool: _selected.name,
        inputPath: path,
        outputPath: outputPath,
        extraPaths: job.extraPaths,
        options: {
          'startSeconds': int.tryParse(_trimStartCtrl.text) ?? 0,
          'durationSeconds': int.tryParse(_trimDurationCtrl.text) ?? 0,
          'speed': _speed,
          'width': int.parse(_resizePreset.split('x').first),
          'height': int.parse(_resizePreset.split('x').last),
          'compressCrf': (51 - _compressQuality / 100 * 33).round(),
          'compressHeight': _compressHeight,
          'compressH265': _h265,
          'convertFormat': _convertFormat,
          'volumeMode': _volumeMode,
          'volumeDb': _volumeDb,
          'loopMode': _loopMode,
          'loopCount': _loopCount,
          'rotateDegrees': _rotateDegrees,
          'overlayText': _overlayTextCtrl.text.trim().isEmpty
              ? 'TMG'
              : _overlayTextCtrl.text.trim(),
          'logoPosition': _logoPosition,
          'logoScale': 0.2,
          'blurBoxes': _blurBoxes,
          'blurStrength': _blurStrength,
          'blurPixelate': _blurPixelate,
          'cropRatio': _cropRatio,
          'flipHorizontal': _flip,
          'extractAtSeconds': _previewSeconds,
          'musicVolume': _musicVolume,
          'musicFade': _musicFade,
        },
      );
      _lastOutputPath = outputPath;
      final label = StudioHistoryEntry(
        tool: toolName,
        outputPath: outputPath,
        at: DateTime.now(),
      ).encode();
      setState(() {
        _lastResult = _displayOf(label);
        _recentOutputs.insert(0, label);
        _libraryStore.save(List.of(_recentOutputs));
      });
      return;
    }
    final result = await MarketingFfmpegService.run(
      tool: _selected.name,
      inputPath: path,
      outputPath: outputPath,
      secondInputPath: _secondSourcePath,
      inputPaths: _selected.name == 'Merge' ? List.of(_batchPaths) : const [],
      startSeconds: int.tryParse(_trimStartCtrl.text) ?? 0,
      durationSeconds: int.tryParse(_trimDurationCtrl.text) ?? 0,
      speed: _speed,
      width: int.parse(_resizePreset.split('x').first),
      height: int.parse(_resizePreset.split('x').last),
      overlayText: _overlayTextCtrl.text.trim().isEmpty
          ? 'TMG'
          : _overlayTextCtrl.text.trim(),
      blurBoxes: _blurBoxes,
      blurStrength: _blurStrength,
      blurPixelate: _blurPixelate,
      cropRatio: _cropRatio,
      rotateDegrees: _selected.name == 'Crop & rotate' ? _rotateDegrees : 0,
      flipHorizontal: _flip,
      extractEverySeconds: _extractEvery,
      extractAtSeconds: _extractMode == 'single' ? _previewSeconds : -1,
      compressCrf: (51 - _compressQuality / 100 * 33).round(),
      compressHeight: _compressHeight,
      compressH265: _h265,
      targetSizeMb: _compressMode == 'target'
          ? double.tryParse(_targetMbCtrl.text) ?? 0
          : 0,
      level: _level,
      preserveBass: _preserveBass,
      volumeMode: _volumeMode,
      volumeDb: _volumeDb,
      musicVolume: _musicVolume,
      musicFade: _musicFade,
      loopMode: _loopMode,
      loopCount: _loopCount,
      logoPath: _logoPath,
      logoPosition: _logoPosition,
    );
    if (result.exitCode != 0) {
      final lines = result.stderr
          .toString()
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      throw StateError(
        'FFmpeg failed: ${lines.length <= 3 ? lines.join(' ') : lines.sublist(lines.length - 3).join(' ')}',
      );
    }
    _lastOutputPath = outputPath;
    final label = StudioHistoryEntry(
      tool: toolName,
      outputPath: outputPath,
      at: DateTime.now(),
    ).encode();
    setState(() {
      _lastResult = _displayOf(label);
      _recentOutputs.insert(0, label);
      _libraryStore.save(List.of(_recentOutputs));
    });
  }

  Future<void> _processBatch() async {
    setState(() {
      _processing = true;
      _cancelBatch = false;
      _batchProgress = 0;
      _lastResult = 'Added to queue: ${_selected.name}...';
    });
    try {
      if (!_batchMode ||
          _selected.name == 'Merge' ||
          _selected.name == 'Photo collage' ||
          _batchPaths.isEmpty) {
        await _processImageTool();
        return;
      }
      var done = 0;
      for (final path in List.of(_batchPaths)) {
        if (_cancelBatch) {
          setState(() => _lastResult = 'Cancelled after $done files.');
          break;
        }
        await _processImageTool(path);
        done++;
        if (mounted) {
          setState(() {
            _batchProgress = done / _batchPaths.length;
            _lastResult =
                'Batch: $done of ${_batchPaths.length} done. ${_lastResult ?? ''}';
          });
        }
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  String? _pathFromLabel(String item) =>
      StudioHistoryEntry.decode(item).outputPath;
  String _displayOf(String item) => StudioHistoryEntry.decode(item).display;

  Future<void> _openOutput(String item, {bool folder = false}) async {
    final path = _pathFromLabel(item);
    if (path == null) return;
    if (folder) {
      await Process.run('explorer.exe', ['/select,', path]);
    } else {
      await Process.run('cmd', ['/c', 'start', '', path]);
    }
  }

  Future<void> _processImageTool([String? pathOverride]) async {
    final path = pathOverride ?? _sourcePath;
    if (path == null || path.isEmpty) {
      setState(() => _lastResult = 'Choose a file with a local path first.');
      return;
    }
    try {
      final lowerPath = path.toLowerCase();
      final isImageSource =
          lowerPath.endsWith('.jpg') ||
          lowerPath.endsWith('.jpeg') ||
          lowerPath.endsWith('.png');
      const imageTools = {
        'Compress',
        'Convert',
        'Resize for social',
        'Crop & rotate',
        'Blur region',
        'Photo enhance',
        'Photo collage',
        'Overlay',
      };
      if (!isImageSource || !imageTools.contains(_selected.name)) {
        await _processWithFfmpeg(path);
        return;
      }
      final bytes = await File(path).readAsBytes();
      final result = switch (_selected.name) {
        'Compress' => MarketingImageToolService.compress(
          bytes,
          quality: _compressQuality.round(),
        ),
        'Convert' => MarketingImageToolService.convert(
          bytes,
          targetExtension: _convertFormat == 'png' ? 'png' : 'jpg',
        ),
        'Resize for social' => MarketingImageToolService.resizeForSocial(
          bytes,
          targetWidth: int.parse(_resizePreset.split('x').first),
          targetHeight: int.parse(_resizePreset.split('x').last),
        ),
        'Crop & rotate' => MarketingImageToolService.cropAndRotate(
          bytes,
          rotateDegrees: _rotateDegrees,
        ),
        'Blur region' => MarketingImageToolService.blurBoxes(bytes, _blurBoxes),
        'Photo collage' => MarketingImageToolService.collage([
          for (final c in (_batchPaths.isNotEmpty ? _batchPaths : [path]).take(
            4,
          ))
            await File(c).readAsBytes(),
        ]),
        'Photo enhance' || 'Overlay' => MarketingImageToolService.enhance(
          bytes,
          filter: _selected.name == 'Overlay' ? 'none' : _photoFilter,
          brightness: _pBright,
          contrast: _pContrast,
          saturation: _pSat,
          warmth: _pWarm,
          vignette: _pVignette,
          text: _overlayTextCtrl.text,
          logoBytes: _logoPath == null
              ? null
              : await File(_logoPath!).readAsBytes(),
          border: _pBorder ? 40 : 0,
        ),
        _ => throw ArgumentError(
          'Engine not installed yet for ${_selected.name}.',
        ),
      };
      final toolSlug = _selected.name.toLowerCase().replaceAll(
        RegExp(r'[^a-z0-9]+'),
        '_',
      );
      final outputPath = _cleanOutputPath(path, toolSlug, result.extension);
      await File(outputPath).writeAsBytes(result.bytes, flush: true);
      final label = StudioHistoryEntry(
        tool: _selected.name,
        outputPath: outputPath,
        at: DateTime.now(),
      ).encode();
      setState(() {
        _lastResult = _displayOf(label);
        _recentOutputs.insert(0, label);
        _libraryStore.save(List.of(_recentOutputs));
      });
    } catch (e) {
      setState(() {
        _failedCount++;
        _lastResult = 'Failed: $e';
      });
    }
  }

  @override
  void dispose() {
    _trimStartCtrl.dispose();
    _trimDurationCtrl.dispose();
    _overlayTextCtrl.dispose();
    _outputNameCtrl.dispose();
    _librarySearchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String>[];
    for (final tool in studioTools) {
      if (!groups.contains(tool.group)) groups.add(tool.group);
    }

    final narrow = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      appBar: narrow ? AppBar(title: Text('Studio: ${_selected.name}')) : null,
      body: Flex(
        direction: narrow ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: narrow ? double.infinity : 240,
            height: narrow ? 190 : null,
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                const Text(
                  'Studio',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                for (final group in groups) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      group,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  for (final tool in studioTools.where((t) => t.group == group))
                    Tooltip(
                      message: tool.purpose,
                      child: ListTile(
                        key: Key('studio_tool_${tool.name}'),
                        dense: true,
                        leading: Icon(tool.icon, size: 20),
                        title: Text(tool.name, overflow: TextOverflow.ellipsis),
                        selected: tool.name == _selected.name,
                        onTap: () => setState(() {
                          _selected = tool;
                          _tab = 0;
                        }),
                      ),
                    ),
                ],
              ],
            ),
          ),
          narrow ? const Divider(height: 1) : const VerticalDivider(width: 1),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  children: [
                    TextButton(
                      key: const Key('studio_process_tab'),
                      onPressed: () => setState(() => _tab = 0),
                      child: Text(
                        'Process',
                        style: TextStyle(
                          fontWeight: _tab == 0
                              ? FontWeight.w700
                              : FontWeight.w400,
                          decoration: _tab == 0
                              ? TextDecoration.underline
                              : TextDecoration.none,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('studio_library_tab'),
                      onPressed: () => setState(() => _tab = 1),
                      child: Text(
                        'Library',
                        style: TextStyle(
                          fontWeight: _tab == 1
                              ? FontWeight.w700
                              : FontWeight.w400,
                          decoration: _tab == 1
                              ? TextDecoration.underline
                              : TextDecoration.none,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('studio_folders_tab'),
                      onPressed: () => setState(() => _tab = 2),
                      child: Text(
                        'Folders',
                        style: TextStyle(
                          fontWeight: _tab == 2
                              ? FontWeight.w700
                              : FontWeight.w400,
                          decoration: _tab == 2
                              ? TextDecoration.underline
                              : TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: _tab == 0
                      ? _processTab()
                      : _tab == 1
                      ? _libraryTab()
                      : MarketingFoldersTab(
                          onSendToStudio: (paths) => setState(() {
                            _batchPaths
                              ..clear()
                              ..addAll(paths);
                            _batchMode = true;
                            _sourcePath = _batchPaths.isEmpty
                                ? null
                                : _batchPaths.first;
                            _sourceName = _batchPaths.isEmpty
                                ? null
                                : '${_batchPaths.length} files selected';
                            _tab = 0;
                          }),
                          onSendToMerge: (paths) => setState(() {
                            _batchPaths
                              ..clear()
                              ..addAll(paths);
                            _batchMode = false;
                            _selected = studioTools.firstWhere(
                              (tool) => tool.name == 'Merge',
                            );
                            _sourcePath = _batchPaths.first;
                            _sourceName =
                                '${_batchPaths.length} files selected';
                            _tab = 0;
                          }),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _processTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Icon(_selected.icon),
            const SizedBox(width: 8),
            Text(
              _selected.name,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        Text(_selected.purpose),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            const Text('Batch'),
            Switch(
              key: const Key('studio_batch_toggle'),
              value: _batchMode,
              onChanged: (value) => setState(() => _batchMode = value),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          _selected.name == 'Merge'
              ? '1  Files to merge'
              : _batchMode
              ? '1  Files'
              : '1  Source file',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        DropTarget(
          key: const Key('studio_drop_target'),
          onDragEntered: (_) => setState(() => _dragging = true),
          onDragExited: (_) => setState(() => _dragging = false),
          onDragDone: (details) {
            setState(() => _dragging = false);
            _addDroppedPaths([for (final file in details.files) file.path]);
          },
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              border: Border.all(
                color: _dragging ? TmgColors.info : TmgColors.border,
                width: _dragging ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                const Icon(Icons.upload_file, size: 32),
                const SizedBox(height: 8),
                Text(
                  _sourceName ??
                      (_selected.name == 'Merge'
                          ? 'Add clips to merge'
                          : _batchMode
                          ? 'Add files. The settings below apply to every one.'
                          : 'Drag a media file here'),
                ),
                Text(
                  _selected.name == 'Merge'
                      ? 'Drop files here, or add them. They join top to bottom.'
                      : 'Video, audio or GIF: MP4, MKV, MOV, MP3, WAV...',
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('studio_choose_file'),
                      onPressed: _chooseFile,
                      icon: const Icon(Icons.folder_open),
                      label: Text(
                        _batchMode || _selected.name == 'Merge'
                            ? 'Choose files'
                            : 'Choose file',
                      ),
                    ),
                    OutlinedButton(
                      key: const Key('studio_from_home'),
                      onPressed: _chooseFromHome,
                      child: const Text('From Home'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_batchPaths.isNotEmpty) ...[
          Wrap(
            key: const Key('studio_batch_list'),
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _batchPaths.length; i++)
                Chip(
                  avatar: Text('${i + 1}'),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_batchPaths[i].split(Platform.pathSeparator).last),
                      if (_selected.name == 'Merge') ...[
                        IconButton(
                          icon: const Icon(Icons.arrow_upward, size: 16),
                          visualDensity: VisualDensity.compact,
                          onPressed: i == 0
                              ? null
                              : () => setState(() {
                                  final t = _batchPaths[i - 1];
                                  _batchPaths[i - 1] = _batchPaths[i];
                                  _batchPaths[i] = t;
                                  _sourcePath = _batchPaths.first;
                                }),
                        ),
                        IconButton(
                          icon: const Icon(Icons.arrow_downward, size: 16),
                          visualDensity: VisualDensity.compact,
                          onPressed: i == _batchPaths.length - 1
                              ? null
                              : () => setState(() {
                                  final t = _batchPaths[i + 1];
                                  _batchPaths[i + 1] = _batchPaths[i];
                                  _batchPaths[i] = t;
                                  _sourcePath = _batchPaths.first;
                                }),
                        ),
                      ],
                    ],
                  ),
                  onDeleted: () => setState(() {
                    _batchPaths.removeAt(i);
                    _sourceName = _batchPaths.isEmpty
                        ? null
                        : '${_batchPaths.length} files selected';
                    _sourcePath = _batchPaths.isEmpty
                        ? null
                        : _batchPaths.first;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${_batchPaths.length} files. The settings below apply to every one.',
          ),
          const SizedBox(height: 8),
        ],
        if (_sourcePath != null &&
            RegExp(
              r'\.(mp4|mkv|mov|webm|avi)$',
              caseSensitive: false,
            ).hasMatch(_sourcePath!)) ...[
          MarketingVideoPreview(
            path: _sourcePath!,
            onPosition: (d) => _previewSeconds = d.inMilliseconds / 1000,
            overlay: _selected.name == 'Blur region' ? _blurOverlay() : null,
          ),
          const SizedBox(height: 8),
        ],
        FutureBuilder<String?>(
          future: _ffmpegVersion,
          builder: (context, snapshot) {
            final text = snapshot.connectionState != ConnectionState.done
                ? 'Checking FFmpeg...'
                : snapshot.data == null
                ? 'Video engine not found. Photo tools still work.'
                : 'Video engine ready';
            return Text(text, key: const Key('studio_ffmpeg_status'));
          },
        ),
        const SizedBox(height: 8),
        const Icon(Icons.tune, key: Key('studio_configure_icon')),
        const Text(
          '2  Configure',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          _sourceName == null
              ? 'Set options below, then press Process.'
              : 'Settings for ${_selected.name}. Process runs the real engine below.',
        ),
        const SizedBox(height: 8),
        if (true) ...[
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: const Text('Save to'),
            subtitle: Text(_saveDir ?? 'TMG Studio'),
            trailing: TextButton(
              key: const Key('studio_save_to_change'),
              onPressed: () async {
                final dir = await FilePicker.getDirectoryPath();
                if (dir != null && mounted) {
                  setState(() => _saveDir = dir);
                }
              },
              child: const Text('Change'),
            ),
          ),
          TextField(
            key: const Key('studio_output_name'),
            controller: _outputNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Output name: leave blank for automatic',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Trim') ...[
          TextField(
            key: const Key('studio_trim_start'),
            controller: _trimStartCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Start (seconds)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('studio_trim_duration'),
            controller: _trimDurationCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Duration (seconds)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Speed') ...[
          DropdownButton<double>(
            key: const Key('studio_speed'),
            value: _speed,
            items: const [
              DropdownMenuItem(value: 0.25, child: Text('0.25x')),
              DropdownMenuItem(value: 0.5, child: Text('0.5x')),
              DropdownMenuItem(value: 1.0, child: Text('1x')),
              DropdownMenuItem(value: 1.5, child: Text('1.5x')),
              DropdownMenuItem(value: 2.0, child: Text('2x')),
              DropdownMenuItem(value: 4.0, child: Text('4x')),
            ],
            onChanged: (value) => setState(() => _speed = value ?? 1.0),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Resize for social') ...[
          DropdownButton<String>(
            key: const Key('studio_resize_preset'),
            value: _resizePreset,
            items: const [
              DropdownMenuItem(
                value: '1080x1920',
                child: Text('9:16 TikTok / Reels / Shorts'),
              ),
              DropdownMenuItem(value: '1080x1080', child: Text('1:1 Feed')),
              DropdownMenuItem(value: '1920x1080', child: Text('16:9 YouTube')),
            ],
            onChanged: (value) =>
                setState(() => _resizePreset = value ?? '1080x1920'),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Overlay') ...[
          TextField(
            key: const Key('studio_overlay_text'),
            controller: _overlayTextCtrl,
            decoration: const InputDecoration(
              labelText: 'Overlay text',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Background music' ||
            _selected.name == 'Subtitles') ...[
          OutlinedButton.icon(
            key: const Key('studio_choose_second_file'),
            onPressed: _chooseSecondFile,
            icon: const Icon(Icons.library_add_outlined),
            label: Text(
              _secondSourceName == null
                  ? (_selected.name == 'Subtitles'
                        ? 'Choose .srt subtitle file'
                        : 'Choose second file')
                  : 'Second file: $_secondSourceName',
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Photo enhance') ...[
          if (_sourcePath != null &&
              (_sourcePath!.toLowerCase().endsWith('.jpg') ||
                  _sourcePath!.toLowerCase().endsWith('.png') ||
                  _sourcePath!.toLowerCase().endsWith('.jpeg')))
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(_sourcePath!),
                height: 220,
                fit: BoxFit.contain,
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final f in const [
                'auto',
                'vivid',
                'warm',
                'cool',
                'bw',
                'sepia',
                'vintage',
                'drama',
                'none',
              ])
                ChoiceChip(
                  label: Text(f),
                  selected: _photoFilter == f,
                  onSelected: (_) => setState(() => _photoFilter = f),
                ),
            ],
          ),
          for (final (label, value, set)
              in <(String, double, ValueChanged<double>)>[
                ('Brightness', _pBright, (v) => _pBright = v),
                ('Contrast', _pContrast, (v) => _pContrast = v),
                ('Colour', _pSat, (v) => _pSat = v),
                ('Warmth', _pWarm, (v) => _pWarm = v),
              ]) ...[
            Text('$label: ${(value * 100).round()}'),
            Slider(
              value: value,
              min: -0.5,
              max: 0.5,
              onChanged: (v) => setState(() => set(v)),
            ),
          ],
          SwitchListTile(
            title: const Text('Vignette'),
            value: _pVignette,
            onChanged: (v) => setState(() => _pVignette = v),
          ),
          SwitchListTile(
            title: const Text('White frame'),
            value: _pBorder,
            onChanged: (v) => setState(() => _pBorder = v),
          ),
          TextField(
            controller: _overlayTextCtrl,
            decoration: const InputDecoration(
              labelText: 'Caption text on photo (optional)',
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Convert') ...[
          DropdownButton<String>(
            key: const Key('studio_convert_format'),
            value: _convertFormat,
            items: const [
              DropdownMenuItem(value: 'jpg', child: Text('JPG image')),
              DropdownMenuItem(value: 'png', child: Text('PNG image')),
              DropdownMenuItem(value: 'mp4', child: Text('MP4 video')),
              DropdownMenuItem(value: 'mp3', child: Text('MP3 audio only')),
              DropdownMenuItem(value: 'gif', child: Text('GIF animation')),
            ],
            onChanged: (v) => setState(() => _convertFormat = v ?? 'jpg'),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Compress') ...[
          Text('Quality: ${_compressQuality.round()} (lower = smaller)'),
          Slider(
            key: const Key('studio_compress_quality'),
            value: _compressQuality,
            min: 20,
            max: 95,
            divisions: 15,
            onChanged: (v) => setState(() => _compressQuality = v),
          ),
        ],
        if (_selected.name == 'Crop & rotate') ...[
          DropdownButton<int>(
            key: const Key('studio_rotate_degrees'),
            value: _rotateDegrees,
            items: const [
              DropdownMenuItem(value: 90, child: Text('Rotate 90 right')),
              DropdownMenuItem(value: -90, child: Text('Rotate 90 left')),
              DropdownMenuItem(value: 180, child: Text('Rotate 180')),
            ],
            onChanged: (v) => setState(() => _rotateDegrees = v ?? 90),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Blur region') ...[
          DropdownButton<String>(
            key: const Key('studio_blur_preset'),
            value: _blurPreset,
            items: const [
              DropdownMenuItem(value: 'top-left', child: Text('Blur top-left')),
              DropdownMenuItem(
                value: 'top-right',
                child: Text('Blur top-right'),
              ),
              DropdownMenuItem(value: 'center', child: Text('Blur center')),
              DropdownMenuItem(
                value: 'bottom-left',
                child: Text('Blur bottom-left'),
              ),
              DropdownMenuItem(
                value: 'bottom-right',
                child: Text('Blur bottom-right'),
              ),
            ],
            onChanged: (v) => setState(() => _blurPreset = v ?? 'top-left'),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Compress') ...[
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('By quality'),
                selected: _compressMode == 'quality',
                onSelected: (_) => setState(() => _compressMode = 'quality'),
              ),
              ChoiceChip(
                label: const Text('Target size'),
                selected: _compressMode == 'target',
                onSelected: (_) => setState(() => _compressMode = 'target'),
              ),
              ChoiceChip(
                label: const Text('Light'),
                selected: _compressQuality == 85,
                onSelected: (_) => setState(() => _compressQuality = 85),
              ),
              ChoiceChip(
                label: const Text('Balanced'),
                selected: _compressQuality == 70,
                onSelected: (_) => setState(() => _compressQuality = 70),
              ),
              ChoiceChip(
                label: const Text('Strong'),
                selected: _compressQuality == 45,
                onSelected: (_) => setState(() => _compressQuality = 45),
              ),
            ],
          ),
          if (_compressMode == 'target')
            TextField(
              key: const Key('studio_target_mb'),
              controller: _targetMbCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Target size MB',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          Wrap(
            spacing: 8,
            children: [
              for (final h in [0, 1080, 720, 480, 360])
                ChoiceChip(
                  label: Text(h == 0 ? 'Original' : '${h}p'),
                  selected: _compressHeight == h,
                  onSelected: (_) => setState(() => _compressHeight = h),
                ),
            ],
          ),
          SwitchListTile(
            title: const Text('H.265 (smaller, slower)'),
            value: _h265,
            onChanged: (v) => setState(() => _h265 = v),
          ),
        ],
        if (_selected.name == 'Crop & rotate') ...[
          Wrap(
            spacing: 8,
            children: [
              for (final r in [
                (0.0, 'Full'),
                (1.0, '1:1'),
                (16 / 9, '16:9'),
                (9 / 16, '9:16'),
                (4 / 3, '4:3'),
                (3 / 4, '3:4'),
              ])
                ChoiceChip(
                  label: Text(r.$2),
                  selected: _cropRatio == r.$1,
                  onSelected: (_) => setState(() => _cropRatio = r.$1),
                ),
            ],
          ),
          SwitchListTile(
            title: const Text('Flip horizontal'),
            value: _flip,
            onChanged: (v) => setState(() => _flip = v),
          ),
        ],
        if (_selected.name == 'Blur region') ...[
          const Text('Drag box on preview. Tap box to select.'),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('studio_blur_add_box'),
                onPressed: () => setState(() {
                  _blurBoxes.add([0.4, 0.4, 0.3, 0.25]);
                  _blurSelected = _blurBoxes.length - 1;
                }),
                icon: const Icon(Icons.add_box_outlined),
                label: const Text('Add box'),
              ),
              if (_blurBoxes.length > 1)
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _blurBoxes.removeAt(_blurSelected);
                    _blurSelected = 0;
                  }),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete box'),
                ),
              ChoiceChip(
                label: const Text('Blur'),
                selected: !_blurPixelate,
                onSelected: (_) => setState(() => _blurPixelate = false),
              ),
              ChoiceChip(
                label: const Text('Pixelate'),
                selected: _blurPixelate,
                onSelected: (_) => setState(() => _blurPixelate = true),
              ),
            ],
          ),
          Text('Box width: ${(_blurBoxes[_blurSelected][2] * 100).round()}%'),
          Slider(
            value: _blurBoxes[_blurSelected][2],
            min: 0.05,
            max: 1,
            onChanged: (v) => setState(
              () => _blurBoxes[_blurSelected][2] = v.clamp(
                0.05,
                1 - _blurBoxes[_blurSelected][0],
              ),
            ),
          ),
          Text('Box height: ${(_blurBoxes[_blurSelected][3] * 100).round()}%'),
          Slider(
            value: _blurBoxes[_blurSelected][3],
            min: 0.05,
            max: 1,
            onChanged: (v) => setState(
              () => _blurBoxes[_blurSelected][3] = v.clamp(
                0.05,
                1 - _blurBoxes[_blurSelected][1],
              ),
            ),
          ),
          Text('Strength: ${_blurStrength.round()}'),
          Slider(
            value: _blurStrength,
            min: 5,
            max: 50,
            onChanged: (v) => setState(() => _blurStrength = v),
          ),
        ],
        if (_selected.name == 'Extract frames') ...[
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Single frame at preview time'),
                selected: _extractMode == 'single',
                onSelected: (_) => setState(() => _extractMode = 'single'),
              ),
              ChoiceChip(
                label: const Text('Every N seconds'),
                selected: _extractMode == 'every',
                onSelected: (_) => setState(() => _extractMode = 'every'),
              ),
              for (final n in [1.0, 2.0, 3.0, 5.0, 10.0, 30.0])
                ChoiceChip(
                  label: Text('${n.round()}s'),
                  selected: _extractEvery == n,
                  onSelected: (_) => setState(() => _extractEvery = n),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (const {
          'Remove noise',
          'Remove silence',
        }.contains(_selected.name)) ...[
          Wrap(
            spacing: 8,
            children: [
              for (final l
                  in _selected.name == 'Remove noise'
                      ? ['light', 'balanced', 'voice', 'strong']
                      : ['gentle', 'balanced', 'aggressive'])
                ChoiceChip(
                  label: Text(l),
                  selected: _level == l,
                  onSelected: (_) => setState(() => _level = l),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Vocal remover')
          SwitchListTile(
            title: const Text('Preserve bass'),
            value: _preserveBass,
            onChanged: (v) => setState(() => _preserveBass = v),
          ),
        if (_selected.name == 'Volume & loudness') ...[
          Wrap(
            spacing: 8,
            children: [
              for (final m in ['normalize', 'adjust', 'mute'])
                ChoiceChip(
                  label: Text(m),
                  selected: _volumeMode == m,
                  onSelected: (_) => setState(() => _volumeMode = m),
                ),
              for (final l in ['streaming', 'standard', 'broadcast'])
                ChoiceChip(
                  label: Text(l),
                  selected: _level == l,
                  onSelected: (_) => setState(() => _level = l),
                ),
            ],
          ),
          if (_volumeMode == 'adjust') ...[
            Text('Volume: ${_volumeDb.round()} dB'),
            Slider(
              value: _volumeDb,
              min: -20,
              max: 20,
              onChanged: (v) => setState(() => _volumeDb = v),
            ),
          ],
        ],
        if (_selected.name == 'Loop & reverse') ...[
          Wrap(
            spacing: 8,
            children: [
              for (final m in ['loop', 'reverse', 'pingpong'])
                ChoiceChip(
                  label: Text(m),
                  selected: _loopMode == m,
                  onSelected: (_) => setState(() => _loopMode = m),
                ),
              if (_loopMode == 'loop')
                for (final n in [2, 3, 5, 10])
                  ChoiceChip(
                    label: Text('x$n'),
                    selected: _loopCount == n,
                    onSelected: (_) => setState(() => _loopCount = n),
                  ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Remove silence' ||
            _selected.name == 'Volume & loudness') ...[
          OutlinedButton.icon(
            key: const Key('studio_analyze'),
            onPressed: _sourcePath == null
                ? null
                : () async {
                    setState(() => _lastResult = 'Analyzing...');
                    final r = await MarketingFfmpegService.analyze(
                      _sourcePath!,
                      _selected.name == 'Remove silence'
                          ? 'silence'
                          : 'loudness',
                    );
                    if (mounted) setState(() => _lastResult = r);
                  },
            icon: const Icon(Icons.analytics_outlined),
            label: Text(
              _selected.name == 'Remove silence'
                  ? 'Preview silence cuts'
                  : 'Analyze loudness',
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_selected.name == 'Background music') ...[
          Text('Music volume: ${(_musicVolume * 100).round()}%'),
          Slider(
            value: _musicVolume,
            min: 0,
            max: 1,
            onChanged: (v) => setState(() => _musicVolume = v),
          ),
          SwitchListTile(
            title: const Text('Fade in / out'),
            value: _musicFade,
            onChanged: (v) => setState(() => _musicFade = v),
          ),
        ],
        if (_selected.name == 'Overlay') ...[
          OutlinedButton.icon(
            key: const Key('studio_choose_logo'),
            onPressed: () async {
              final picked = await FilePicker.pickFiles(
                type: FileType.custom,
                allowedExtensions: const ['png', 'jpg', 'jpeg'],
              );
              if (picked.isNotEmpty && mounted) {
                setState(() => _logoPath = picked.first.path);
              }
            },
            icon: const Icon(Icons.image_outlined),
            label: Text(
              _logoPath == null
                  ? 'Choose logo (optional)'
                  : 'Logo: ${_logoPath!.split(Platform.pathSeparator).last}',
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final pos in [
                'top-left',
                'top-right',
                'center',
                'bottom-left',
                'bottom-right',
              ])
                ChoiceChip(
                  label: Text(pos),
                  selected: _logoPosition == pos,
                  onSelected: (_) => setState(() => _logoPosition = pos),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('studio_preset_save'),
              onPressed: () => setState(() {
                _presets[_selected.name] = {
                  'quality': _compressQuality,
                  'speed': _speed,
                  'level': _level,
                  'format': _convertFormat,
                  'resize': _resizePreset,
                  'blurStrength': _blurStrength,
                  'rotate': _rotateDegrees,
                  'blurPreset': _blurPreset,
                  'blurPixelate': _blurPixelate,
                  'cropRatio': _cropRatio,
                  'flip': _flip,
                  'extractMode': _extractMode,
                  'extractEvery': _extractEvery,
                  'compressMode': _compressMode,
                  'compressHeight': _compressHeight,
                  'h265': _h265,
                  'preserveBass': _preserveBass,
                  'volumeMode': _volumeMode,
                  'volumeDb': _volumeDb,
                  'musicVolume': _musicVolume,
                  'musicFade': _musicFade,
                  'loopMode': _loopMode,
                  'loopCount': _loopCount,
                  'logoPosition': _logoPosition,
                  'photoFilter': _photoFilter,
                  'pBright': _pBright,
                  'pContrast': _pContrast,
                  'pSat': _pSat,
                  'pWarm': _pWarm,
                  'pVignette': _pVignette,
                  'pBorder': _pBorder,
                  'trimStart': _trimStartCtrl.text,
                  'trimDuration': _trimDurationCtrl.text,
                  'overlayText': _overlayTextCtrl.text,
                  'targetMb': _targetMbCtrl.text,
                  'logoPath': _logoPath ?? '',
                  'secondPath': _secondSourcePath ?? '',
                };
                _lastResult = 'Preset saved for ${_selected.name}';
                _libraryStore.savePresets(_presets);
              }),
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Save preset'),
            ),
            if (_presets.containsKey(_selected.name))
              OutlinedButton.icon(
                key: const Key('studio_preset_apply'),
                onPressed: () => setState(() {
                  final p = _presets[_selected.name]!;
                  _compressQuality = p['quality'] as double;
                  _speed = p['speed'] as double;
                  _level = p['level'] as String;
                  _convertFormat = p['format'] as String;
                  _resizePreset = p['resize'] as String;
                  _blurStrength = p['blurStrength'] as double;
                  _rotateDegrees = p['rotate'] as int;
                  _blurPreset = p['blurPreset'] as String;
                  _blurPixelate = p['blurPixelate'] as bool;
                  _cropRatio = p['cropRatio'] as double;
                  _flip = p['flip'] as bool;
                  _extractMode = p['extractMode'] as String;
                  _extractEvery = p['extractEvery'] as double;
                  _compressMode = p['compressMode'] as String;
                  _compressHeight = p['compressHeight'] as int;
                  _h265 = p['h265'] as bool;
                  _preserveBass = p['preserveBass'] as bool;
                  _volumeMode = p['volumeMode'] as String;
                  _volumeDb = p['volumeDb'] as double;
                  _musicVolume = p['musicVolume'] as double;
                  _musicFade = p['musicFade'] as bool;
                  _loopMode = p['loopMode'] as String;
                  _loopCount = p['loopCount'] as int;
                  _logoPosition = p['logoPosition'] as String;
                  _photoFilter = p['photoFilter'] as String;
                  _pBright = p['pBright'] as double;
                  _pContrast = p['pContrast'] as double;
                  _pSat = p['pSat'] as double;
                  _pWarm = p['pWarm'] as double;
                  _pVignette = p['pVignette'] as bool;
                  _pBorder = p['pBorder'] as bool;
                  _trimStartCtrl.text = p['trimStart'] as String;
                  _trimDurationCtrl.text = p['trimDuration'] as String;
                  _overlayTextCtrl.text = p['overlayText'] as String;
                  _targetMbCtrl.text = p['targetMb'] as String;
                  _logoPath = (p['logoPath'] as String).isEmpty
                      ? null
                      : p['logoPath'] as String;
                  _secondSourcePath = (p['secondPath'] as String).isEmpty
                      ? null
                      : p['secondPath'] as String;
                  _secondSourceName = _secondSourcePath
                      ?.split(Platform.pathSeparator)
                      .last;
                }),
                icon: const Icon(Icons.bookmark_outlined),
                label: const Text('Apply preset'),
              ),
            if (_processing)
              OutlinedButton.icon(
                key: const Key('studio_cancel'),
                onPressed: () {
                  MarketingFfmpegService.cancelActive();
                  setState(() {
                    _cancelBatch = true;
                    _lastResult = 'Cancelling...';
                  });
                },
                icon: const Icon(Icons.close),
                label: const Text('Cancel'),
              ),
          ],
        ),
        if (_processing) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
            key: const Key('studio_progress'),
            value: _batchProgress > 0 ? _batchProgress : null,
          ),
        ],
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('studio_process_button'),
          onPressed: _sourceName == null || _processing ? null : _processBatch,
          icon: const Icon(Icons.play_arrow),
          label: Text(
            _processing ? 'Processing...' : 'Process ${_selected.name}',
          ),
        ),
        if (_lastResult != null) ...[
          const SizedBox(height: 8),
          Text(_lastResult!, key: const Key('studio_last_result')),
          if (_lastOutputPath != null)
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _saveLastToGallery,
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Save to Gallery'),
                ),
                OutlinedButton.icon(
                  onPressed: _shareLastOutput,
                  icon: const Icon(Icons.share),
                  label: const Text('Share'),
                ),
              ],
            ),
        ],
        const SizedBox(height: 16),
        Text(
          _selected.name == 'Merge' ? '2  Recent' : '3  Recent',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        if (_recentOutputs.isEmpty)
          const Text(
            'Processed files appear here, separate from Home downloads.',
          )
        else
          Column(
            key: const Key('studio_recent_list'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in _recentOutputs)
                ListTile(
                  dense: true,
                  title: Text(_displayOf(item)),
                  trailing: Wrap(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.open_in_new),
                        tooltip: 'Open file',
                        onPressed: () => _openOutput(item),
                      ),
                      IconButton(
                        icon: const Icon(Icons.folder_open),
                        tooltip: 'Open folder',
                        onPressed: () => _openOutput(item, folder: true),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _shareLastOutput() async {
    final path = _lastOutputPath;
    if (path == null || !File(path).existsSync()) return;
    await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
  }

  Future<void> _saveLastToGallery() async {
    final path = _lastOutputPath;
    if (path == null || !File(path).existsSync()) return;
    try {
      final lower = path.toLowerCase();
      if (lower.endsWith('.mp4') ||
          lower.endsWith('.mov') ||
          lower.endsWith('.webm')) {
        await Gal.putVideo(path, album: 'TMG Studio');
      } else if (lower.endsWith('.png') ||
          lower.endsWith('.jpg') ||
          lower.endsWith('.jpeg') ||
          lower.endsWith('.webp')) {
        await Gal.putImage(path, album: 'TMG Studio');
      } else {
        await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
        return;
      }
      if (mounted) {
        setState(() => _lastResult = 'Saved to Gallery (TMG Studio album)');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _lastResult = 'Gallery save failed: $e');
      }
    }
  }

  List<String> get _filteredOutputs {
    final query = _librarySearchCtrl.text.trim().toLowerCase();
    if (query.isEmpty) return _recentOutputs;
    return _recentOutputs
        .where((item) => _displayOf(item).toLowerCase().contains(query))
        .toList();
  }

  Map<String, List<String>> get _groupedOutputs {
    final groups = <String, List<String>>{};
    for (final item in _filteredOutputs) {
      final key = switch (_libraryGroup) {
        'Tool' => StudioHistoryEntry.decode(item).tool,
        'Type' =>
          item.contains('.')
              ? item.split('.').last.split(' ').first.toUpperCase()
              : 'FILE',
        _ => 'Recent',
      };
      groups.putIfAbsent(key, () => []).add(item);
    }
    return groups;
  }

  Widget _libraryTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text('All ${_recentOutputs.length}')),
              Chip(label: Text('Completed ${_recentOutputs.length}')),
              Chip(label: Text('Failed $_failedCount')),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              DropdownButton<String>(
                key: const Key('studio_library_group'),
                value: _libraryGroup,
                items: const [
                  DropdownMenuItem(value: 'Tool', child: Text('Group: Tool')),
                  DropdownMenuItem(value: 'Date', child: Text('Group: Date')),
                  DropdownMenuItem(value: 'Type', child: Text('Group: Type')),
                ],
                onChanged: (value) =>
                    setState(() => _libraryGroup = value ?? 'Date'),
              ),
            ],
          ),
          TextField(
            key: const Key('studio_library_search'),
            controller: _librarySearchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search ${_recentOutputs.length} files...',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          Expanded(
            child: _recentOutputs.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.video_library_outlined, size: 40),
                        SizedBox(height: 8),
                        Text('No files yet'),
                        Text(
                          'Processed files appear here, separate from Home downloads.',
                        ),
                      ],
                    ),
                  )
                : ListView(
                    key: const Key('studio_library_list'),
                    children: [
                      for (final group in _groupedOutputs.entries) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: Text(
                            group.key,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        for (final item in group.value)
                          ListTile(
                            leading: const Icon(Icons.check_circle_outline),
                            title: Text(_displayOf(item)),
                            trailing: Wrap(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.open_in_new),
                                  tooltip: 'Open file',
                                  onPressed: () => _openOutput(item),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.folder_open),
                                  tooltip: 'Open folder',
                                  onPressed: () =>
                                      _openOutput(item, folder: true),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: 'Remove from list',
                                  onPressed: () => setState(() {
                                    _recentOutputs.remove(item);
                                    _libraryStore.save(List.of(_recentOutputs));
                                  }),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
