import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_home_media_service.dart';

void main() {
  test('STUDIO-012 lists only media files from home folders', () async {
    final dir = Directory.systemTemp.createTempSync('tmg_home_media_');
    addTearDown(() => dir.deleteSync(recursive: true));

    File('${dir.path}/clip.mp4').writeAsBytesSync([1]);
    File('${dir.path}/song.mp3').writeAsBytesSync([1]);
    File('${dir.path}/photo.jpg').writeAsBytesSync([1]);
    File('${dir.path}/notes.txt').writeAsBytesSync([1]);

    final files = await MarketingHomeMediaService.listHomeMedia(folders: [dir]);
    final names = files
        .map((f) => f.path.split(Platform.pathSeparator).last)
        .toSet();
    expect(names, {'clip.mp4', 'song.mp3', 'photo.jpg'});
    expect(MarketingHomeMediaService.isMediaFile('a.MOV'), isTrue);
    expect(MarketingHomeMediaService.isMediaFile('a.pdf'), isFalse);
  });
}
