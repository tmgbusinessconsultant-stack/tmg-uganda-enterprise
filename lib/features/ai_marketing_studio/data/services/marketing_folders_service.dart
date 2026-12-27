import 'dart:io';

import 'marketing_home_media_service.dart';

enum MarketingFolderSort { recent, name, largest }

class MarketingFolderEntry {
  final String path;
  final String name;
  final bool isFolder;
  final int sizeBytes;
  final DateTime modified;
  const MarketingFolderEntry({
    required this.path,
    required this.name,
    required this.isFolder,
    required this.sizeBytes,
    required this.modified,
  });
}

class MarketingFoldersService {
  static String baseName(String path) =>
      path.split(RegExp(r'[\\/]')).where((e) => e.isNotEmpty).lastOrNull ??
      path;

  static Future<List<MarketingFolderEntry>> listFolder(Directory folder) async {
    final entries = <MarketingFolderEntry>[];
    if (!await folder.exists()) return entries;
    await for (final entity in folder.list(followLinks: false)) {
      try {
        final stat = await entity.stat();
        if (entity is Directory) {
          entries.add(
            MarketingFolderEntry(
              path: entity.path,
              name: baseName(entity.path),
              isFolder: true,
              sizeBytes: 0,
              modified: stat.modified,
            ),
          );
        } else if (entity is File &&
            MarketingHomeMediaService.isMediaFile(entity.path)) {
          entries.add(
            MarketingFolderEntry(
              path: entity.path,
              name: baseName(entity.path),
              isFolder: false,
              sizeBytes: stat.size,
              modified: stat.modified,
            ),
          );
        }
      } catch (_) {}
    }
    return entries;
  }

  static Future<List<String>> copyFilesInto(
    List<String> paths,
    Directory folder,
  ) async {
    await folder.create(recursive: true);
    final copied = <String>[];
    for (final path in paths) {
      final source = File(path);
      if (!await source.exists()) continue;
      final name = baseName(path);
      final dot = name.lastIndexOf('.');
      final stem = dot > 0 ? name.substring(0, dot) : name;
      final ext = dot > 0 ? name.substring(dot) : '';
      var target = File('${folder.path}${Platform.pathSeparator}$name');
      var suffix = 1;
      while (await target.exists()) {
        if (target.path == source.path) break;
        target = File(
          '${folder.path}${Platform.pathSeparator}${stem}_$suffix$ext',
        );
        suffix++;
      }
      if (target.path != source.path) {
        await source.copy(target.path);
      }
      copied.add(target.path);
    }
    return copied;
  }

  static List<MarketingFolderEntry> filterSort(
    List<MarketingFolderEntry> entries,
    String query,
    MarketingFolderSort sort,
  ) {
    final q = query.trim().toLowerCase();
    final result = entries
        .where((e) => q.isEmpty || e.name.toLowerCase().contains(q))
        .toList();
    result.sort((a, b) {
      if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;
      return switch (sort) {
        MarketingFolderSort.recent => b.modified.compareTo(a.modified),
        MarketingFolderSort.name => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
        MarketingFolderSort.largest => b.sizeBytes.compareTo(a.sizeBytes),
      };
    });
    return result;
  }
}
