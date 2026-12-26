import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Directories extends PathProviderPlatform {
  _Directories(this.root);
  final Directory root;

  @override
  Future<String> getApplicationSupportPath() async => '${root.path}/support';

  @override
  Future<String> getApplicationCachePath() async => '${root.path}/cache';
}

class _Database extends Fake implements MoodiaryDatabase {
  final events = <String>[];
  bool failClear = false;
  bool failClose = false;

  @override
  Future<void> clearAll() async {
    events.add('clear');
    if (failClear) throw StateError('disk full');
  }

  @override
  Future<void> close() async {
    events.add('close');
    if (failClose) throw StateError('close failed');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late ProviderContainer platformContainer;
  late Ref ref;
  late _Database database;
  late List<File> files;
  late int openCallCount;
  late int secureDeleteAllCalls;
  late List<StartupContribution> contributions;

  setUpAll(() {
    root = Directory.systemTemp.createTempSync('startup-reset-');
    addTearDown(() => root.delete(recursive: true));
    final previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Directories(root);
    addTearDown(() => PathProviderPlatform.instance = previous);
    platformContainer = ProviderContainer.test(retry: (_, _) => null);
  });

  setUp(() {
    final preferences = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = preferences);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    secureDeleteAllCalls = 0;
    const secureChannel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    messenger.setMockMethodCallHandler(secureChannel, (call) async {
      if (call.method == 'deleteAll') {
        secureDeleteAllCalls++;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(secureChannel, null));

    contributions = [];
    openCallCount = 0;
    database = _Database();
    final container = ProviderContainer.test(
      parent: platformContainer,
      retry: (_, _) => null,
      overrides: [
        startupContributionsProvider.overrideWithValue(contributions),
        moodiaryDatabaseAsyncProvider.overrideWith((ref) async {
          openCallCount++;
          return database;
        }),
      ],
    );
    ref = container.read(
      Provider<Ref>(
        (ref) => ref,
        dependencies: [
          moodiaryDatabaseAsyncProvider,
          startupContributionsProvider,
        ],
      ),
    );
    final directory = Directory('${root.path}/support/database')
      ..createSync(recursive: true);
    files = [
      for (final suffix in ['', '-wal', '-shm', '-journal'])
        File('${directory.path}/moodiary.db$suffix')
          ..writeAsStringSync('sentinel'),
    ];
  });

  test('startup reclaims stale external copies and reset erases even recent copies', () async {
    File workingCopy(String name) =>
        File('${root.path}/cache/external-open-$name/private.pdf')
          ..createSync(recursive: true)
          ..writeAsStringSync('private');
    final recent = workingCopy('recent');
    final stale = workingCopy('old');
    final unrelated = File('${root.path}/cache/unrelated')
      ..writeAsStringSync('keep');
    stale.setLastModifiedSync(DateTime(2000));
    final stamp = Platform.isWindows
        ? await Process.run(
            'powershell.exe',
            [
              '-NoProfile',
              '-Command',
              r'(Get-Item -LiteralPath $env:WORKSPACE_DIR).LastWriteTime = [datetime]"2000-01-01"',
            ],
            environment: {'WORKSPACE_DIR': stale.parent.path},
          )
        : await Process.run('touch', ['-t', '200001010000', stale.parent.path]);
    expect(stamp.exitCode, 0, reason: stamp.stderr.toString());
    await bootstrapPlatform(ref);
    expect(stale.parent.existsSync(), isFalse);
    expect(recent.readAsStringSync(), 'private');
    expect(unrelated.existsSync(), isTrue);
    await resetAllData(ref);
    expect(recent.parent.existsSync(), isFalse);
  });

  if (Platform.isMacOS) {
    test('reset reports an external workspace that cannot be erased', () async {
      final file = File('${root.path}/cache/external-open-busy/private.pdf')
        ..createSync(recursive: true)
        ..writeAsStringSync('private');
      final dir = file.parent;
      try {
        final result = await Process.run('chmod', ['500', dir.path]);
        expect(result.exitCode, 0);
        await expectLater(
          resetAllData(ref),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'step',
              contains('cache.clear'),
            ),
          ),
        );
        expect(file.existsSync(), isTrue);
      } finally {
        await Process.run('chmod', ['700', dir.path]);
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      }
    });
  }

