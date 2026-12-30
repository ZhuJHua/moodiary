import 'package:flutter/foundation.dart';

enum PhotoAccess {
  full,
  limited,
  denied,
  deniedForever,
  notDetermined;

  bool get readable => this == full || this == limited;
}

enum PhotoKind { image, video, all }

enum PhotoAlbumType {
  recents,
  camera,
  screenshots,
  favourites,
  videos,
  selfies,
  other,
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
class PhotoAlbum {
  const PhotoAlbum({
    required this.id,
    required this.name,
    required this.count,
    required this.newestId,
    required this.type,
  });
  final String id;
  final String name;
  final int count;
  final String newestId;
  final PhotoAlbumType type;
  bool get isRecents => type == PhotoAlbumType.recents;
}

@immutable
class PhotoAsset {
  const PhotoAsset({
    required this.id,
    required this.isVideo,
    required this.width,
    required this.height,
    required this.createdMs,
    required this.modifiedMs,
    required this.durationMs,
  });
  final String id;
  final bool isVideo;
  final int width;
  final int height;
  final int createdMs;
  final int modifiedMs;
  final int durationMs;
}

typedef PhotoFile = ({String path, String mime, String name});
typedef PhotoPixels = ({Uint8List rgba, int width, int height, int rowBytes});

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

  /// The subset of [ids] still in the library.
  Future<Set<String>> existing(List<String> ids);
  PhotoOperation<PhotoPixels> thumbnail(
    String id,
    int size, {
    bool exact = false,
  });

  /// The caller owns the completed cache file.
  PhotoOperation<PhotoFile> export(
    String id, {
    ValueChanged<double>? onProgress,
  });
  Future<PhotoAsset> save(String path, {required bool isVideo});
}

extension PhotoLibraryAccess on PhotoLibrary {
  /// Asks for access while the system can still show its prompt.
  Future<PhotoAccess> ensureAccess() async => switch (await access()) {
    .notDetermined || .denied => await request(),
    final access => access,
  };
}

/// Shots are saved to the library, so both calls need access to it.
abstract interface class PhotoCamera {
  Future<PhotoAsset?> capture({required bool video});

  /// Returns the shot Android delivered after it reclaimed the activity.
  Future<PhotoAsset?> recover();
}
