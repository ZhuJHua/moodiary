import 'dart:async';

import 'package:flutter/services.dart';
import 'package:moodiary_native/moodiary_native.dart';

import 'photo_library.dart';

Future<T> _call<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on PlatformException catch (error) {
    throw PhotoException(
      PhotoError.values.asNameMap()[error.code] ?? PhotoError.unknown,
      error.message,
    );
  }
}

PhotoAsset _asset(LibraryAsset value) => PhotoAsset(
  id: value.id,
  isVideo: value.isVideo,
  width: value.width,
  height: value.height,
  createdMs: value.createdMs,
  modifiedMs: value.modifiedMs,
  durationMs: value.durationMs,
);

class NativePhotoLibrary implements PhotoLibrary, PhotoLibraryEvents {
  NativePhotoLibrary({PhotoLibraryApi? api, required this._albumName})
    : _api = api ?? PhotoLibraryApi() {
    PhotoLibraryEvents.setUp(this);
  }

  final String Function(PhotoAlbumType) _albumName;

  final PhotoLibraryApi _api;
  static int _nextToken = 0;
  final _progress = <int, ValueChanged<double>>{};
  late final _changes = StreamController<void>.broadcast(
    onListen: () => unawaited(_api.observe()),
  );

  @override
  Stream<void> get changes => _changes.stream;

  @override
  void changed() => _changes.add(null);

  @override
  void progress(int token, double fraction) => _progress[token]?.call(fraction);

  @override
  Future<PhotoAccess> access() async =>
      PhotoAccess.values.byName((await _call(_api.access)).name);
  @override
  Future<PhotoAccess> request() async =>
      PhotoAccess.values.byName((await _call(_api.request)).name);
  @override
  Future<void> openSettings() => _call(_api.openSettings);
  @override
  Future<void> presentLimitedPicker() => _call(_api.presentLimitedPicker);

  @override
  Future<List<PhotoAlbum>> albums({PhotoKind kind = PhotoKind.all}) async {
    final result = await _call(
      () => _api.albums(LibraryKind.values.byName(kind.name)),
    );
    return List.unmodifiable(
      result.map((a) {
        final type = PhotoAlbumType.values.byName(a.type.name);
        final known = _albumName(type);
        return PhotoAlbum(
          id: a.id,
          name: known.isEmpty ? a.name : known,
          count: a.count,
          newestId: a.newestId,
          type: type,
        );
      }),
    );
  }

  @override
  Future<List<PhotoAsset>> page({
    String? album,
    PhotoKind kind = PhotoKind.all,
    int offset = 0,
    int limit = 80,
  }) async {
    final result = await _call(
      () =>
          _api.page(album, LibraryKind.values.byName(kind.name), offset, limit),
    );
    return List.unmodifiable(result.map(_asset));
  }

  PhotoOperation<T> _start<T>(Future<T> Function(int token) run) {
    final token = ++_nextToken;
    return PhotoOperation(_call(() => run(token)), () => _api.cancel(token));
  }

  @override
  PhotoOperation<PhotoPixels> thumbnail(
    String id,
    int size, {
    bool exact = false,
  }) => _start((token) async {
    final p = await _api.thumbnail(id, size, exact, token);
    return (
      rgba: p.rgba,
      width: p.width,
      height: p.height,
      rowBytes: p.rowBytes,
    );
  });

  @override
  PhotoOperation<PhotoFile> export(
    String id, {
    ValueChanged<double>? onProgress,
  }) => _start((token) async {
    if (onProgress != null) _progress[token] = onProgress;
    try {
      final file = await _api.exportFile(id, token);
      return (path: file.path, mime: file.mime, name: file.name);
    } finally {
      _progress.remove(token);
    }
  });

  @override
  Future<PhotoAsset> save(String path, {required bool isVideo}) async =>
      _asset(await _call(() => _api.save(path, isVideo)));
}
