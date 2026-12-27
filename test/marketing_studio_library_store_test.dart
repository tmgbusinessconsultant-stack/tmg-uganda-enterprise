import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_studio_library_store.dart';

void main() {
  test('STUDIO-010 library persists across reload', () async {
    final dir = Directory.systemTemp.createTempSync('tmg_studio_lib_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/library.json');

    final store = MarketingStudioLibraryStore(file);
    expect(await store.load(), isEmpty);

    await store.add('Compress: saved to a.mp4');
    await store.add('Trim: saved to b.mp4');

    final reloaded = MarketingStudioLibraryStore(file);
    expect(await reloaded.load(), [
      'Trim: saved to b.mp4',
      'Compress: saved to a.mp4',
    ]);
  });
}
