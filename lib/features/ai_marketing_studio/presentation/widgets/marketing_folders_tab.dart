// F2 family: docs/families/F2.md
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/services/marketing_folders_service.dart';
import '../../data/services/marketing_home_media_service.dart';

import '../../../../core/theme/app_theme.dart';

class MarketingFoldersTab extends StatefulWidget {
  final ValueChanged<List<String>> onSendToStudio;
  final ValueChanged<List<String>> onSendToMerge;
  const MarketingFoldersTab({
    super.key,
    required this.onSendToStudio,
    required this.onSendToMerge,
  });
  @override
  State<MarketingFoldersTab> createState() => _MarketingFoldersTabState();
}

class _MarketingFoldersTabState extends State<MarketingFoldersTab> {
  Directory? _current;
  List<MarketingFolderEntry> _entries = [];
  final Set<String> _selected = {};
  String _query = '';
  MarketingFolderSort _sort = MarketingFolderSort.recent;
  bool _loading = false;
  bool _grid = false;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    final roots = MarketingHomeMediaService.homeFolders();
    if (roots.isNotEmpty) _open(roots.first);
  }

  Future<void> _open(Directory folder) async {
    setState(() {
      _current = folder;
      _loading = true;
      _selected.clear();
    });
    final entries = await MarketingFoldersService.listFolder(folder);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _newFolder() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New folder'),
        content: TextField(
          key: const Key('folders_new_name'),
          controller: controller,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || _current == null) return;
    await Directory('${_current!.path}${Platform.pathSeparator}$name')
        .create(recursive: true);
    await _open(_current!);
  }

  Future<void> _addDropped(List<String> paths) async {
    if (_current == null) return;
    final media = paths.where(MarketingHomeMediaService.isMediaFile).toList();
    if (media.isEmpty) return;
    await MarketingFoldersService.copyFilesInto(media, _current!);
    await _open(_current!);
  }

  Future<void> _addFiles() async {
    if (_current == null) return;
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'jpg',
        'jpeg',
        'png',
        'webp',
        'gif',
        'bmp',
        'mp4',
        'mov',
        'mkv',
        'webm',
        'mp3',
        'wav',
        'aac',
        'm4a',
      ],
    );
    final paths = picked.map((f) => f.path).whereType<String>().toList();
    if (paths.isEmpty) return;
    await MarketingFoldersService.copyFilesInto(paths, _current!);
    await _open(_current!);
  }

  bool _isImage(String name) {
    final lower = name.toLowerCase();
    return [
      '.jpg',
      '.jpeg',
      '.png',
      '.webp',
      '.gif',
      '.bmp',
    ].any(lower.endsWith);
  }

  Future<void> _preview(MarketingFolderEntry e) async {
    final images = _entries
        .where((x) => !x.isFolder && _isImage(x.name))
        .toList();
    var index = images.indexWhere((x) => x.path == e.path);
    if (index < 0) {
      images.add(e);
      index = images.length - 1;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) {
          final current = images[index];
          return CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
                if (index > 0) setDialogState(() => index--);
              },
              const SingleActivator(LogicalKeyboardKey.arrowRight): () {
                if (index < images.length - 1) setDialogState(() => index++);
              },
            },
            child: Focus(
              autofocus: true,
              child: Dialog(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      title: Text(current.name),
                      subtitle: Text(
                        '${index + 1} / ${images.length}  \u2022  ${(current.sizeBytes / 1024).toStringAsFixed(1)} KB',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: _selected.contains(current.path)
                                ? 'Deselect'
                                : 'Select for Batch / Merge',
                            icon: Icon(
                              _selected.contains(current.path)
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked,
                              color: _selected.contains(current.path)
                                  ? TmgColors.positive
                                  : null,
                            ),
                            onPressed: () {
                              setState(
                                () => _selected.contains(current.path)
                                    ? _selected.remove(current.path)
                                    : _selected.add(current.path),
                              );
                              setDialogState(() {});
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left),
                            onPressed: index > 0
                                ? () => setDialogState(() => index--)
                                : null,
                          ),
                          Expanded(
                            child: InteractiveViewer(
                              child: Image.file(
                                File(current.path),
                                key: ValueKey(current.path),
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right),
                            onPressed: index < images.length - 1
                                ? () => setDialogState(() => index++)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showActions(MarketingFolderEntry e) async {
    final action = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text(e.name),
        children: [
          if (!e.isFolder && _isImage(e.name))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'preview'),
              child: const ListTile(
                leading: Icon(Icons.visibility),
                title: Text('Preview'),
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'open'),
            child: const ListTile(
              leading: Icon(Icons.folder_open),
              title: Text('Open location'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'rename'),
            child: const ListTile(
              leading: Icon(Icons.edit),
              title: Text('Rename'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'delete'),
            child: const ListTile(
              leading: Icon(Icons.delete, color: TmgColors.negative),
              title: Text('Delete'),
            ),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'preview') {
      await _preview(e);
    } else if (action == 'open') {
      await Process.run('explorer.exe', ['/select,${e.path}']);
    } else if (action == 'rename') {
      await _rename(e);
    } else if (action == 'delete') {
      await _delete(e);
    }
  }

  Future<void> _rename(MarketingFolderEntry e) async {
    final controller = TextEditingController(text: e.name);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(
          key: const Key('folders_rename_name'),
          controller: controller,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || name == e.name || _current == null) {
      return;
    }
    final target = '${_current!.path}${Platform.pathSeparator}$name';
    if (e.isFolder) {
      await Directory(e.path).rename(target);
    } else {
      await File(e.path).rename(target);
    }
    await _open(_current!);
  }

  Future<void> _delete(MarketingFolderEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete permanently?'),
        content: Text(e.path),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || _current == null) return;
    if (e.isFolder) {
      await Directory(e.path).delete(recursive: true);
    } else {
      await File(e.path).delete();
    }
    await _open(_current!);
  }

  Widget _thumb(MarketingFolderEntry e, double size) {
    final lower = e.name.toLowerCase();
    final isImage = [
      '.jpg',
      '.jpeg',
      '.png',
      '.webp',
      '.gif',
      '.bmp',
    ].any(lower.endsWith);
    if (!e.isFolder && isImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          File(e.path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: 300,
          errorBuilder: (_, _, _) => Icon(Icons.broken_image, size: size),
        ),
      );
    }
    return Icon(
      e.isFolder
          ? Icons.folder
          : lower.endsWith('.mp3') || lower.endsWith('.wav')
          ? Icons.audiotrack
          : Icons.movie,
      size: size,
    );
  }

  @override
  Widget build(BuildContext context) {
    final roots = MarketingHomeMediaService.homeFolders();
    final visible = MarketingFoldersService.filterSort(_entries, _query, _sort);
    return DropTarget(
      key: const Key('folders_drop_target'),
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: (details) {
        setState(() => _dragging = false);
        _addDropped([for (final file in details.files) file.path]);
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          border: Border.all(
            color: _dragging ? TmgColors.info : TmgColors.transparent,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final root in roots)
                  ChoiceChip(
                    label: Text(MarketingFoldersService.baseName(root.path)),
                    selected: _current?.path == root.path,
                    onSelected: (_) => _open(root),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  key: const Key('folders_up'),
                  tooltip: 'Up one folder',
                  icon: const Icon(Icons.arrow_upward),
                  onPressed:
                      _current == null ||
                          _current!.parent.path == _current!.path
                      ? null
                      : () => _open(_current!.parent),
                ),
                Expanded(
                  child: TextField(
                    key: const Key('folders_search'),
                    decoration: const InputDecoration(
                      labelText: 'Search folders and media',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<MarketingFolderSort>(
                  value: _sort,
                  items: const [
                    DropdownMenuItem(
                      value: MarketingFolderSort.recent,
                      child: Text('Recently modified'),
                    ),
                    DropdownMenuItem(
                      value: MarketingFolderSort.name,
                      child: Text('Name A-Z'),
                    ),
                    DropdownMenuItem(
                      value: MarketingFolderSort.largest,
                      child: Text('Largest first'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _sort = v ?? _sort),
                ),
                IconButton(
                  key: const Key('folders_new'),
                  tooltip: 'Add folder',
                  icon: const Icon(Icons.create_new_folder),
                  onPressed: _newFolder,
                ),
                IconButton(
                  key: const Key('folders_add_files'),
                  tooltip: 'Add files to this folder',
                  icon: const Icon(Icons.note_add),
                  onPressed: _addFiles,
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: _current == null ? null : () => _open(_current!),
                ),
              ],
            ),
            if (_current != null)
              Text(
                _current!.path,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            Row(
              children: [
                Checkbox(
                  key: const Key('folders_select_all'),
                  value:
                      visible.where((e) => !e.isFolder).isNotEmpty &&
                      visible
                          .where((e) => !e.isFolder)
                          .every((e) => _selected.contains(e.path)),
                  onChanged: (v) => setState(() {
                    final media = visible
                        .where((e) => !e.isFolder)
                        .map((e) => e.path);
                    v == true
                        ? _selected.addAll(media)
                        : _selected.removeAll(media);
                  }),
                ),
                const Text('Select all visible media'),
                const Spacer(),
                Text('${_selected.length} selected'),
                IconButton(
                  key: const Key('folders_view_toggle'),
                  tooltip: _grid ? 'List view' : 'Grid view',
                  icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
                  onPressed: () => setState(() => _grid = !_grid),
                ),
              ],
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : visible.isEmpty
                  ? const Center(child: Text('No media in this location'))
                  : _grid
                  ? GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 170,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 0.82,
                          ),
                      itemCount: visible.length,
                      itemBuilder: (_, i) {
                        final e = visible[i];
                        final selected = _selected.contains(e.path);
                        return Card(
                          color: selected
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                          child: InkWell(
                            onLongPress: () => _showActions(e),
                            onTap: e.isFolder
                                ? () => _open(Directory(e.path))
                                : _isImage(e.name)
                                ? () => _preview(e)
                                : () => setState(
                                    () => selected
                                        ? _selected.remove(e.path)
                                        : _selected.add(e.path),
                                  ),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                children: [
                                  Expanded(child: Center(child: _thumb(e, 96))),
                                  Text(
                                    e.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                  if (!e.isFolder)
                                    Checkbox(
                                      value: selected,
                                      onChanged: (v) => setState(
                                        () => v == true
                                            ? _selected.add(e.path)
                                            : _selected.remove(e.path),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  : ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (_, i) {
                        final e = visible[i];
                        return ListTile(
                          onLongPress: () => _showActions(e),
                          leading: _thumb(e, 48),
                          title: Text(e.name),
                          subtitle: Text(
                            e.isFolder
                                ? 'Folder'
                                : '${(e.sizeBytes / 1024).toStringAsFixed(1)} KB',
                          ),
                          trailing: e.isFolder
                              ? const Icon(Icons.chevron_right)
                              : Checkbox(
                                  value: _selected.contains(e.path),
                                  onChanged: (v) => setState(
                                    () => v == true
                                        ? _selected.add(e.path)
                                        : _selected.remove(e.path),
                                  ),
                                ),
                          onTap: e.isFolder
                              ? () => _open(Directory(e.path))
                              : _isImage(e.name)
                              ? () => _preview(e)
                              : () => setState(
                                  () => _selected.contains(e.path)
                                      ? _selected.remove(e.path)
                                      : _selected.add(e.path),
                                ),
                        );
                      },
                    ),
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('folders_send_studio'),
                    icon: const Icon(Icons.auto_fix_high),
                    label: Text('Send ${_selected.length} to Batch'),
                    onPressed: _selected.isEmpty
                        ? null
                        : () => widget.onSendToStudio(_selected.toList()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('folders_send_merge'),
                    icon: const Icon(Icons.call_merge),
                    label: Text('Send ${_selected.length} to Merge'),
                    onPressed: _selected.length < 2
                        ? null
                        : () => widget.onSendToMerge(_selected.toList()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
