import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fast_crypto/fast_crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/src/application/sync_operation_guard.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/model/sync_provider.dart';
import 'package:moodiary_sync/src/data/remote_lease.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';
import 'package:moodiary_sync/src/data/sync_logger.dart';
import 'package:moodiary_sync/src/data/sync_stores.dart';

final class FakeRemoteBackend implements IRemoteSyncBackend {
  FakeRemoteBackend({
    this.backendId = 'webdav',
    this.supportsFileObjects = true,
    Map<String, Uint8List>? objects,
  }) : objects = objects ?? {};

  final String backendId;

  final Map<String, Uint8List> objects;

  final List<String> ops = [];

  void Function(String op, String key)? beforeOp;

  Future<void> Function(String key)? beforeRead;

  bool conditionalPutHonored = true;

  bool conditionalPutSupported = true;

  static const String _mtime = '2026-01-01T00:00:00.000Z';

  @override
  SyncProviderType get type => backendId == 's3' ? .s3 : .webdav;

  @override
  String? get persistentBackendId => backendId;

  @override
  String get displayName => 'Fake($backendId)';

  @override
  Future<bool> isReady() async => true;

  @override
  SyncException get notReadyError => const SyncException('fake not ready');

  @override
  Future<List<String>> savedOptions() async => const [];

  @override
  Future<void> testConnection() async {}

  @override
  Future<List<String>> listObjects() async {
    ops.add('list');
    beforeOp?.call('list', '');
    return objects.keys.toList();
  }

  @override
  Future<Uint8List?> readObject(String key) async {
    ops.add('read $key');
    beforeOp?.call('read', key);
    if (beforeRead != null) await beforeRead!(key);
    return objects[key];
  }

  @override
  final bool supportsFileObjects;

  @override
  Future<bool> readObjectToFile(String key, String filePath) async {
    ops.add('read $key');
    beforeOp?.call('read', key);
    final bytes = objects[key];
    if (bytes == null) return false;
    final file = File(filePath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
    return true;
  }

  @override
  Future<void> writeObjectFile(String key, String filePath) async {
    ops.add('write $key');
    beforeOp?.call('write', key);
    objects[key] = await File(filePath).readAsBytes();
  }

  @override
  Future<void> writeObject(String key, Uint8List bytes) async {
    ops.add('write $key');
    beforeOp?.call('write', key);
    objects[key] = bytes;
  }

  @override
  Future<ExclusiveCreate> tryCreateExclusive(
    String key,
    Uint8List bytes,
  ) async {
    ops.add('create $key');
    beforeOp?.call('create', key);
    if (!conditionalPutSupported) return .unsupported;
    if (objects.containsKey(key) && conditionalPutHonored) return .exists;
    objects[key] = bytes;
    return .created;
  }

  @override
  Future<void> deleteObject(String key) async {
    ops.add('delete $key');
    beforeOp?.call('delete', key);
    objects.remove(key);
  }

  @override
  Future<String?> statObject(String key) async {
    ops.add('stat $key');
    beforeOp?.call('stat', key);
    return objects.containsKey(key) ? _mtime : null;
  }

  int opCount(String op, [String? keyContains]) => ops
      .where(
        (o) =>
            o.startsWith('$op ') &&
            (keyContains == null || o.contains(keyContains)),
      )
      .length;

  bool hasObject(String key) => objects.containsKey(key);

  SyncManifest? manifest() {
    final bytes = objects[SyncKeys.manifestPath];
    if (bytes == null) return null;
    return .fromJson(jsonDecode(utf8.decode(bytes)));
  }

  Map<String, dynamic>? diaryJson(String id) {
    final bytes = objects[SyncKeys.diaryObjectPath(id)];
    if (bytes == null) return null;
    return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  }
}

final class FakeTombstoneStore implements SyncTombstoneStore {
  final Map<String, SyncTombstone> rows = {};
  final List<String> calls = [];

  FakeTombstoneStore([Iterable<SyncTombstone> seed = const []]) {
    for (final t in seed) {
      rows[t.key] = t;
    }
  }

  @override
  Future<List<SyncTombstone>> getAll() async => rows.values.toList();

  @override
  Future<SyncTombstone?> getByKey(String key) async => rows[key];

  @override
  Future<void> putAll(List<SyncTombstone> list) async {
    for (final t in list) {
      calls.add('put ${t.key}');
      rows[t.key] = t;
    }
  }

  @override
  Future<void> deleteAcknowledged(List<SyncTombstone> keys) async {
    for (final row in keys) {
      final key = row.key;
      if (rows[key]?.timeMs != row.timeMs) continue;
      if (rows.remove(key) != null) calls.add('delete $key');
    }
  }
}

final class FakeDiaryStore implements SyncDiaryStore {
  final Map<String, Diary> diaries = {};
  final FakeTombstoneStore tombstones;

