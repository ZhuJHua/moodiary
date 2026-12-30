import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_native/moodiary_native.dart' show PhotoLibraryApi;

class _Host extends Fake implements PhotoLibraryApi {
  final cancelled = <int>[];
  final exports = <int, Completer<String>>{};
  final thumbnails = <int, Completer<PhotoPixels>>{};
  final pages = <(String?, PhotoKind, int, int)>[];
  final sizes = <int>[];

  @override
  Future<List<PhotoAlbum>> albums(PhotoKind kind) async => [
    PhotoAlbum(
      id: 'recents',
      name: '',
      count: 2,
      newestId: 'v:1',
      type: PhotoAlbumType.recents,
    ),
    PhotoAlbum(
      id: 'camera',
      name: 'DCIM',
      count: 1,
      newestId: 'v:2',
      type: PhotoAlbumType.camera,
    ),
  ];

  @override
  Future<List<PhotoAsset>> page(
    String? album,
    PhotoKind kind,
    int offset,
    int limit,
  ) async {
    pages.add((album, kind, offset, limit));
    return [
      PhotoAsset(
        id: '$offset',
        isVideo: true,
        width: 120,
        height: 80,
        createdMs: 123,
        modifiedMs: 456,
        durationMs: 555,
      ),
    ];
  }

  @override
  Future<String> exportFile(String id, int token) =>
      (exports[token] = Completer<String>()).future;

  @override
  Future<PhotoPixels> thumbnail(String id, int size, bool exact, int token) {
    sizes.add(size);
    return (thumbnails[token] = Completer<PhotoPixels>()).future;
  }

  @override
  Future<void> cancel(int token) async {
    cancelled.add(token);
    exports[token]?.completeError(PlatformException(code: 'cancelled'));
    thumbnails[token]?.completeError(PlatformException(code: 'cancelled'));
  }
}

Matcher _fails(PhotoError code) =>
    throwsA(isA<PhotoException>().having((e) => e.code, 'code', code));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Host host;
  late NativePhotoLibrary library;
  setUp(() {
    host = _Host();
    library = NativePhotoLibrary(
      api: host,
      albumName: (type) => type == .recents ? 'recents' : '',
    );
  });

  test('pages and albums map to the port', () async {
    final page = await library.page(album: 'a', kind: .video, offset: 48000);
    expect(host.pages, [('a', PhotoKind.video, 48000, 80)]);
    expect(page.single.id, '48000');
    expect(page.single.durationMs, 555);
    final albums = await library.albums();
    expect(albums.first.type, PhotoAlbumType.recents);
    // Without an app name an album keeps the system's.
    expect(albums.map((a) => a.name), ['recents', 'DCIM']);
  });

  test('progress and cancel reach only their own export', () async {
    final events = <double>[];
    final a = library.export('a', onProgress: events.add);
    final b = library.export('b');
    final token = host.exports.keys.first;
    library.progress(token, .2);
    library.progress(host.exports.keys.last, .9);
    final failure = expectLater(a.result, _fails(PhotoError.cancelled));
    await a.cancel();
    await failure;
    host.exports.values.last.complete('/cache/b.heic');
    expect(await b.result, '/cache/b.heic');
    expect(events, [.2]);
    expect(host.cancelled, [token]);
  });

  test('maps platform failures including unrecognised codes', () async {
    for (final code in PhotoError.values) {
      final operation = library.export('id');
      host.exports.values.last.completeError(
        PlatformException(
          code: code == PhotoError.unknown ? 'unrecognised' : code.name,
        ),
      );
      await expectLater(operation.result, _fails(code));
    }
  });

  test('decodes padded RGBA rows at the native dimensions', () async {
    final asset = (await library.page()).single;
    final provider = PhotoThumbnail(library, asset, 64);
    final loaded = Completer<ImageInfo>();
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (frame, _) => loaded.complete(frame),
      onError: loaded.completeError,
    );
    stream.addListener(listener);
    host.thumbnails.values.single.complete(
      PhotoPixels(
        width: 1,
        height: 2,
        rowBytes: 8,
        rgba: Uint8List(16)
          ..setRange(0, 4, [255, 0, 0, 255])
          ..setRange(8, 12, [0, 0, 255, 255]),
      ),
    );
    final frame = await loaded.future;
    try {
      expect(frame.image.width, 1);
      expect(frame.image.height, 2);
      final data = await frame.image.toByteData();
      // The software renderer can preserve padding between rows.
      expect(data!.getUint32(0), 0xff0000ff);
      expect(data.getUint32(data.lengthInBytes - 4), 0x0000ffff);
    } finally {
      frame.dispose();
      stream.removeListener(listener);
      await provider.evict();
    }
    expect(host.cancelled, isEmpty);
  });

  test('only the last tile leaving cancels a pending cache entry', () async {
    final asset = (await library.page()).single;
    final provider = PhotoThumbnail(library, asset, 240);
    final first = provider.resolve(ImageConfiguration.empty);
    final second = PhotoThumbnail(
      library,
      asset,
      240,
    ).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener((frame, _) => frame.dispose());
    first.addListener(listener);
    second.addListener(listener);
    expect(host.sizes, [120]);
    first.removeListener(listener);
    await Future<void>.value();
    expect(host.cancelled, isEmpty);
    second.removeListener(listener);
    await Future<void>.value();
    expect(host.cancelled, [host.thumbnails.keys.single]);
    expect(PaintingBinding.instance.imageCache.containsKey(provider), isFalse);
  });
}
