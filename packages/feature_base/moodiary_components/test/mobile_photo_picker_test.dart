import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'support/pump.dart';

PhotoAsset _asset(int index) => PhotoAsset(
  id: 'item$index',
  isVideo: index == 2,
  width: 1200,
  height: 3000,
  createdMs: DateTime(
    2026,
    10,
    20 - index ~/ 4,
    16,
    index % 4,
  ).millisecondsSinceEpoch,
  modifiedMs: 1,
  durationMs: index == 2 ? 18000 : 0,
  isFavourite: false,
);

class _Library extends Fake implements PhotoLibrary {
  var permission = PhotoAccess.full;
  final events = StreamController<PhotoChange>.broadcast();
  final assets = List.generate(420, _asset);
  int manages = 0;
  @override
  Future<List<PhotoAlbum>> albums({PhotoKind kind = PhotoKind.all}) async => [
    PhotoAlbum(
      id: 'recent',
      name: 'Recent',
      count: assets.length,
      newestId: 'item0',
      type: .recents,
    ),
    for (var i = 1; i < 50; i++)
      PhotoAlbum(
        id: '$i',
        name: 'Album $i',
        count: i,
        newestId: 'item0',
        type: .other,
      ),
  ];
  @override
  Future<PhotoAccess> access() async => permission;
  @override
  Future<PhotoAccess> request() async => permission = .limited;
  @override
  Future<void> presentLimitedPicker() async {
    manages++;
  }

  @override
  Stream<PhotoChange> get changes => events.stream;
  @override
  Future<List<PhotoAsset>> page({
    String? album,
    PhotoKind kind = PhotoKind.all,
    int offset = 0,
    int limit = 80,
    DateTime? from,
    DateTime? until,
  }) async {
    return assets
        .where(
          (a) =>
              (kind == .all || a.isVideo == (kind == .video)) &&
              (from == null || a.createdMs >= from.millisecondsSinceEpoch) &&
              (until == null || a.createdMs < until.millisecondsSinceEpoch),
        )
        .skip(offset)
        .take(limit)
        .toList();
  }

  @override
  PhotoOperation<PhotoPixels> thumbnail(
    String id,
    int size, {
    bool exact = false,
  }) {
    final result = Completer<PhotoPixels>();
    return PhotoOperation(result.future, () async {
      result.completeError(const PhotoException(.cancelled));
    });
  }
}

class _Camera extends Fake implements MobilePhotoCamera {
  (PhotoKind, int)? request;
  @override
  Future<PhotoAsset?> recover() async => recovered;
  PhotoAsset? recovered;
  @override
  Future<List<MobileSystemPhoto>> pickSystem(PhotoKind kind, int limit) async {
    request = (kind, limit);
    return [
      for (final id in ['b', 'a', 'c'])
        MobileSystemPhoto(XFile(id), isVideo: kind == .video),
    ];
  }
}

