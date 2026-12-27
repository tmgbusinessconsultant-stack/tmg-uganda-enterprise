import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/services/marketing_folders_service.dart';
import '../../data/services/marketing_home_media_service.dart';

class MarketingFoldersTab extends StatefulWidget {
  final ValueChanged<List<String>> onSendToStudio;
  const MarketingFoldersTab({super.key, required this.onSendToStudio});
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

  @override
  Widget build(BuildContext context) {
    final roots = MarketingHomeMediaService.homeFolders();
    final visible = MarketingFoldersService.filterSort(_entries, _query, _sort);
    return Column(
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
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
              onPressed: _current == null ? null : () => _open(_current!),
            ),
          ],
        ),
        if (_current != null)
          Text(_current!.path, maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : visible.isEmpty
              ? const Center(child: Text('No media in this location'))
              : ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (_, i) {
                    final e = visible[i];
                    return ListTile(
                      leading: Icon(
                        e.isFolder ? Icons.folder : Icons.perm_media,
                      ),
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
                          : () => setState(
                              () => _selected.contains(e.path)
                                  ? _selected.remove(e.path)
                                  : _selected.add(e.path),
                            ),
                    );
                  },
                ),
        ),
        FilledButton.icon(
          key: const Key('folders_send_studio'),
          icon: const Icon(Icons.auto_fix_high),
          label: Text('Send ${_selected.length} to Studio Batch'),
          onPressed: _selected.isEmpty
              ? null
              : () => widget.onSendToStudio(_selected.toList()),
        ),
      ],
    );
  }
}
