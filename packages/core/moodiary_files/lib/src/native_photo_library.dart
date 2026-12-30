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
  isFavourite: value.isFavourite,
  isLocal: value.isLocal,
  mime: value.mime,
);

class NativePhotoLibrary implements PhotoLibrary, PhotoLibraryEvents {
  NativePhotoLibrary({PhotoLibraryApi? api, required this._albumName})
    : _api = api ?? PhotoLibraryApi();

  final String Function(PhotoAlbumType) _albumName;

  final PhotoLibraryApi _api;
  static int _nextToken = 0;
  final _pending = <int, ValueChanged<double>?>{};
  bool _listening = false;
  late final _changes = StreamController<PhotoChange>.broadcast(
    onListen: () {
      _listen();
      unawaited(_call(_api.observe).catchError(_reportError));
    },
  );

  void _reportError(Object error, StackTrace stack) {
    if (!_changes.isClosed) _changes.addError(error, stack);
  }

  void _listen() {
    if (_listening) return;
    _listening = true;
    PhotoLibraryEvents.setUp(this);
  }

  void dispose() {
    if (_listening) PhotoLibraryEvents.setUp(null);
    unawaited(_changes.close());
    for (final token in _pending.keys) {
      unawaited(_api.cancel(token));
    }
    _pending.clear();
  }

  @override
  Stream<PhotoChange> get changes => _changes.stream;

  @override
  void changed(bool accessChanged) {
    if (!_changes.isClosed) {
      _changes.add(accessChanged ? PhotoChange.access : PhotoChange.library);
    }
  }

  @override
  void progress(int token, double fraction) =>
      _pending[token]?.call(fraction.clamp(0.0, 1.0));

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
    DateTime? from,
    DateTime? until,
  }) async {
    RangeError.checkNotNegative(offset, 'offset');
    RangeError.checkValueInInterval(limit, 1, 0x7fffffff, 'limit');
    final result = await _call(
      () => _api.page(
        album,
        LibraryKind.values.byName(kind.name),
        offset,
        limit,
        from?.millisecondsSinceEpoch,
        until?.millisecondsSinceEpoch,
      ),
    );
    return List.unmodifiable(result.map(_asset));
  }

  PhotoOperation<T> _start<T>(
    Future<T> Function(int) run, [
    ValueChanged<double>? progress,
  ]) {
    final token = ++_nextToken;
    _pending[token] = progress;
    final result = _call(() => run(token)).whenComplete(() {
      _pending.remove(token);
    });
    return PhotoOperation(result, () async {
      if (!_pending.containsKey(token)) return;
      _pending.remove(token);
      await _call(() => _api.cancel(token));
    });
  }

  @override
  PhotoOperation<PhotoPixels> thumbnail(
    String id,
    int size, {
    bool exact = false,
  }) {
    RangeError.checkValueInInterval(size, 1, 4096, 'size');
    return _start((token) async {
      final p = await _api.thumbnail(id, size, exact, token);
      return (
        rgba: p.rgba.asUnmodifiableView(),
        width: p.width,
        height: p.height,
        rowBytes: p.rowBytes,
      );
    });
  }

  @override
  Future<void> startCaching(List<String> ids, int size, {bool exact = false}) =>
      _call(() => _api.cache(ids, size, exact, true));

  @override
  Future<void> stopCaching(List<String> ids, int size, {bool exact = false}) =>
      _call(() => _api.cache(ids, size, exact, false));

  @override
  PhotoOperation<PhotoFile> export(
    String id, {
    ValueChanged<double>? onProgress,
  }) {
    _listen();
    return _start((token) async {
      final file = await _api.exportFile(id, token);
      return (path: file.path, mime: file.mime, name: file.name);
    }, onProgress);
  }

  @override
  Future<PhotoAsset> save(String path, {required bool isVideo}) async =>
      _asset(await _call(() => _api.save(path, isVideo)));
}
