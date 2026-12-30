import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/photo_library.g.dart',
    dartPackageName: 'moodiary_native',
    kotlinOut:
        'android/src/main/kotlin/cn/yooss/moodiary_native/PhotoLibrary.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'cn.yooss.moodiary_native',
      includeErrorClass: false,
    ),
    swiftOut:
        'darwin/moodiary_native/Sources/moodiary_native/PhotoLibrary.g.swift',
    swiftOptions: SwiftOptions(includeErrorClass: false),
  ),
)
enum PhotoAccess { full, limited, denied, deniedForever, notDetermined }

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

class PhotoAlbum {
  late String id;
  late String name;
  late int count;
  late String newestId;
  late PhotoAlbumType type;
}

class PhotoAsset {
  late String id;
  late bool isVideo;
  late int width;
  late int height;
  late int createdMs;
  late int modifiedMs;
  late int durationMs;
}

class PhotoPixels {
  late Uint8List rgba;
  late int width;
  late int height;
  late int rowBytes;
}

@HostApi()
abstract class PhotoLibraryApi {
  PhotoAccess access();
  @async
  PhotoAccess request();
  @async
  void presentLimitedPicker();
  void openSettings();
  void observe();
  @async
  List<PhotoAlbum> albums(PhotoKind kind);
  @async
  List<PhotoAsset> page(String? album, PhotoKind kind, int offset, int limit);
  @async
  PhotoPixels thumbnail(String id, int size, bool exact, int token);
  @async
  /// Copies the original to a cache file the caller owns, and returns its path.
  String exportFile(String id, int token);
  void cancel(int token);
  @async
  PhotoAsset save(String path, bool isVideo);
}

@FlutterApi()
abstract class PhotoLibraryEvents {
  void changed();
  void progress(int token, double fraction);
}
