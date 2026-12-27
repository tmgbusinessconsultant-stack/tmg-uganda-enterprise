import 'dart:io';

import '../../data/services/marketing_ffmpeg_service.dart';
import '../../data/services/marketing_image_tool_service.dart';
import '../../data/services/marketing_home_media_service.dart';
import '../../data/services/marketing_studio_library_store.dart';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'marketing_folders_tab.dart';
import 'marketing_video_preview.dart';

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
    'SUBTITLES',
    'Subtitles',
    'Edit, add or translate subtitle tracks',
    Icons.subtitles,
    engineReady: true,
  ),
];

class MarketingMediaStudioScreen extends StatefulWidget {
  const MarketingMediaStudioScreen({super.key});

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
  bool _batchMode = false;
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No media found in Downloads, Documents, Videos, Pictures or Music.',
          ),
        ),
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
        ? _cleanOutputPath(path, toolSlug, '%04d.png')
        : _cleanOutputPath(
            path,
            toolSlug,
            _selected.name == 'Convert'
                ? _convertFormat
                : isAudioTool
                ? 'mp3'
                : 'mp4',
          );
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
    final label = '$toolName: saved to $outputPath';
    setState(() {
      _lastResult = label;
      _recentOutputs.insert(0, label);
      _libraryStore.save(List.of(_recentOutputs));
    });
  }

  Future<void> _processBatch() async {
    if (!_batchMode || _selected.name == 'Merge' || _batchPaths.isEmpty) {
      await _processImageTool();
      return;
    }
    var done = 0;
    for (final path in List.of(_batchPaths)) {
      await _processImageTool(path);
      done++;
      if (mounted) {
        setState(
          () => _lastResult =
              'Batch: $done of ${_batchPaths.length} done. ${_lastResult ?? ''}',
        );
      }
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
        'Blur region' => MarketingImageToolService.blurRegion(
          bytes,
          x: 0,
          y: 0,
          width: 200,
          height: 200,
          preset: _blurPreset,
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
      final label =
          '${_selected.name}: ${result.width}x${result.height} ${result.extension.toUpperCase()}, ${result.bytes.length} bytes, saved to $outputPath';
      setState(() {
        _lastResult = label;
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

    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 720 ? 150 : 240,
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                const Text(
                  'Studio',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                for (final group in groups) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      group,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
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
          const VerticalDivider(width: 1),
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
                              ? FontWeight.bold
                              : FontWeight.normal,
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
                              ? FontWeight.bold
                              : FontWeight.normal,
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
                              ? FontWeight.bold
                              : FontWeight.normal,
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
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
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
          style: TextStyle(fontWeight: FontWeight.bold),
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
                color: _dragging ? Colors.blue : Colors.grey.shade300,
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
              for (final path in _batchPaths)
                Chip(
                  label: Text(path.split(Platform.pathSeparator).last),
                  onDeleted: () => setState(() {
                    _batchPaths.remove(path);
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
          MarketingVideoPreview(path: _sourcePath!),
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
          style: TextStyle(fontWeight: FontWeight.bold),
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
        FilledButton.icon(
          key: const Key('studio_process_button'),
          onPressed: _sourceName == null ? null : _processBatch,
          icon: const Icon(Icons.play_arrow),
          label: Text('Process ${_selected.name}'),
        ),
        if (_lastResult != null) ...[
          const SizedBox(height: 8),
          Text(_lastResult!, key: const Key('studio_last_result')),
        ],
        const SizedBox(height: 16),
        Text(
          _selected.name == 'Merge' ? '2  Recent' : '3  Recent',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        if (_recentOutputs.isEmpty)
          const Text(
            'Processed files appear here, separate from Home downloads.',
          )
        else
          Column(
            key: const Key('studio_recent_list'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final item in _recentOutputs) Text(item)],
          ),
      ],
    );
  }

  List<String> get _filteredOutputs {
    final query = _librarySearchCtrl.text.trim().toLowerCase();
    if (query.isEmpty) return _recentOutputs;
    return _recentOutputs
        .where((item) => item.toLowerCase().contains(query))
        .toList();
  }

  Map<String, List<String>> get _groupedOutputs {
    final groups = <String, List<String>>{};
    for (final item in _filteredOutputs) {
      final key = switch (_libraryGroup) {
        'Tool' => item.split(':').first.trim(),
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
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        for (final item in group.value)
                          ListTile(
                            leading: const Icon(Icons.check_circle_outline),
                            title: Text(item),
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