void main() {
  testWidgets('recovering one shot waits for explicit confirmation', (
    tester,
  ) async {
    final library = _Library();
    final camera = _Camera()..recovered = library.assets.first;
    await tester.pumpWidget(
      muiTestApp(
        const SizedBox.shrink(),
        overrides: [photoLibraryProvider.overrideWithValue(library)],
      ),
    );
    final result = MobilePhotoPickerPage.pick(
      tester.element(find.byType(MScaffold)),
      kind: .image,
      camera: camera,
    );
    await tester.pumpAndSettle();
    final album = tester.widget<MobilePhotoAlbum>(
      find.byType(MobilePhotoAlbum),
    );
    expect(album.source.selection.items.single.id, 'item0');
    await tester.tap(find.byKey(const ValueKey('item1')));
    await tester.pumpAndSettle();
    expect((await result).single.id, 'item1');
    await library.events.close();
  });

  testWidgets('preview keeps the same id across two list replacements', (
    tester,
  ) async {
    final library = _Library();
    final source = MobilePhotoSource(library);
    addTearDown(source.dispose);
    await source.start(albumOpen: true);
    await tester.pumpWidget(
      muiTestApp(
        MobilePhotoAlbum(
          source: source,
          expanded: true,
          onInsert: () {},
          onClose: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const ValueKey('item1')));
    await tester.pumpAndSettle();
    library.assets.removeAt(0);
    await source.refresh();
    await tester.pumpAndSettle();
    await source.refresh();
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.picker.a11ySelect));
    await tester.pumpAndSettle();
    expect(source.selection.items.single.id, 'item1');
    await tester.pumpWidget(const SizedBox.shrink());
    await library.events.close();
  });

  testWidgets(
    'a middle deletion keeps the grid, and the bar previews only the picks',
    (tester) async {
      final library = _Library();
      final source = MobilePhotoSource(library);
      addTearDown(source.dispose);
      await source.start(albumOpen: true);
      await tester.pumpWidget(
        muiTestApp(
          MobilePhotoAlbum(
            source: source,
            expanded: true,
            onInsert: () {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final previous = source.assets;
      library.assets.removeAt(1);
      await source.refresh();
      await tester.pumpAndSettle();
      expect(source.assets.length, previous.length);
      expect(source.assets.first, same(previous.first));
      await tester.tap(find.text(l10n.picker.preview));
      await tester.pumpAndSettle();
      expect(find.text(l10n.picker.a11ySelect), findsNothing);
      await tester.tap(find.byKey(const ValueKey('item3')));
      await tester.tap(find.byKey(const ValueKey('item0')));
      await tester.pumpAndSettle();
      expect(find.text('${l10n.picker.insert} 2'), findsOneWidget);
      await tester.tap(find.text(l10n.picker.preview));
      await tester.pumpAndSettle();
      expect(find.textContaining(l10n.picker.order(count: 1)), findsOneWidget);
      await tester.flingFrom(
        const Offset(650, 300),
        const Offset(-490, 0),
        900,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(l10n.picker.order(count: 2)), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await library.events.close();
    },
  );
  testWidgets('access changes from Settings update only open surfaces', (
    tester,
  ) async {
    final library = _Library()..permission = .deniedForever;
    final source = MobilePhotoSource(library, camera: _Camera());
    addTearDown(source.dispose);
    await source.start(albumOpen: true);
    await tester.pumpWidget(
      muiTestApp(
        MobilePhotoAlbum(
          source: source,
          expanded: true,
          onInsert: () {},
          onClose: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l10n.picker.openSettings), findsOneWidget);
    Future<void> notify(PhotoAccess access) async {
      library.permission = access;
      library.events.add(.access);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      await tester.pumpAndSettle();
    }

    await notify(.limited);
    expect(find.text(l10n.picker.limitedTip(count: 420)), findsOneWidget);
    await notify(.full);
    expect(find.text(l10n.picker.limitedManage), findsNothing);
    expect(find.byKey(const ValueKey('item0')), findsOneWidget);
    source.leave();
    await notify(.denied);
    expect(source.access, PhotoAccess.full);
    await tester.pumpWidget(const SizedBox.shrink());
    await library.events.close();
  });
  for (final kind in PhotoKind.values) {
    testWidgets('no access routes use the system picker in order for $kind', (
      tester,
    ) async {
      final library = _Library()..permission = .notDetermined;
      final camera = _Camera();
      await tester.pumpWidget(
        muiTestApp(
          const SizedBox.shrink(),
          overrides: [photoLibraryProvider.overrideWithValue(library)],
        ),
      );
      final limit = kind == PhotoKind.all ? 2 : 1;
      final result = MobilePhotoPickerPage.pick(
        tester.element(find.byType(MScaffold)),
        kind: kind,
        limit: limit,
        camera: camera,
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.picker.allow), findsOneWidget);
      await tester.tap(find.text(l10n.picker.systemPicker));
      await tester.pumpAndSettle();
      expect(camera.request, (kind, limit));
      expect((await result).map((a) => a.id), ['b', 'a'].take(limit));
      expect(library.permission, PhotoAccess.notDetermined);
      await tester.pumpWidget(const SizedBox.shrink());
      await library.events.close();
    });
  }
  testWidgets('the album list replaces the grid in place and switches albums', (
    tester,
  ) async {
    final library = _Library();
    final source = MobilePhotoSource(library);
    addTearDown(source.dispose);
    await source.start(albumOpen: true);
    await tester.pumpWidget(
      muiTestApp(
        MobilePhotoAlbum(
          source: source,
          expanded: true,
          onInsert: () {},
          onClose: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.chevronDown));
    await tester.pumpAndSettle();
    expect(find.byIcon(LucideIcons.check), findsOneWidget);
    expect(find.byKey(const ValueKey('item0')).hitTestable(), findsNothing);
    await tester.tap(find.text('Album 1'));
    await tester.pumpAndSettle();
    expect(source.album?.id, '1');
    expect(find.text('Album 2'), findsNothing);
    expect(find.byKey(const ValueKey('item0')).hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await library.events.close();
  });

  test('order, capacity and kind', () {
    final s = MobilePhotoSelection(limit: 2, kind: .image);
    expect(s.toggle(_asset(2)), isFalse);
    expect(s.add([_asset(1), _asset(0), _asset(3)]), isFalse);
    expect(s.order('item1'), 1);
    expect(s.toggle(_asset(3)), isFalse);
    s.toggle(_asset(1));
    expect(s.order('item0'), 1);
    s.dispose();
  });
  test('pages once, follows access and drops deleted selections', () async {
    final library = _Library()..permission = .notDetermined;
    final source = MobilePhotoSource(library);
    await source.start(albumOpen: true);
    expect(source.readable, isFalse);
    await source.manage();
    expect(source.access, PhotoAccess.limited);
    await source.manage();
    expect(library.manages, 1);
    expect(source.assets.first.id, 'item0');
    while (source.hasMore) {
      await source.loadMore();
    }
    expect(
      source.assets.map((a) => a.id).toSet(),
      hasLength(library.assets.length),
    );
    expect(source.assets.length, library.assets.length);
    source.selection.add([_asset(210), _asset(400)]);
    library.assets.removeAt(210);
    await source.refresh();
    source.closeAlbum();
    expect(source.selection.items.single.id, 'item400');
    library.permission = .deniedForever;
    await source.refresh();
    expect(source.selection.count, 0);
    expect(source.assets, isEmpty);
    source.dispose();
    await library.events.close();
  });
  testWidgets(
    'single image route filters videos and a preview can be swiped away',
    (tester) async {
      final library = _Library();
      await tester.pumpWidget(
        muiTestApp(
          const SizedBox.shrink(),
          overrides: [photoLibraryProvider.overrideWithValue(library)],
        ),
      );
      final result = MobilePhotoPickerPage.pick(
        tester.element(find.byType(MScaffold)),
        kind: .image,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('item2')), findsNothing);
      await tester.longPress(find.byKey(const ValueKey('item0')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.picker.a11ySelect), findsOneWidget);
      await tester.dragFrom(const Offset(400, 300), const Offset(0, 220));
      await tester.pumpAndSettle();
      expect(find.text(l10n.picker.a11ySelect), findsNothing);
      await tester.tap(find.byKey(const ValueKey('item1')));
      await tester.pumpAndSettle();
      expect((await result).single.id, 'item1');
      await tester.pumpWidget(const SizedBox.shrink());
      await library.events.close();
    },
  );
  testWidgets(
    'preview follows changes by id, closes on removal and returns a single video',
    (tester) async {
      final library = _Library();
      await tester.pumpWidget(
        muiTestApp(
          const SizedBox.shrink(),
          overrides: [photoLibraryProvider.overrideWithValue(library)],
        ),
      );
      final context = tester.element(find.byType(MScaffold));
      final result = MobilePhotoPickerPage.pick(context, kind: .video);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('item1')), findsNothing);
      await tester.longPress(find.byKey(const ValueKey('item2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.picker.a11ySelect));
      await tester.pumpAndSettle();
      expect(find.byType(MobilePhotoAlbum), findsNothing);
      expect((await result).single.id, 'item2');
      final images = MobilePhotoPickerPage.pick(context, kind: .image);
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('item0')));
      await tester.pumpAndSettle();
      library.assets.removeWhere((a) => a.id == 'item0');
      library.events.add(.library);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text(l10n.picker.a11ySelect), findsNothing);
      await tester.tap(find.byKey(const ValueKey('item1')));
      await tester.pumpAndSettle();
      expect((await images).single.id, 'item1');
      await tester.pumpWidget(const SizedBox.shrink());
      await library.events.close();
    },
  );
  for (final width in [320.0, 820.0]) {
    testWidgets(
      'recent items peek at the edge, in-place selection and library change at $width',
      (tester) async {
        final library = _Library();
        final source = MobilePhotoSource(library);
        await source.start();
        addTearDown(source.dispose);
        await tester.pumpWidget(
          muiTestApp(
            SizedBox(
              width: (width.clamp(0, 544) - 115).toDouble(),
              height: 112,
              child: MobilePhotoStrip(source: source),
            ),
          ),
        );
        final strip = tester.getRect(find.byType(MobilePhotoStrip));
        final first = tester.getRect(find.byKey(const ValueKey('item0')));
        final third = tester.getRect(find.byKey(const ValueKey('item2')));
        expect(first.left, closeTo(strip.left, .01));
        expect(third.left, lessThan(strip.right));
        expect(third.right, greaterThan(strip.right));
        await tester.tapAt(third.center);
        await tester.tapAt(first.center);
        await tester.pumpAndSettle();
        expect(source.selection.order('item2'), 1);
        expect(source.selection.order('item0'), 2);
        library.assets.removeAt(2);
        library.events.add(.library);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(source.selection.order('item0'), 1);
        source.leave();
        expect(source.selection.count, 0);
        await tester.pumpWidget(const SizedBox.shrink());
        await library.events.close();
      },
    );
  }
  testWidgets('preview, select and insert at 320 with large text', (
    tester,
  ) async {
    final library = _Library();
    final source = MobilePhotoSource(library);
    await source.start(albumOpen: true);
    addTearDown(source.dispose);
    var inserted = false;
    await tester.pumpWidget(
      muiTestApp(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: SizedBox(
            width: 320,
            height: 540,
            child: MobilePhotoAlbum(
              source: source,
              expanded: true,
              onClose: () {},
              onInsert: () => inserted = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const ValueKey('item0')));
    await tester.pumpAndSettle();
    await tester.flingFrom(const Offset(650, 300), const Offset(-490, 0), 900);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.picker.a11ySelect));
    await tester.pumpAndSettle();
    expect(source.selection.items.single.id, 'item1');
    await tester.tap(find.text('${l10n.picker.insert} 1').last);
    await tester.pumpAndSettle();
    expect(inserted, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await library.events.close();
  });
}
