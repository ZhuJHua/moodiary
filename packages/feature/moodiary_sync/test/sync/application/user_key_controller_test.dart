import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_sync/src/application/user_key_controller.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';

import '../sync_test_harness.dart';

void main() {
  tearDown(tearDownSyncEnv);

  test(
    'first status check retries after a short operation overlaps readiness',
    () async {
      final backend = FakeRemoteBackend();
      final env = await setUpSyncEnv(activeBackend: backend);
      await SyncKeyManager.storeDek(List.filled(32, 1));
      env.container.listen(cloudStatusProvider, (_, _) {});
      final operation = env.guard.tryAcquire()!;
      await Future<void>.value();
      expect(backend.ops, isEmpty);
      operation.release();
      await env.container.pump();
      expect(
        (await env.container.read(cloudStatusProvider.future))
            ?.needsLocalPassword,
        isTrue,
      );
    },
  );

  test(
    'opening while busy checks status as soon as the guard is released',
    () async {
      final backend = FakeRemoteBackend();
      final env = await setUpSyncEnv(activeBackend: backend);
      await SyncKeyManager.storeDek(List.filled(32, 1));
      final operation = env.guard.tryAcquire()!;
      env.container.listen(cloudStatusProvider, (_, _) {});
      expect(await env.container.read(cloudStatusProvider.future), isNull);
      expect(backend.ops, isEmpty);
      operation.release();
      await env.container.pump();
      expect(
        (await env.container.read(cloudStatusProvider.future))
            ?.needsLocalPassword,
        isTrue,
      );
    },
  );
}
