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
enum LibraryAccess {
  full,
  limited,
  denied,
  deniedForever,
  notDetermined,
  restricted,
}

enum LibraryKind { image, video, all }

enum LibraryAlbumType {
  recents,
  camera,
  screenshots,
  favourites,
  videos,
  selfies,
  other,
}

class LibraryAlbum {
  late String id;
  late String name;
  late int count;
  late String newestId;
  late LibraryAlbumType type;
}

class LibraryAsset {
  late String id;
  late bool isVideo;
  late int width;
  late int height;
  late int createdMs;
  late int modifiedMs;
  late int durationMs;
  late bool isFavourite;
  bool? isLocal;
  String? mime;
}

class LibraryPixels {
  late Uint8List rgba;
  late int width;
  late int height;
  late int rowBytes;
}

class LibraryFile {
  late String path;
  late String mime;
  late String name;
}

@HostApi()
abstract class PhotoLibraryApi {
  LibraryAccess access();
  @async
  LibraryAccess request();
  @async
  void presentLimitedPicker();
  void openSettings();
  void observe();
  @async
  List<LibraryAlbum> albums(LibraryKind kind);
  @async
  List<LibraryAsset> page(
    String? album,
    LibraryKind kind,
    int offset,
    int limit,
    int? fromMs,
    int? untilMs,
  );
  @async
  LibraryPixels thumbnail(String id, int size, bool exact, int token);
  @async
  void cache(List<String> ids, int size, bool exact, bool start);
  @async
  LibraryFile exportFile(String id, int token);
  void cancel(int token);
  @async
  LibraryAsset save(String path, bool isVideo);
}

@FlutterApi()
abstract class PhotoLibraryEvents {
  void changed(bool accessChanged);
  void progress(int token, double fraction);
}