  final List<String> calls = [];

  FakeDiaryStore([
    Iterable<Diary> seed = const [],
    FakeTombstoneStore? tombstones,
  ]) : tombstones = tombstones ?? FakeTombstoneStore() {
    for (final d in seed) {
      diaries[d.id] = d;
    }
  }

  @override
  Future<List<Diary>> getAllDiaries() async {
    calls.add('getAll');
    return diaries.values.toList();
  }

  @override
  Future<Diary?> getDiaryByBusinessId(String id) async {
    calls.add('getById $id');
    return diaries[id];
  }

  final Map<String, bool> writeOrigins = {};

  @override
  Future<void> insertADiary(Diary diary, {bool fromSync = false}) async {
    calls.add('insert ${diary.id}');
    writeOrigins[diary.id] = fromSync;
    diaries[diary.id] = diary;
    tombstones.rows.remove(SyncTombstone.diaryKey(diary.id));
  }

  @override
  Future<SyncTombstone> tombstoneDiary(
    Diary diary, {
    bool fromSync = false,
  }) async {
    calls.add('tombstone ${diary.id}');
    writeOrigins[diary.id] = fromSync;
    diaries.remove(diary.id);
    final row = SyncTombstone.forDiary(diary.id, at: .timestamp());
    tombstones.rows[row.key] = row;
    return row;
  }
}

final class FakeCategoryStore implements SyncCategoryStore {
  final Map<String, Category> categories = {};
  final FakeTombstoneStore tombstones;

  bool insertSucceeds = true;

  FakeCategoryStore([
    Iterable<Category> seed = const [],
    FakeTombstoneStore? tombstones,
  ]) : tombstones = tombstones ?? FakeTombstoneStore() {
    for (final c in seed) {
      categories[c.id] = c;
    }
  }

  @override
  Future<List<Category>> getAllCategoriesForSync() async =>
      categories.values.toList();

  @override
  Future<Category?> getCategoryById(String id) async => categories[id];

  @override
  Future<void> insertACategory(
    Category category, {
    bool fromSync = false,
  }) async {
    if (!insertSucceeds) throw StateError('injected insert failure');
    categories[category.id] = category;
    tombstones.rows.remove(SyncTombstone.categoryKey(category.id));
  }
}

final class FakeTagStore implements SyncTagStore {
  final Map<String, Tag> tags;

  FakeTagStore([List<Tag> seed = const []])
    : tags = {for (final tag in seed) tag.id: tag};

  @override
  Future<List<Tag>> getAllTagsForSync() async => tags.values.toList();

  @override
  Future<Tag?> getTagById(String id) async => tags[id];

  @override
  Future<void> insertATag(Tag tag, {bool fromSync = false}) async {
    tags[tag.id] = tag;
  }

  @override
  Future<List<String>> adoptLegacyTags(
    List<String> names, {
    bool fromSync = true,
    bool restoring = false,
  }) async {
    final ids = <String>[];
    for (final name in names.map(Tag.normalize).nonNulls.toSet()) {
      final legacy = Tag.legacy(name);
      final local = tags[legacy.id];
      if (local == null || (restoring && local.deleted)) {
        tags[legacy.id] = restoring
            ? legacy.copyWith(lastModified: DateTime.timestamp())
            : legacy;
      }
      ids.add(legacy.id);
    }
    return ids;
  }
}

final class FakePlaceStore implements SyncPlaceStore {
  final Map<String, Place> places = {};
  final FakeTombstoneStore tombstones;

  bool insertSucceeds = true;

  FakePlaceStore([
    Iterable<Place> seed = const [],
    FakeTombstoneStore? tombstones,
  ]) : tombstones = tombstones ?? FakeTombstoneStore() {
    for (final p in seed) {
      places[p.id] = p;
    }
  }

  @override
  Future<List<Place>> getAllPlacesForSync() async => places.values.toList();

  @override
  Future<Place?> getPlaceById(String id) async => places[id];

  @override
  Future<Place?> getPlaceByName(String name) async =>
      places.values.where((p) => p.name == name).firstOrNull;

  @override
  Future<void> insertAPlace(Place place, {bool fromSync = false}) async {
    if (!insertSucceeds) throw StateError('injected insert failure');
    places[place.id] = place;
    tombstones.rows.remove(SyncTombstone.placeKey(place.id));
  }

