import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/application/sync_runner.dart';
import 'package:moodiary_sync/src/data/model/sync_event.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_logger.dart';

import '../sync_test_harness.dart';

void main() {
  late SyncTestEnv env;
  late SyncLogger logger;
  late FakeRemoteBackend backend;
  late SyncController runner;
  SyncStatus status() => env.container.read(syncControllerProvider);
  Future<SyncOutcome?> run(
    SyncDirection direction, {
    required SyncTrigger trigger,
  }) => env.guard.tryWithOperation(
    (op) => runner.run(op, backend, direction, trigger),
  );
  Future<String?> probe() =>
      env.guard.tryWithOperation<String?>((op) => runner.probe(op, backend));

  setUpAll(() {
    final root = Directory.systemTemp.createTempSync('sync-runner-');
    PlatformService.get()
      ..applicationSupportPath = root.path
      ..applicationCachePath = root.path;
    addTearDown(() => root.deleteSync(recursive: true));
  });
  setUp(() async {
    backend = FakeRemoteBackend();
    env = await setUpSyncEnv(activeBackend: backend);
    logger = env.logger;
    runner = env.container.read(syncControllerProvider.notifier);
  });

  tearDown(tearDownSyncEnv);

  test('空远端 push：跑完 → 空闲，last 为 upToDate，健康可达', () async {
    final seen = <bool>[];
    env.container.listen(
      syncControllerProvider,
      (_, next) => seen.add(next.running != null),
    );

    final outcome = await run(.push, trigger: .close);

    expect(outcome, isNotNull);
    expect(outcome!.kind, SyncOutcomeKind.upToDate);
    expect(outcome.trigger, SyncTrigger.close);
    expect(status().running != null, isFalse);
    expect(status().last?.outcome, same(outcome));
    expect(status().health, SyncHealth.reachable);
    expect(seen.first, isTrue);
    expect(seen.last, isFalse);
  });

  test('网络类错误 → failed，health=unreachable，边沿只记一条 warn', () async {
    backend.beforeOp = (op, key) {
      throw const SyncException('[network] boom', kind: .network);
    };
    final events = <SyncEvent>[];
    final sub = logger.events.listen(events.add);
    addTearDown(sub.cancel);

    final first = await run(.sync, trigger: .poll);
    final second = await run(.sync, trigger: .poll);

    expect(first!.kind, SyncOutcomeKind.failed);
    expect(second!.kind, SyncOutcomeKind.failed);
    expect(status().health, SyncHealth.unreachable);
    expect(status().healthSince, isNotNull);
    await pumpEventQueue();
    final edges = events.where(
      (e) => e.kind == .manifestRead && e.reason == .probeFailed,
    );
    expect(edges.length, 1, reason: '重复失败不刷屏');
  });

  test('鉴权错误 → authFailed；恢复后回到 reachable 并记 recovered', () async {
    backend.beforeOp = (op, key) {
      throw const SyncException('[auth] 401', kind: .auth);
    };
    final events = <SyncEvent>[];
    final sub = logger.events.listen(events.add);
    addTearDown(sub.cancel);

    await run(.sync, trigger: .manual);
    expect(status().health, SyncHealth.authFailed);

    backend.beforeOp = null;
    await run(.sync, trigger: .manual);
    expect(status().health, SyncHealth.reachable);
    await pumpEventQueue();
    expect(events.any((e) => e.reason == .recovered), isTrue);
  });

  test('远端活着的失败（锁 / 竞争）不动健康态', () async {
    await run(.push, trigger: .manual);
    backend.beforeOp = (op, key) {
      throw const SyncException('locked', kind: .locked);
    };
    final outcome = await run(.sync, trigger: .poll);
    expect(outcome!.kind, SyncOutcomeKind.failed);
    expect(status().health, SyncHealth.reachable);
  });

  test('probe：失败一律算不可达（哪怕 kind 未知），成功回到可达', () async {
    backend.beforeOp = (op, key) {
      throw const SyncException('untagged');
    };
    await expectLater(probe(), throwsA(isA<SyncException>()));
    expect(status().health, SyncHealth.unreachable);

    backend.beforeOp = null;
    expect(await probe(), isNull);
    expect(status().health, SyncHealth.reachable);
  });

  test('已在跑时再调 run 返回 null，不打断进行中的那次', () async {
    final release = Completer<bool>();
    final first = runner.sync(prepare: (_, _) => release.future);
    expect(await run(.push, trigger: .change), isNull);
    final settings = env.container.read(
      activeSyncProviderTypeProvider.notifier,
    );
    expect(await settings.saveOptions(.s3, ['blocked']), isFalse);
    expect(await settings.clearOptions(.webdav), isFalse);
    expect(settings.select(.s3), isFalse);
    release.complete(true);
    expect((await first)!.kind, SyncOutcomeKind.upToDate);
  });

  test(
    'stopping the current push does not cancel the following push',
    () async {
      final first = runner.push();
      runner.stop();
      expect((await first)?.kind, SyncOutcomeKind.stopped);
      expect((await runner.push())?.kind, SyncOutcomeKind.upToDate);
    },
  );

  test('resetHealth 回到 unknown 并清明细', () async {
    backend.beforeOp = (op, key) {
      throw const SyncException('[server] 503', kind: .server);
    };
    await run(.sync, trigger: .poll);
    expect(status().healthDetail, isNotNull);
    runner.resetHealth();
    expect(status().health, SyncHealth.unknown);
    expect(status().healthDetail, isNull);
  });

  test('SyncStatus / SyncActivity 值相等，且 SyncOutcome 保持引用相等', () {
    final startedAt = DateTime(2026, 4, 1, 12);
    final activityA = SyncActivity(
      trigger: .manual,
      direction: .sync,
      startedAt: startedAt,
      backendName: 'WebDAV',
    );
    final activityB = SyncActivity(
      trigger: .manual,
      direction: .sync,
      startedAt: DateTime(2026, 4, 1, 12),
      backendName: 'WebDAV',
    );
    expect(activityA, equals(activityB));
    expect(activityA.hashCode, equals(activityB.hashCode));

    final outcome1 = SyncOutcome(
      at: startedAt,
      trigger: .manual,
      direction: .sync,
      kind: .upToDate,
      elapsed: Duration.zero,
    );
    final outcome2 = SyncOutcome(
      at: startedAt,
      trigger: .manual,
      direction: .sync,
      kind: .upToDate,
      elapsed: Duration.zero,
    );
    expect(outcome1, isNot(equals(outcome2)));

    final statusA = SyncStatus(
      running: activityA,
      stopping: true,
      last: (outcome: outcome1, bannerDismissed: false),
      health: .reachable,
      healthSince: startedAt,
      healthDetail: 'ok',
    );
    final statusB = SyncStatus(
      running: activityB,
      stopping: true,
      last: (outcome: outcome1, bannerDismissed: false),
      health: .reachable,
      healthSince: DateTime(2026, 4, 1, 12),
      healthDetail: 'ok',
    );
    final statusDifferentRun = statusA.copyWith(
      last: (outcome: outcome2, bannerDismissed: false),
    );

    expect(statusA, equals(statusB));
    expect(statusA.hashCode, equals(statusB.hashCode));
    expect(statusA.isRunning, isTrue);
    expect(statusA.copyWith(running: null).isRunning, isFalse);
    expect(statusA, isNot(equals(statusDifferentRun)));
  });

  test('相同健康状态重复 probe 不触发多余通知，并保留 healthSince 与既有 detail', () async {
    var notifications = 0;
    env.container.listen(syncControllerProvider, (_, _) => notifications++);

    await probe();
    expect(status().health, SyncHealth.reachable);
    final reachableSince = status().healthSince;
    expect(reachableSince, isNotNull);
    expect(notifications, 1);

    await Future<void>.delayed(const Duration(milliseconds: 5));
    await probe();
    expect(status().health, SyncHealth.reachable);
    expect(status().healthSince, equals(reachableSince));
    expect(notifications, 1, reason: '重复 reachable probe 状态未变化，不应重复通知');

    backend.beforeOp = (op, key) {
      throw const SyncException('[network] timeout', kind: .network);
    };
    await expectLater(probe(), throwsA(isA<SyncException>()));
    expect(status().health, SyncHealth.unreachable);
    expect(status().healthDetail, 'timeout');
    final unreachableSince = status().healthSince;
    expect(unreachableSince, isNotNull);
    expect(notifications, 2);

    await Future<void>.delayed(const Duration(milliseconds: 5));
    await expectLater(probe(), throwsA(isA<SyncException>()));
    expect(status().health, SyncHealth.unreachable);
    expect(status().healthDetail, 'timeout');
    expect(status().healthSince, equals(unreachableSince));
    expect(
      notifications,
      2,
      reason: '相同 health 与 detail 重复失败不触发通知且保留 healthSince',
    );

    runner.markUnreachable();
    expect(status().healthSince, equals(unreachableSince));
    expect(status().healthDetail, 'timeout');
    expect(notifications, 2);

    backend.beforeOp = (op, key) {
      throw const SyncException('[network] dns failed', kind: .network);
    };
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await expectLater(probe(), throwsA(isA<SyncException>()));
    expect(status().health, SyncHealth.unreachable);
    expect(status().healthDetail, 'dns failed');
    expect(status().healthSince, equals(unreachableSince));
    expect(notifications, 3);

    backend.beforeOp = null;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await probe();
    expect(status().health, SyncHealth.reachable);
    expect(status().healthDetail, isNull);
    expect(status().healthSince, isNot(equals(unreachableSince)));
    expect(notifications, 4);
  });
}
