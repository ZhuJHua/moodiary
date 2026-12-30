import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_native/moodiary_native.dart';

class _Host extends Fake implements PhotoLibraryApi {
  final cancelled = <int>[];
  final exports = <int, Completer<LibraryFile>>{};
  final thumbnails = <int, Completer<LibraryPixels>>{};
  final pages = <(String?, LibraryKind, int, int, int?, int?)>[];
  final sizes = <int>[];
  int observations = 0;
  int modifiedMs = 456;

  @override
  Future<void> observe() async {
    observations++;
  }

  @override
  Future<List<LibraryAlbum>> albums(LibraryKind kind) async => [
    LibraryAlbum(
      id: 'recents',
      name: '',
      count: 2,
      newestId: 'v:1',
      type: LibraryAlbumType.recents,
    ),
    LibraryAlbum(
      id: 'camera',
      name: 'DCIM',
      count: 1,
      newestId: 'v:2',
      type: LibraryAlbumType.camera,
    ),
  ];

  @override
  Future<List<LibraryAsset>> page(
    String? album,
    LibraryKind kind,
    int offset,
    int limit,
    int? fromMs,
    int? untilMs,
  ) async {
    pages.add((album, kind, offset, limit, fromMs, untilMs));
    return [
      LibraryAsset(
        id: '$offset',
        isVideo: true,
        width: 120,
        height: 80,
        createdMs: 123,
        modifiedMs: modifiedMs,
        durationMs: 555,
        isFavourite: true,
      ),
    ];
  }

  @override
  Future<LibraryFile> exportFile(String id, int token) =>
      (exports[token] = Completer<LibraryFile>()).future;

  @override
  Future<LibraryPixels> thumbnail(String id, int size, bool exact, int token) {
    sizes.add(size);
    return (thumbnails[token] = Completer<LibraryPixels>()).future;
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
    addTearDown(library.dispose);
  });

  test('forwards exact page and half-open day range without fetching earlier pages', () async {
    final from = DateTime(2026, 12, 31);
    final until = DateTime(2027);
    final page = await library.page(
      album: 'a',
      kind: PhotoKind.video,
      offset: 48000,
      limit: 32,
      from: from,
      until: until,
    );
    expect(host.pages, [
      (
        'a',
        LibraryKind.video,
        48000,
        32,
        from.millisecondsSinceEpoch,
        until.millisecondsSinceEpoch,
      ),
    ]);
    expect(page.single.id, '48000');
    expect(page.single.modifiedMs, 456);
    expect(page.single.durationMs, 555);
    expect(page.single.isLocal, isNull);
    expect(page.single.isFavourite, isTrue);
    expect(page.clear, throwsUnsupportedError);
    await expectLater(library.page(offset: -1), throwsRangeError);
    await expectLater(library.page(limit: 0), throwsRangeError);
    expect(host.pages, hasLength(1));
  });

  test(
    'cancelling one export stops only its progress and cancels once',
    () async {
      final events = <double>[];
      final a = library.export('a', onProgress: events.add);
      final b = library.export('b');
      final token = host.exports.keys.first;
      library.progress(token, .2);
      library.progress(host.exports.keys.last, .9);
      final failure = expectLater(a.result, _fails(PhotoError.cancelled));
      await a.cancel();
      await a.cancel();
      library.progress(token, .7);
      await failure;
      host.exports.values.last.complete(
        LibraryFile(path: '/cache/b.heic', name: 'b.heic', mime: 'image/heic'),
      );
      expect((await b.result).mime, 'image/heic');
      await b.cancel();
      expect(events, [.2]);
      expect(host.cancelled, [token]);
    },
  );

  test('listening is lazy and preserves the kind of change', () async {
    expect(host.observations, 0);
    final events = library.changes.take(2).toList();
    expect(host.observations, 1);
    library.changed(false);
    library.changed(true);
    expect(await events, [PhotoChange.library, PhotoChange.access]);
  });

  test('albums without an app name keep the system name', () async {
    final albums = await library.albums();
    expect(albums.first.isRecents, isTrue);
    expect(albums.first.name, 'recents');
    expect(albums.last.name, 'DCIM');
  });

  test('a modification changes the thumbnail cache key', () async {
    final before = PhotoThumbnail(library, (await library.page()).single, 64);
    host.modifiedMs++;
    final after = PhotoThumbnail(library, (await library.page()).single, 64);
    expect(before, isNot(after));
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
      LibraryPixels(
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

  test('clearing the cache keeps a visible tile loading', () async {
    final asset = (await library.page()).single;
    final stream = PhotoThumbnail(
      library,
      asset,
      64,
    ).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener((frame, _) => frame.dispose());
    stream.addListener(listener);
    PaintingBinding.instance.imageCache.clear();
    await Future<void>.value();
    expect(host.cancelled, isEmpty);
    stream.removeListener(listener);
    await Future<void>.value();
    expect(host.cancelled, [host.thumbnails.keys.single]);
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
