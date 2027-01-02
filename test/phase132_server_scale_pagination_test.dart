import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/firebase/firebase_sync_service.dart';

void main() {
  test('clampPageSize enforces 1..100 bounds for paginated queries', () {
    expect(FirebaseSyncService.clampPageSize(-10), 1);
    expect(FirebaseSyncService.clampPageSize(0), 1);
    expect(FirebaseSyncService.clampPageSize(50), 50);
    expect(FirebaseSyncService.clampPageSize(500), 100);
  });

  test(
    'fetchReceiptsPage returns empty page cleanly when Firebase is offline',
    () async {
      final res = await FirebaseSyncService.fetchReceiptsPage(
        businessId: 'biz_scale_test',
        pageSize: 25,
      );
      expect(res.items, isEmpty);
      expect(res.nextCursor, isNull);
    },
  );
}
