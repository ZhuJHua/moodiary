import 'package:flutter/foundation.dart';
import 'package:moodiary_native/moodiary_native.dart';

export 'package:moodiary_native/moodiary_native.dart'
    show
        PhotoAccess,
        PhotoAlbum,
        PhotoAlbumType,
        PhotoAsset,
        PhotoKind,
        PhotoPixels;

extension PhotoAccessReadable on PhotoAccess {
  bool get readable => this == .full || this == .limited;
}

enum PhotoError { cancelled, notFound, offline, noSpace, noAccess, unknown }

class PhotoException implements Exception {
  const PhotoException(this.code, [this.message]);
  final PhotoError code;
  final String? message;
  @override
  String toString() => 'PhotoException($code, $message)';
}

@immutable
class PhotoOperation<T> {
  const PhotoOperation(this.result, this.cancel);
  final Future<T> result;
  final Future<void> Function() cancel;
}

abstract interface class PhotoLibrary {
  Future<PhotoAccess> access();
  Future<PhotoAccess> request();
  Future<void> presentLimitedPicker();
  Future<void> openSettings();
  Stream<void> get changes;
  Future<List<PhotoAlbum>> albums({PhotoKind kind = PhotoKind.all});

  /// Newest first. A null album means Recents.
  Future<List<PhotoAsset>> page({
    String? album,
    PhotoKind kind = PhotoKind.all,
    int offset = 0,
    int limit = 80,
  });

  PhotoOperation<PhotoPixels> thumbnail(
    String id,
    int size, {
    bool exact = false,
  });

  /// Completes with the path of a cache file the caller owns.
  PhotoOperation<String> export(String id, {ValueChanged<double>? onProgress});
  Future<PhotoAsset> save(String path, {required bool isVideo});
}

extension PhotoLibraryAccess on PhotoLibrary {
  /// Asks for access while the system can still show its prompt.
  Future<PhotoAccess> ensureAccess() async => switch (await access()) {
    .notDetermined || .denied => await request(),
    final access => access,
  };
}

abstract interface class PhotoCamera {
  /// Saves the shot to the library, so it needs access to it.
  Future<PhotoAsset?> capture({required bool video});
}
