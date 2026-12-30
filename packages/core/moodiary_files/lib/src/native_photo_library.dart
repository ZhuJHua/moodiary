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
  Future<PhotoAccess> access() => _call(_api.access);
  @override
  Future<PhotoAccess> request() => _call(_api.request);
  @override
  Future<void> openSettings() => _call(_api.openSettings);
  @override
  Future<void> presentLimitedPicker() => _call(_api.presentLimitedPicker);

  @override
  Future<List<PhotoAlbum>> albums({PhotoKind kind = PhotoKind.all}) async {
    final albums = await _call(() => _api.albums(kind));
    for (final album in albums) {
      final known = _albumName(album.type);
      if (known.isNotEmpty) album.name = known;
    }
    return albums;
  }

  @override
  Future<List<PhotoAsset>> page({
    String? album,
    PhotoKind kind = PhotoKind.all,
    int offset = 0,
    int limit = 80,
  }) => _call(() => _api.page(album, kind, offset, limit));

  PhotoOperation<T> _start<T>(Future<T> Function(int token) run) {
    final token = ++_nextToken;
    return PhotoOperation(_call(() => run(token)), () => _api.cancel(token));
  }

  @override
  PhotoOperation<PhotoPixels> thumbnail(
    String id,
    int size, {
    bool exact = false,
  }) => _start((token) => _api.thumbnail(id, size, exact, token));

  @override
  PhotoOperation<String> export(
    String id, {
    ValueChanged<double>? onProgress,
  }) => _start((token) async {
    if (onProgress != null) _progress[token] = onProgress;
    try {
      return await _api.exportFile(id, token);
    } finally {
      _progress.remove(token);
    }
  });

  @override
  Future<PhotoAsset> save(String path, {required bool isVideo}) =>
      _call(() => _api.save(path, isVideo));
}
