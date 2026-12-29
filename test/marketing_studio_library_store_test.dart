import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_studio_library_store.dart';

void main() {
  test('STUDIO-010 library persists across reload', () async {
    SharedPreferences.setMockInitialValues({});
    const store = MarketingStudioLibraryStore();
    expect(await store.load(), isEmpty);
    await store.add('Compress: saved to a.mp4');
    await store.add('Trim: saved to b.mp4');
    const reloaded = MarketingStudioLibraryStore();
    expect(await reloaded.load(), [
      'Trim: saved to b.mp4',
      'Compress: saved to a.mp4',
    ]);
    await store.savePresets({
      'p1': {'speed': 1.5},
    });
    expect((await reloaded.loadPresets())['p1']?['speed'], 1.5);
  });
}
