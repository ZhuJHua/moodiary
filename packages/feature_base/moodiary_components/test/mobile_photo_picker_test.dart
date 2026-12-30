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
);

class _Library extends Fake implements PhotoLibrary {
  var permission = PhotoAccess.full;
  final events = StreamController<void>.broadcast();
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
  Future<PhotoAccess> request() async {
    if (permission == .deniedForever) return permission;
    return permission = .limited;
  }

  @override
  Future<void> presentLimitedPicker() async {
    manages++;
  }

  @override
  Stream<void> get changes => events.stream;
  @override
  Future<List<PhotoAsset>> page({
    String? album,
    PhotoKind kind = PhotoKind.all,
    int offset = 0,
    int limit = 80,
  }) async {
    return assets
        .where((a) => kind == .all || a.isVideo == (kind == .video))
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

void main() {
  testWidgets('denied access offers only Settings', (tester) async {
    final library = _Library()..permission = .deniedForever;
    await tester.pumpWidget(
      muiTestApp(
        const SizedBox.shrink(),
        overrides: [photoLibraryProvider.overrideWithValue(library)],
      ),
    );
    unawaited(
      MobilePhotoPickerPage.pick(
        tester.element(find.byType(MScaffold)),
        kind: .image,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l10n.picker.openSettings), findsOneWidget);
    expect(find.text(l10n.picker.capture), findsNothing);
    library.permission = .full;
    library.events.add(null);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('item0')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await library.events.close();
  });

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
          onCapture: () {},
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

  test('order and capacity', () {
    final s = MobilePhotoSelection(limit: 2);
    s.pick(_asset(1));
    s.pick(_asset(0));
    expect(s.order('item1'), 1);
    expect(s.pick(_asset(3)), isFalse);
    s.pick(_asset(1));
    expect(s.order('item0'), 1);
    s.dispose();
  });
  test('pages through the album and follows access', () async {
    final library = _Library()..permission = .notDetermined;
    final source = MobilePhotoSource(library);
    await source.start();
    expect(source.readable, isFalse);
    await source.openAlbum();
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
    source.selection.pick(_asset(400));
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
  testWidgets('recent items peek at the edge and select in place', (
    tester,
  ) async {
    final library = _Library();
    final source = MobilePhotoSource(library);
    await source.start();
    addTearDown(source.dispose);
    await tester.pumpWidget(
      muiTestApp(
        SizedBox(
          width: 205,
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
    source.leave();
    expect(source.selection.count, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await library.events.close();
  });

  testWidgets('preview, select and insert', (tester) async {
    final library = _Library();
    final source = MobilePhotoSource(library);
    await source.start(albumOpen: true);
    addTearDown(source.dispose);
    var inserted = false;
    await tester.pumpWidget(
      muiTestApp(
        MobilePhotoAlbum(
          onCapture: () {},
          source: source,
          expanded: true,
          onClose: () {},
          onInsert: () => inserted = true,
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
