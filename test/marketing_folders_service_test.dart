import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_folders_service.dart';

void main() {
  test('listFolder returns folders and media only', () async {
    final dir = await Directory.systemTemp.createTemp('tmg_folders_');
    addTearDown(() => dir.delete(recursive: true));
    await Directory('${dir.path}${Platform.pathSeparator}Campaigns').create();
    await File('${dir.path}${Platform.pathSeparator}promo.mp4')
        .writeAsBytes([1, 2, 3]);
    await File('${dir.path}${Platform.pathSeparator}notes.txt')
        .writeAsString('x');
    final entries = await MarketingFoldersService.listFolder(dir);
    expect(entries.map((e) => e.name), containsAll(['Campaigns', 'promo.mp4']));
    expect(entries.map((e) => e.name), isNot(contains('notes.txt')));
  });

  test('filterSort searches and sorts by name', () {
    final now = DateTime(2026);
    final entries = [
      MarketingFolderEntry(
        path: 'b.mp4',
        name: 'b.mp4',
        isFolder: false,
        sizeBytes: 2,
        modified: now,
      ),
      MarketingFolderEntry(
        path: 'a.mp4',
        name: 'a.mp4',
        isFolder: false,
        sizeBytes: 1,
        modified: now,
      ),
    ];
    final result = MarketingFoldersService.filterSort(
      entries,
      '.mp4',
      MarketingFolderSort.name,
    );
    expect(result.map((e) => e.name), ['a.mp4', 'b.mp4']);
  });
  test('copyFilesInto copies and avoids overwrite', () async {
    final dir = await Directory.systemTemp.createTemp('tmg_copy_');
    addTearDown(() => dir.delete(recursive: true));
    final source = File('${dir.path}${Platform.pathSeparator}promo.jpg');
    await source.writeAsBytes([9]);
    final targetDir = Directory('${dir.path}${Platform.pathSeparator}out');
    final first = await MarketingFoldersService.copyFilesInto([
      source.path,
    ], targetDir);
    final second = await MarketingFoldersService.copyFilesInto([
      source.path,
    ], targetDir);
    expect(first.single, endsWith('promo.jpg'));
    expect(second.single, endsWith('promo_1.jpg'));
  });
}
