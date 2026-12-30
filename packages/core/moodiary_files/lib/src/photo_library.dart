import 'package:flutter/foundation.dart';

enum PhotoAccess {
  full,
  limited,
  denied,
  deniedForever,
  notDetermined,
  restricted,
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

enum PhotoChange { library, access }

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
    required this.isFavourite,
    this.isLocal,
    this.mime,
  });
  final String id;
  final bool isVideo;
  final int width;
  final int height;
  final int createdMs;
  final int modifiedMs;
  final int durationMs;
  final bool isFavourite;

  /// Null when the platform would need a resource request to answer.
  final bool? isLocal;
  final String? mime;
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
  Stream<PhotoChange> get changes;
  Future<List<PhotoAlbum>> albums({PhotoKind kind = PhotoKind.all});

  /// Newest first. Null album selects Recents. Range is [from] inclusive,
  /// [until] exclusive so callers can use consecutive local midnights.
  Future<List<PhotoAsset>> page({
    String? album,
    PhotoKind kind = PhotoKind.all,
    int offset = 0,
    int limit = 80,
    DateTime? from,
    DateTime? until,
  });
  PhotoOperation<PhotoPixels> thumbnail(
    String id,
    int size, {
    bool exact = false,
  });
  Future<void> startCaching(List<String> ids, int size, {bool exact = false});
  Future<void> stopCaching(List<String> ids, int size, {bool exact = false});

  /// The caller owns the completed cache file.
  PhotoOperation<PhotoFile> export(
    String id, {
    ValueChanged<double>? onProgress,
  });
  Future<PhotoAsset> save(String path, {required bool isVideo});
}
