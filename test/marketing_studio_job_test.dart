import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/studio_job.dart';

void main() {
  test('all 18 labels map to typed ids', () {
    expect(StudioToolId.values.length, 18);
    expect(StudioToolId.fromLabel('Blur region'), StudioToolId.blurRegion);
    expect(() => StudioToolId.fromLabel('Nope'), throwsArgumentError);
  });
  test('merge keeps clip order, music requires second file', () {
    final j = StudioJobRequest(
      businessId: 'b1',
      tool: StudioToolId.merge,
      inputs: const [
        StudioInputAsset(StudioAssetRole.primary, 'a.mp4'),
        StudioInputAsset(StudioAssetRole.mergeClip, 'b.mp4'),
        StudioInputAsset(StudioAssetRole.mergeClip, 'c.mp4'),
      ],
    )..validate();
    expect(j.extraPaths, ['b.mp4', 'c.mp4']);
    expect(
      () => StudioJobRequest(
        businessId: 'b1',
        tool: StudioToolId.backgroundMusic,
        inputs: const [StudioInputAsset(StudioAssetRole.primary, 'a.mp4')],
      ).validate(),
      throwsStateError,
    );
  });
}