  test('reset before opening removes SQLite and sidecars without opening the database', () async {
    final model = File('${root.path}/support/model/download.part')
      ..createSync(recursive: true);
    final mmkvDir = Directory('${root.path}/support/mmkv')
      ..createSync(recursive: true);
    final mmkvFile = File('${mmkvDir.path}/mmkv.default')
      ..writeAsStringSync('prefs');
    final unrelated = File('${files.first.parent.path}/keep.db')
      ..writeAsStringSync('keep');
    expect(ref.read(moodiaryDatabaseAsyncProvider.exists), isFalse);
    await resetAllData(ref);
    expect(ref.read(moodiaryDatabaseAsyncProvider.exists), isFalse);
    expect(openCallCount, 0);
    expect(database.events, isEmpty);
    for (final file in files) {
      expect(file.existsSync(), isFalse, reason: file.path);
    }
    expect(mmkvFile.existsSync(), isFalse);
    expect(model.parent.existsSync(), isFalse);
    expect(secureDeleteAllCalls, 1);
    expect(unrelated.readAsStringSync(), 'keep');
  });

  test('reset after opening clears the existing database in place', () async {
    expect(
      await ref.read(moodiaryDatabaseAsyncProvider.future),
      same(database),
    );
    await resetAllData(ref);
    expect(openCallCount, 1);
    expect(database.events, ['clear']);
    for (final file in files) {
      expect(file.readAsStringSync(), 'sentinel', reason: file.path);
    }
  });

  test(
    'reset after failed database open removes files without reopening',
    () async {
      var failedOpens = 0;
      final container = ProviderContainer.test(
        parent: platformContainer,
        retry: (_, _) => null,
        overrides: [
          startupContributionsProvider.overrideWithValue(contributions),
          moodiaryDatabaseAsyncProvider.overrideWith((ref) async {
            failedOpens++;
            throw StateError('corrupt db');
          }),
        ],
      );
      final failedRef = container.read(
        Provider<Ref>(
          (ref) => ref,
          dependencies: [
            moodiaryDatabaseAsyncProvider,
            startupContributionsProvider,
          ],
        ),
      );
      await expectLater(
        failedRef.read(moodiaryDatabaseAsyncProvider.future),
        throwsStateError,
      );
      expect(failedOpens, 1);
      await resetAllData(failedRef);
      expect(failedOpens, 1);
      for (final file in files) {
        expect(file.existsSync(), isFalse, reason: file.path);
      }
    },
  );

  test(
    'reset closes and deletes files when clearAll fails on an open database',
    () async {
      final secure = MemorySecureKVStorage()..data['password'] = 'pin-hash';
      SecureKVStore.installForTesting(secure);
      addTearDown(SecureKVStore.resetForTesting);
      database.failClear = true;
      await ref.read(moodiaryDatabaseAsyncProvider.future);
      await resetAllData(ref);
      expect(database.events, ['clear', 'close']);
      for (final file in files) {
        expect(file.existsSync(), isFalse, reason: file.path);
      }
      expect(secure.data, isEmpty);
    },
  );

  test('reset collects named hook failures and still closes and erases the database', () async {
    final events = database.events;
    contributions.addAll([
      StartupContribution(
        onReset: (
          name: 'first.cancel',
          run: (_) async {
            events.add('cancel');
            throw StateError('cancel failed');
          },
        ),
        onDatabaseClosing: (
          name: 'first.dispose',
          run: (_) async {
            events.add('dispose');
            throw StateError('dispose failed');
          },
        ),
      ),
      StartupContribution(
        onReset: (
          name: 'second.cancel',
          run: (_) async => events.add('second'),
        ),
      ),
    ]);
    database.failClear = true;
    await ref.read(moodiaryDatabaseAsyncProvider.future);
    await expectLater(
      resetAllData(ref),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'resetAllData: first.cancel, first.dispose failed',
        ),
      ),
    );
    expect(events, ['cancel', 'second', 'clear', 'dispose', 'close']);
    expect(files.any((file) => file.existsSync()), isFalse);
    expect(secureDeleteAllCalls, 1);
  });

  test(
    'reset preserves app lock when open database cannot be cleared or closed',
    () async {
      final kv = MemoryKVStorage()..set('theme', 'dark');
      final secure = MemorySecureKVStorage()..data['password'] = 'pin-hash';
      KVStore.installForTesting(kv);
      SecureKVStore.installForTesting(secure);
      addTearDown(() {
        SecureKVStore.resetForTesting();
        KVStore.resetForTesting();
      });
      database
        ..failClear = true
        ..failClose = true;
      await ref.read(moodiaryDatabaseAsyncProvider.future);
      await expectLater(resetAllData(ref), throwsStateError);
      expect(secure.data['password'], 'pin-hash');
      expect(kv.get<String>('theme'), 'dark');
      for (final file in files) {
        expect(file.existsSync(), isTrue, reason: file.path);
      }
    },
  );
}
