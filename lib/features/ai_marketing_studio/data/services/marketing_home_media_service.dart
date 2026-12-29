import 'dart:io';

import 'package:flutter/foundation.dart';

class MarketingHomeMediaService {
  static const mediaExtensions = {
    '.mp4',
    '.mkv',
    '.mov',
    '.mp3',
    '.wav',
    '.gif',
    '.jpg',
    '.jpeg',
    '.png',
  };

  static List<Directory> homeFolders({Map<String, String>? environment}) {
    if (kIsWeb && environment == null) return [];
    final env = environment ?? Platform.environment;
    final home = env['USERPROFILE'] ?? env['HOME'] ?? '';
    if (home.isEmpty) return [];
    final sep = Platform.pathSeparator;
    return [
      Directory('$home${sep}Downloads'),
      Directory('$home${sep}Documents'),
      Directory('$home${sep}Videos'),
      Directory('$home${sep}Pictures'),
      Directory('$home${sep}Music'),
    ];
  }

  static bool isMediaFile(String path) {
    final lower = path.toLowerCase();
    return mediaExtensions.any(lower.endsWith);
  }

  static Future<List<File>> listHomeMedia({
    List<Directory>? folders,
    int limit = 100,
  }) async {
    final results = <File>[];
    for (final folder in folders ?? homeFolders()) {
      try {
        if (!await folder.exists()) continue;
        await for (final entity in folder.list(followLinks: false)) {
          if (entity is File && isMediaFile(entity.path)) {
            results.add(entity);
            if (results.length >= limit) return results;
          }
        }
      } catch (_) {
        continue;
      }
    }
    return results;
  }
}