  @override
  Future<SyncTombstone> tombstonePlace(
    String id, {
    bool fromSync = false,
  }) async {
    places.remove(id);
    final row = SyncTombstone.forPlace(id, at: .timestamp());
    tombstones.rows[row.key] = row;
    return row;
  }
}

final class FakeMediaFiles implements SyncMediaFiles {
  final Map<String, Uint8List> files = {};
  final List<String> ops = [];

  void Function(String type, String filename)? onDelete;

  FakeMediaFiles([Map<String, Uint8List>? seed]) {
    if (seed != null) files.addAll(seed);
  }

  String _k(String type, String filename) => '$type/$filename';

  void put(String type, String filename, [List<int>? bytes]) {
    files[_k(type, filename)] = .fromList(bytes ?? utf8.encode(filename));
  }

  @override
  Future<bool> exists(String type, String filename) async =>
      files.containsKey(_k(type, filename));

  @override
  Future<Uint8List> read(String type, String filename) async {
    ops.add('read ${_k(type, filename)}');
    final bytes = files[_k(type, filename)];
    if (bytes == null) throw StateError('missing media ${_k(type, filename)}');
    return bytes;
  }

  @override
  Future<void> write(String type, String filename, Uint8List bytes) async {
    ops.add('write ${_k(type, filename)}');
    files[_k(type, filename)] = bytes;
  }

  @override
  Future<void> delete(String type, String filename) async {
    ops.add('delete ${_k(type, filename)}');
    onDelete?.call(type, filename);
    files.remove(_k(type, filename));
  }

  @override
  Future<void> cleanUpReplaced(Diary oldDiary, Diary newDiary) async {
    Future<void> drop(
      List<String> oldNames,
      List<String> newNames,
      String t,
    ) async {
      for (final name in oldNames) {
        if (!newNames.contains(name)) await delete(t, name);
      }
    }

    await drop(oldDiary.imageName, newDiary.imageName, 'image');
    await drop(oldDiary.audioName, newDiary.audioName, 'audio');
    await drop(oldDiary.videoName, newDiary.videoName, 'video');
    await drop(oldDiary.fileName, newDiary.fileName, 'file');
  }

