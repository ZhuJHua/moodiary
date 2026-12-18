import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

class _Database extends Fake implements MoodiaryDatabase {
  _Database(this.upgradedFrom, {this.nextSceneError});
  @override
  final int? upgradedFrom;
  Object? nextSceneError;
  int sceneMigrations = 0;

  @override
  Future<void> applyLegacyMoodScenes(
    String Function(LegacyMoodScene) label,
  ) async {
    final error = nextSceneError;
    if (error != null) {
      nextSceneError = null;
      throw error;
    }
    sceneMigrations++;
  }
}

class _Diaries extends Fake implements DiaryRepository {
  @override
  Future<bool> hasLegacyFormatDiaries() async => false;

  @override
  Future<ReferencedMedia> collectReferencedMedia() async => (
    images: <String>{},
    audios: <String>{},
    videos: <String>{},
    files: <String>{},
  );
}

class _Fonts extends Fake implements FontRepository {}

class _Index extends Fake implements EmbedIndexService {
  _Index(this.events);
  final List<String> events;

  @override
  Future<int> drain({int? maxDiaries}) async {
    events.add('drain');
    return 0;
  }
}

class _Queue extends Fake implements EmbedQueueWatcher {
  _Queue(this.events);
  final List<String> events;

  @override
  void start() => events.add('queue');
}

void _flushPostFrame() {
  final binding = TestWidgetsFlutterBinding.instance;
  binding.handleBeginFrame(Duration.zero);
  binding.handleDrawFrame();
}

void main() {
  setUp(() {
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(SecureKVStore.resetForTesting);
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    final root = Directory.systemTemp.createTempSync('data-startup-');
    addTearDown(() => root.delete(recursive: true));
    PlatformService.get()
      ..applicationSupportPath = '${root.path}/support'
      ..applicationCachePath = '${root.path}/cache';
    PackageInfo.setMockInitialValues(
      appName: 'Moodiary',
      packageName: 'moodiary',
      version: '3.0.0',
      buildNumber: '100',
      buildSignature: '',
    );
  });
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    MoodiaryKVs.syncPendingLocal.set(false);
    MoodiaryKVs.pendingMoodNotice.set(false);
  });

  for (final (version, recover, dirty, notice) in [
    (null, false, false, false),
    (2, true, true, true),
    (3, false, true, false),
    (4, false, true, false),
  ]) {
    test(
      'upgradedFrom=$version, legacy recovery=$recover starts data once and sets upgrade flags',
      () async {
        final database = _Database(version);
        final diaries = _Diaries();
        final entered = Completer<void>();
        final release = Completer<void>();
        final events = <String>[];
        final container = ProviderContainer.test(
          retry: (_, _) => null,
          overrides: [
            moodiaryDatabaseProvider.overrideWithValue(database),
            diaryRepositoryProvider.overrideWithValue(diaries),
            startupContributionsProvider.overrideWithValue([
              StartupContribution(
                onDataStart: (_) {
                  events.add('initialize');
                  entered.complete();
                  return release.future;
                },
                onStartWatchers: (_) {
                  expect(database.sceneMigrations, 1);
                  expect(MoodiaryKVs.syncPendingLocal.get(), dirty);
                  expect(MoodiaryKVs.pendingMoodNotice.get(), notice);
                  events.add('watcher');
                },
                onMaintenance: (_) => events.add('maintenance'),
              ),
              StartupContribution(
                onDataStart: (_) async => events.add('second'),
                onRestore: (_) async => events.add('restore'),
              ),
            ]),
            embedIndexServiceProvider.overrideWithValue(_Index(events)),
            embedQueueWatcherProvider.overrideWithValue(_Queue(events)),
          ],
        );
        final coordinator = container.read(startupMigrationCoordinatorProvider);
        addTearDown(coordinator.completeEditorMigration);
        final ref = container.read(Provider<Ref>((ref) => ref));
        var activations = 0;
        Future<void> activate() {
          activations++;
          return resumeDataStartup(ref);
        }

        if (recover) {
          final previous = debugDefaultTargetPlatformOverride;
          debugDefaultTargetPlatformOverride = TargetPlatform.android;
          addTearDown(() => debugDefaultTargetPlatformOverride = previous);
          final legacy = File(AppFiles.getRealPath('database', 'default.isar'));
          legacy.parent.createSync(recursive: true);
          legacy.writeAsBytesSync([1]);
          expect(await coordinator.probeLegacy(), LegacyDatabaseState.pending);
          await coordinator.startData(activate);
          expect(activations, 0);
          expect(events, isEmpty);
          await coordinator.abandonLegacy(diaries: diaries, fonts: _Fonts());
        }
        expect(await coordinator.probeLegacy(), LegacyDatabaseState.none);
        final startup = coordinator.startData(activate);
        await entered.future;
        expect(events, ['initialize']);
        expect(database.sceneMigrations, 0);
        final concurrent = [startup, coordinator.startData(activate)];
        release.complete();
        await Future.wait(concurrent);
        await coordinator.startData(activate);

        expect(activations, 1);
        expect(database.sceneMigrations, 1);
        expect(container.read(migrationGateProvider).canEnterHome, isTrue);
        const startupEvents = ['initialize', 'second', 'watcher', 'queue'];
        expect(events, startupEvents);

        _flushPostFrame();
        expect(events, [...startupEvents, 'maintenance', 'drain', 'restore']);
      },
    );
  }

  test('retrying startData after a failure re-runs startup and opens the home gate', () async {
    final database = _Database(
      null,
      nextSceneError: StateError('scene migration failed'),
    );
    final diaries = _Diaries();
    final events = <String>[];
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        moodiaryDatabaseProvider.overrideWithValue(database),
        diaryRepositoryProvider.overrideWithValue(diaries),
        startupContributionsProvider.overrideWithValue([
          StartupContribution(onStartWatchers: (_) => events.add('watcher')),
        ]),
        embedIndexServiceProvider.overrideWithValue(_Index(events)),
        embedQueueWatcherProvider.overrideWithValue(_Queue(events)),
      ],
    );
    final coordinator = container.read(startupMigrationCoordinatorProvider);
    addTearDown(coordinator.completeEditorMigration);
    final ref = container.read(Provider<Ref>((ref) => ref));
    var activations = 0;
    Future<void> activate() {
      activations++;
      return resumeDataStartup(ref);
    }

    expect(await coordinator.probeLegacy(), LegacyDatabaseState.none);
    await expectLater(coordinator.startData(activate), throwsStateError);
    expect(activations, 1);
    expect(database.sceneMigrations, 0);
    expect(events, isEmpty);
    expect(container.read(migrationGateProvider).canEnterHome, isFalse);

    await coordinator.startData(activate);
    expect(activations, 2);
    expect(database.sceneMigrations, 1);
    expect(events, ['watcher', 'queue']);
    expect(container.read(migrationGateProvider).canEnterHome, isTrue);
  });
}
