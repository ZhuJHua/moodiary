import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_editor/src/toolbar/editor_toolbar_host.dart';
import 'package:moodiary_editor/src/toolbar/mobile_editor_toolbar.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/testing.dart';

class _Library extends Fake implements PhotoLibrary {
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<PhotoAccess> access() async => .full;
  @override
  Future<List<PhotoAsset>> page({
    String? album,
    PhotoKind kind = PhotoKind.all,
    int offset = 0,
    int limit = 80,
  }) async => List.generate(
    15,
    (i) => PhotoAsset(
      id: 'photo-$i',
      isVideo: false,
      width: 640,
      height: 480,
      createdMs: 1000,
      modifiedMs: 1,
      durationMs: 0,
    ),
  );
  @override
  PhotoOperation<PhotoPixels> thumbnail(
    String id,
    int size, {
    bool exact = false,
  }) => PhotoOperation(Completer<PhotoPixels>().future, () async {});
  @override
  Future<List<PhotoAlbum>> albums({PhotoKind kind = PhotoKind.all}) async => [
    const PhotoAlbum(
      id: 'friends',
      name: 'Friends',
      count: 12200,
      newestId: 'photo-0',
      type: PhotoAlbumType.other,
    ),
  ];
}

class _Camera extends Fake implements MobilePhotoCamera {
  @override
  Future<PhotoAsset?> recover() async => null;
  @override
  Future<PhotoAsset?> capture({required bool video}) async {
    expect(video, isFalse);
    return (await _Library().page())[4];
  }
}

void main() {
  testWidgets(
    'album replaces the panel under a fixed toolbar and keeps picks across panels',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      ToolbarPrefs.save([.image, .bold, .format]);
      final controller = MoodiaryEditorController();
      final inserted = <PhotoAsset>[];
      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            textScaler: const TextScaler.linear(2),
            home: MScaffold(
              appBar: const MAppBar(),
              avoidKeyboard: false,
              body: EditorToolbarHost(
                controller: controller,
                editable: true,
                library: _Library(),
                camera: _Camera(),
                onInsertMedia: (_) async {},
                onInsertPhotos: inserted.addAll,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      final strip = find.byType(MobilePhotoStrip);
      final source = tester.widget<MobilePhotoStrip>(strip).source;
      await tester.tap(find.byKey(const ValueKey('photo-1')));
      await tester.pumpAndSettle();
      expect(controller.panel.panel, EditorPanel.insert);
      expect(find.byIcon(LucideIcons.bold), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.images));
      double albumTop() => tester.getTopLeft(find.byType(MobilePhotoAlbum)).dy;
      double toolbarBottom() =>
          tester.getBottomLeft(find.byType(MobileEditorToolbar)).dy;
      await tester.pumpAndSettle();
      expect(albumTop(), moreOrLessEquals(toolbarBottom()));
      expect(controller.panel.panel, EditorPanel.photo);
      expect(source.selection.count, 1);
      final cameraTile = find.text(l10n.picker.capture);
      await tester.tap(find.byIcon(LucideIcons.chevronDown).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Friends'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.maximize2));
      await tester.pumpAndSettle();
      expect(find.text('${l10n.picker.insert} 1'), findsOneWidget);
      await tester.tap(cameraTile);
      await tester.pumpAndSettle();
      expect(source.selection.items.map((a) => a.id), ['photo-1', 'photo-4']);
      expect(inserted, isEmpty);
      final top = tester.getTopLeft(find.byType(MobilePhotoAlbum)).dy;
      await tester.flingFrom(Offset(160, top + 6), const Offset(0, 160), 600);
      await tester.pumpAndSettle();
      expect(find.text('${l10n.picker.insert} 2'), findsNothing);
      expect(source.selection.count, 2);
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      expect(controller.panel.panel, EditorPanel.insert);
      expect(source.selection.count, 2);
      await tester.tap(find.byIcon(LucideIcons.images));
      await tester.pumpAndSettle();
      expect(find.byType(MobilePhotoAlbum), findsOneWidget);
      await tester.tap(find.text(l10n.picker.insert));
      await tester.pumpAndSettle();
      expect(inserted.map((a) => a.id), ['photo-1', 'photo-4']);
      expect(source.selection.count, 0);
      (controller.focusTarget as ValueNotifier<EditorFocusTarget>).value =
          .editor;
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.image));
      await tester.pumpAndSettle();
      expect(find.byType(MobilePhotoAlbum), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.maximize2));
      await tester.pumpAndSettle();
      expect(controller.dismissTransient!(), isTrue);
      await tester.pumpAndSettle();
      expect(controller.panel.panel, EditorPanel.photo);
      await tester.tap(find.byIcon(LucideIcons.image));
      await tester.pumpAndSettle();
      expect(find.byType(MobilePhotoAlbum), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