  @override
  String? realPath(String type, String filename) => null;
}

class SyncTestEnv {
  SyncTestEnv(this.container, this.logger);
  final ProviderContainer container;
  final SyncLogger logger;
  SyncOperationGuard get guard => container.read(syncOperationGuardProvider);
  Future<Set<String>> configuredBackends() =>
      container.read(configuredCloudBackendIdsProvider.future);
  Future<void> configureBackend(SyncProviderType type) async {
    final options = switch (type) {
      .webdav => ['https://dav.example', 'user', 'pass'],
      .s3 => ['https://s3.example', '', 'ak', 'sk', 'bucket', '1'],
    };
    expect(
      await container
          .read(activeSyncProviderTypeProvider.notifier)
          .saveOptions(type, options),
      isTrue,
    );
  }
}

Future<SyncTestEnv> setUpSyncEnv({IRemoteSyncBackend? activeBackend}) async {
  KVStore.installForTesting(MemoryKVStorage());
  addTearDown(KVStore.resetForTesting);
  SecureKVStore.installForTesting(MemorySecureKVStorage());
  addTearDown(SecureKVStore.resetForTesting);
  final logger = SyncLogger.memory();
  addTearDown(logger.dispose);
  final tombstones = FakeTombstoneStore();
  final container = ProviderContainer.test(
    retry: (_, _) => null,
    overrides: [
      syncLoggerProvider.overrideWithValue(logger),
      if (activeBackend != null)
        activeSyncBackendProvider.overrideWithValue(activeBackend),
      if (activeBackend != null)
        syncArchiveStoresProvider.overrideWithValue((
          diaries: FakeDiaryStore(const [], tombstones),
          categories: FakeCategoryStore(const [], tombstones),
          tags: FakeTagStore(),
          places: FakePlaceStore(const [], tombstones),
          tombstones: tombstones,
        )),
    ],
  );
  MoodiaryKVs.syncDeviceId.set('test-device');
  RemoteLease.resetCasProbeCache();
  RemoteLease.readbackSettleDelay = Duration.zero;
  SyncKeyManager.resetForTest();
  SyncKeyManager.keyIdBytes = (dek) async =>
      Uint8List.fromList(sha256.convert(dek).bytes.take(16).toList());
  SyncCipher.seal = (dek, path, bytes) async => Uint8List.fromList([
    ...SyncCipher.magicV2.codeUnits,
    ...await SyncKeyManager.keyIdBytes(dek),
    16,
    ...List.filled(32, 0),
    ...bytes,
    ...sha256.convert([...dek, ...utf8.encode(path), ...bytes]).bytes.take(16),
  ]);
  SyncCipher.open = (dek, path, bytes) async {
    if (bytes.length >= 10 && !SyncCipher.isV2(bytes)) {
      throw const CryptoError(kind: .wrongMagic, message: 'bad magic');
    }
    if (bytes.length < 59) {
      throw const CryptoError(kind: .invalidFrame, message: 'short header');
    }
    if (!equals(await SyncKeyManager.keyIdBytes(dek))
        .matches(bytes.sublist(10, 26), {})) {
      throw const CryptoError(kind: .keyIdMismatch, message: 'foreign key');
    }
    if (bytes.length < 75 || bytes[26] < 12 || bytes[26] > 20) {
      throw const CryptoError(kind: .invalidFrame, message: 'short frame');
    }
    final plain = bytes.sublist(59, bytes.length - 16);
    if (!equals(bytes).matches(await SyncCipher.seal(dek, path, plain), {})) {
      throw const CryptoError(kind: .authFailed, message: 'bad frame');
    }
    return plain;
  };
  SyncCipher.openFile = (dek, path, input, output) async {
    final bytes = await SyncCipher.open(
      dek,
      path,
      await File(input).readAsBytes(),
    );
    await File(output).writeAsBytes(bytes);
  };
  SyncCipher.sealFile = (dek, path, input, output) async {
    final bytes = await SyncCipher.seal(
      dek,
      path,
      await File(input).readAsBytes(),
    );
    await File(output).writeAsBytes(bytes);
  };
  return SyncTestEnv(container, logger);
}

Future<void> tearDownSyncEnv() async {
  SyncCipher.seal = SyncFrame.seal;
  SyncCipher.open = SyncFrame.open;
  SyncCipher.openFile = SyncFrame.openFile;
  SyncCipher.sealFile = SyncFrame.sealFile;
  RemoteLease.confirmationTime = DateTime.timestamp;
  RemoteLease.resetCasProbeCache();
  RemoteLease.readbackSettleDelay = null;
  SyncKeyManager.resetForTest();
}

final DateTime kBaseTime = .utc(2026, 1, 1);

DateTime atMs(int millisOffset) =>
    kBaseTime.add(Duration(milliseconds: millisOffset));

Diary buildDiary({
  required String id,
  int modifiedMs = 0,
  bool show = true,
  String? categoryId,
  String text = '',
  String content = '',
  List<String> images = const [],
  List<String> audios = const [],
  List<String> videos = const [],
  List<String> files = const [],
}) {
  final ts = atMs(modifiedMs);
  return Diary(
    id: id,
    categoryId: categoryId,
    content: content.isEmpty ? TiptapContent.wrapPlainText(text) : content,
    contentText: content.isEmpty
        ? text
        : TiptapContent.parse(content).plainText,
    time: ts,
    lastModified: ts,
    show: show,
    mood: null,
    imageName: images,
    audioName: audios,
    videoName: videos,
    fileName: files,

    type: 'tiptap',
  );
}

Category buildCategory({
  required String id,
  int modifiedMs = 0,
  String name = 'cat',
  String? parentId,
}) {
  return Category(
    id: id,
    categoryName: name,
    lastModified: atMs(modifiedMs),
    parentId: parentId,
  );
}

SyncTombstone buildDiaryTombstone(
  String id, {
  int modifiedMs = 0,
  List<String> pushed = const [],
}) {
  return SyncTombstone(
    key: SyncTombstone.diaryKey(id),
    timeMs: atMs(modifiedMs).millisecondsSinceEpoch,
    pushedBackends: pushed,
  );
}

SyncTombstone buildCategoryTombstone(
  String id, {
  int modifiedMs = 0,
  List<String> pushed = const [],
}) {
  return SyncTombstone(
    key: SyncTombstone.categoryKey(id),
    timeMs: atMs(modifiedMs).millisecondsSinceEpoch,
    pushedBackends: pushed,
  );
}

Future<SyncKeyfile> installTestKey(List<int> dek) async {
  final file = SyncKeyfile(
    kdfMemoryKiB: 65536,
    kdfIterations: 3,
    kdfParallelism: 4,
    saltB64: base64Encode(List.filled(16, 0)),
    wrappedDekB64: base64Encode(List.filled(60, 1)),
  ).upgrade(await SyncKeyManager.keyId(dek));
  await SyncKeyManager.storeDek(dek);
  SyncKeyManager.cacheKeyfile(file);
  return file;
}

Future<SyncKeyfile?> readRemoteKeyfile(RemoteObjectStore backend) async {
  final bytes = await backend.readObject(SyncKeys.keysPath);
  if (bytes == null) return null;
  return .fromBytes(bytes);
}
