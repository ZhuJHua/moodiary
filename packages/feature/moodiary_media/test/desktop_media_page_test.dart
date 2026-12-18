import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_media/moodiary_media.dart';
import 'package:moodiary_media/src/media_metadata.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:mui/testing.dart';

class _Repository extends Fake implements DiaryRepository {
  bool fail = false;
  final locked = ValueNotifier(false);
  final launches = <String>[];
  final writes = <String>[];
  String? folder;
  Completer<void>? copyGate;
  File? staged;
  StreamController<DiaryEvent>? events;
  bool failNextPage = false;
  int? failedOffset;
  int count = 3;
  bool failVideo = false;
  int fullscreenRequests = 0;
  int folderRequests = 0;
  Completer<void>? pending;
  final offsets = <int>[];
  bool ready = false;
  bool hasAudio = false;
  final missing = <int>{};
  String? renamed;
  String? opened;
  String? saved;
  int copies = 0;
  final details = <bool>[];
  final ports = <_Port>[];
  @override
  Stream<DiaryEvent> get diaryEvents => events?.stream ?? const Stream.empty();
  @override
  Future<Diary?> getDiaryByBusinessId(String id) async =>
      Diary.empty(type: .tiptap).copyWith(id: id, contentText: 'Diary $id');
  @override
  Future<int> renameMedia(
    MediaType type,
    String fileName,
    String? name, {
    Future<void> Function(Diary)? onWritten,
  }) async {
    renamed = name;
    events?.add(
      DiaryUpdated(
        Diary.empty(type: .tiptap).copyWith(
          id: '60',
          time: time(60),
          fileName: [fileName],
          content: jsonEncode({
            'type': 'doc',
            'attrs': {'v': 3},
            'content': [
              {
                'type': 'attachment',
                'attrs': {'src': fileName, 'name': name, 'size': 1},
              },
            ],
          }),
        ),
      ),
    );
    await onWritten?.call(Diary.empty(type: .tiptap).copyWith(id: '1'));
    return 1;
  }

  DateTime time(int n) => count <= 3
      ? DateTime(2026, 12, n == 3 ? 7 : 13)
      : DateTime(2026, 12, n <= 61 ? 13 : 12, 12, 0, -n);

  @override
  Future<List<MediaItem>> getMediaItems({
    required MediaType type,
    int? offset,
    int? limit,
  }) async {
    offsets.add(offset ?? 0);
    if (fail ||
        (failedOffset != null && offset == failedOffset) ||
        (failNextPage && offset != 0)) {
      throw StateError('read');
    }
    if (type == .audio && !hasAudio) return [];
    return [
      for (
        var n = (offset ?? 0) + 1;
        n <= count && n <= (offset ?? 0) + (limit ?? count);
        n++
      )
        MediaItem(
          fileName: '${type.value}-$n.bin',
          diaryId: '$n',
          time: time(n),
          name: 'Notes $n.pdf',
        ),
    ];
  }
}

class _File extends Fake implements File {
  @override
  final String path;
  final _Repository? repo;
  _File(this.path, [this.repo]);
  @override
  Future<File> copy(String newPath) async {
    final file = File(newPath)..writeAsStringSync('original');
    repo!.staged = file;
    await repo!.copyGate?.future;
    return file;
  }

  @override
  Future<bool> exists() async => true;
}

class _Port extends Fake implements VideoPlaybackPort {
  bool played = false, disposed = false;
  bool fail = false;
  Completer<void>? cleanup;
  Duration? seek;
  @override
  Stream<VideoPortSnapshot> get snapshots => const Stream.empty();
  @override
  VideoPortSnapshot get snapshot => const VideoPortSnapshot(
    isInitialized: true,
    isPlaying: false,
    isBuffering: false,
    isCompleted: false,
    position: Duration.zero,
    duration: Duration(seconds: 42),
    width: 1920,
    height: 1080,
    rotationDegrees: 0,
    errorMessage: null,
  );
  @override
  Future<void> initialize() async {
    if (fail) throw StateError('create failed');
  }

  @override
  Future<void> play() async {
    played = true;
  }

  @override
  Future<void> pause() async {}
  @override
  Future<void> seekTo(Duration position) async {
    seek = position;
  }

  @override
  Future<void> setVolume(double v) async {}
  @override
  Future<void> setPlaybackSpeed(double v) async {}
  @override
  Future<void> setLooping(bool v) async {}
  @override
  Future<void> dispose() async {
    disposed = true;
    await cleanup?.future;
  }
}

Future<void> _showMedia(
  WidgetTester tester,
  _Repository repo, {
  double width = 1200,
  int? target,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        diaryRepositoryProvider.overrideWithValue(repo),
        videoPlayerPortFactoryProvider.overrideWithValue((_) {
          final port = _Port()..fail = repo.failVideo;
          repo.ports.add(port);
          return port;
        }),
        videoSurfaceBuilderProvider.overrideWithValue(
          (_) => const Text('surface'),
        ),
        for (var n = 1; n <= 3; n++)
          audioDurationProvider('audio-$n.bin')
              .overrideWith((_) async => const Duration(seconds: 84)),
        for (final kind in MediaType.values)
          for (var n = 1; n <= repo.count; n++)
            localMediaProvider(kind, '${kind.value}-$n.bin').overrideWith((
              _,
            ) async {
              if (n == 3) await repo.pending?.future;
              return repo.ready && !repo.missing.contains(n)
                  ? (
                      file: _File('${kind.value}-$n.bin', repo),
                      bytes: 1536,
                      modified: DateTime(2026),
                    )
                  : null;
            }),
        for (var n = 1; n <= 3; n++)
          visualInfoProvider(.image, 'image-$n.bin').overrideWith(
            (_) async => (width: 800, height: 600, duration: null),
          ),
      ],
      child: TranslationProvider(
        child: MuiTestApp(
          platform: TargetPlatform.macOS,
          density: const MuiDensity.pointer(),
          home: DesktopMediaPage(
            locked: repo.locked,
            launch: (path, {mime, required canDeliver}) async {
              repo.launches.add(path);
              return true;
            },
            initialType: target == null ? .image : .file,
            initialDiaryId: target?.toString(),
            initialFileName: target == null ? null : 'file-$target.bin',
            details: true,
            onDetailsAvailable: repo.details.add,
            gridSize: 1,
            onGridSize: (_) {},
            openDiary: (id) => repo.opened = id,
            pickFolder: () async {
              repo.folderRequests++;
              return repo.folder;
            },
            saveFile: (_, name, {folder, required canDeliver}) async {
              repo.writes.add(name);
              repo.saved = name;
              return true;
            },
            copyImage: (_) {
              repo.copies++;
              return true;
            },
            fullScreen: () => false,
            setFullScreen: (_) => repo.fullscreenRequests++,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    setupPluralResolvers();
    final root = Directory.systemTemp.createTempSync('media-desktop-');
    addTearDown(() => root.deleteSync(recursive: true));
    PlatformService.get().applicationSupportPath = root.path;
    PlatformService.get().applicationCachePath = root.createTempSync().path;
    await AppFiles.initCreateDir();
  });
  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 80 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue);
  }

  testWidgets(
    'lock and unlock during external copy discards it without launching',
    (tester) async {
      final repo = _Repository()
        ..ready = true
        ..copyGate = Completer<void>();
      await _showMedia(tester, repo, target: 1);
      await tester.tap(find.text(l10n.media.openWith));
      await waitFor(tester, () => repo.staged != null);
      repo.locked.value = true;
      repo.locked.value = false;
      repo.copyGate!.complete();
      await waitFor(tester, () => !repo.staged!.parent.existsSync());
      expect(repo.launches, isEmpty);
    },
  );
  testWidgets('opening another attachment retains the edited working copy', (
    tester,
  ) async {
    final repo = _Repository()..ready = true;
    await _showMedia(tester, repo, target: 1);
    await tester.tap(find.text(l10n.media.openWith));
    await waitFor(tester, () => repo.launches.length == 1);
    final first = File(repo.launches.first)..writeAsStringSync('external edit');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.media.openWith));
    await waitFor(tester, () => repo.launches.length == 2);
    expect(File(repo.launches.last).parent.path, isNot(first.parent.path));
    expect(first.readAsStringSync(), 'external edit');
    expect(File(repo.launches.last).readAsStringSync(), 'original');
  });
  for (final all in [true, false]) {
    testWidgets(
      'select ${all ? "all" : "day"} exports across a page boundary',
      (tester) async {
        final repo = _Repository()
          ..count = 62
          ..ready = true
          ..folder = 'folder';
        await _showMedia(tester, repo, target: 1);
        await tap(tester, l10n.media.select);
        expect(repo.offsets, [0]);
        await tap(tester, all ? l10n.desktop.selectAll : l10n.media.selectDay);
        expect(repo.offsets, [0, 60]);
        await tap(tester, l10n.media.exportFolder);
        expect(repo.writes, hasLength(all ? 62 : 61));
        expect(repo.writes.last, all ? 'Notes 62.pdf' : 'Notes 61.pdf');
      },
    );
  }
  testWidgets('refresh keeps the entire checked set before export', (
    tester,
  ) async {
    final repo = _Repository()
      ..count = 61
      ..ready = true
      ..folder = 'folder';
    await _showMedia(tester, repo, target: 1);
    await tap(tester, l10n.media.select);
    await tap(tester, l10n.desktop.selectAll);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    await tap(tester, l10n.media.exportFolder);
    expect(repo.offsets, containsAllInOrder([0, 60, 0, 60]));
    expect(repo.writes, hasLength(61));
  });
  testWidgets(
    'retry paginates past newer days to restore a day spanning pages two and three',
    (tester) async {
      final repo = _Repository()
        ..count = 125
        ..ready = true
        ..failedOffset = 120
        ..folder = 'folder';
      await _showMedia(tester, repo, target: 1);
      await tester.scrollUntilVisible(
        find.text('Notes 59.pdf'),
        400,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tap(tester, l10n.media.select);
      expect(repo.offsets, [0, 60]);
      await tap(tester, l10n.media.selectDay);
      expect(find.text(l10n.media.loadError), findsOneWidget);
      repo.failedOffset = null;
      await tap(tester, l10n.common.retry);
      expect(repo.offsets, [0, 60, 120, 0, 60, 120]);
      await tap(tester, l10n.media.exportFolder);
      expect(repo.writes, [for (var i = 62; i <= 125; i++) 'Notes $i.pdf']);
    },
  );

  testWidgets('selection pagination failure blocks export until retry', (
    tester,
  ) async {
    final repo = _Repository()
      ..count = 61
      ..ready = true
      ..failNextPage = true
      ..folder = 'folder';
    await _showMedia(tester, repo, target: 1);
    await tap(tester, l10n.media.select);
    await tap(tester, l10n.desktop.selectAll);
    expect(find.text(l10n.media.loadError), findsOneWidget);
    expect(find.text(l10n.media.exportFolder), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(repo.folderRequests, 0);
    repo.failNextPage = false;
    await tap(tester, l10n.common.retry);
    await tap(tester, l10n.media.exportFolder);
    expect(repo.writes, hasLength(61));
  });
  testWidgets(
    'rename event at the loaded boundary preserves inspector identity',
    (tester) async {
      final repo = _Repository()
        ..count = 61
        ..ready = true
        ..failNextPage = true
        ..events = StreamController<DiaryEvent>.broadcast();
      addTearDown(repo.events!.close);
      await _showMedia(tester, repo, target: 60);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DesktopMediaPage)),
        listen: false,
      );
      final provider = mediaItemsProvider(type: .file);
      expect(container.read(provider).requireValue.hasMore, isTrue);
      await tester.tap(find.byIcon(LucideIcons.pencil));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'Changed.pdf');
      await tester.tap(find.text(l10n.media.rename).last);
      await tester.pumpAndSettle();
      final items = container.read(provider).requireValue.items;
      expect(items[59].name, 'Changed.pdf');
      expect(items[59].diaryId, '60');
      await tap(tester, l10n.media.exportOne);
      expect(repo.saved, 'Changed.pdf');
    },
  );
  testWidgets('refresh resolves the linked item again before allowing export', (
    tester,
  ) async {
    final repo = _Repository()
      ..count = 61
      ..ready = true;
    await _showMedia(tester, repo, target: 61);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    await tap(tester, l10n.media.exportOne);
    expect(repo.saved, 'Notes 61.pdf');
    expect(repo.offsets, containsAllInOrder([0, 60, 0, 60]));
  });
  testWidgets(
    'retry, empty tab and populated tab update details availability',
    (tester) async {
      final repo = _Repository()..fail = true;
      await _showMedia(tester, repo);
      expect(find.text(l10n.media.loadError), findsOneWidget);
      expect(repo.details.last, isFalse);
      repo.fail = false;
      await tap(tester, l10n.common.retry);
      expect(repo.details.last, isTrue);
      await tap(tester, l10n.common.audio);
      expect(find.text(l10n.media.emptyAudio), findsOneWidget);
      expect(repo.details.last, isFalse);
    },
  );
  testWidgets(
    'waiting files allow rename, recheck, export and diary navigation',
    (tester) async {
      final repo = _Repository();
      await _showMedia(tester, repo, width: 740);
      await tap(tester, l10n.media.files);
      expect(find.text(l10n.media.waitingHint), findsOneWidget);
      expect(find.text(l10n.media.exportOne), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.pencil));
      await tester.pumpAndSettle();
      expect(find.text(l10n.media.renameHint), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .controller
            .selection,
        const TextSelection(baseOffset: 0, extentOffset: 7),
      );
      await tester.enterText(find.byType(EditableText), 'bad/name');
      await tester.tap(find.text(l10n.media.rename).last);
      await tester.pumpAndSettle();
      expect(find.text(l10n.media.invalidName), findsOneWidget);
      expect(repo.renamed, isNull);
      final registry = ProviderScope.containerOf(
        tester.element(find.byType(DesktopMediaPage)),
        listen: false,
      ).read(openDiaryRegistryProvider);
      final calls = <String>[];
      registry.registerFlush(() async {
        calls.add('flush');
        return true;
      });
      registry.registerMediaReload((diary) async => calls.add(diary.id));
      await tester.enterText(find.byType(EditableText), 'Changed.pdf');
      await tester.tap(find.text(l10n.media.rename).last);
      await tester.pumpAndSettle();
      expect(repo.renamed, 'Changed.pdf');
      expect(calls, ['flush', '1']);
      repo.ready = true;
      await tap(tester, l10n.media.checkAgain);
      await tap(tester, l10n.media.exportOne);
      expect(repo.saved, 'Notes 1.pdf');
      await tap(tester, 'Diary 1');
      expect(repo.opened, '1');
    },
  );
  testWidgets(
    'audio rows show duration and an inline player for the current recording',
    (tester) async {
      final repo = _Repository()
        ..ready = true
        ..hasAudio = true;
      await _showMedia(tester, repo);
      await tap(tester, l10n.common.audio);
      expect(find.byType(MAudioScrubBar), findsOneWidget);
      expect(find.text('1:24'), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('Diary 2'), findsNWidgets(2));
    },
  );
  testWidgets(
    'select all waits for slow local files and excludes waiting ones',
    (tester) async {
      final repo = _Repository()
        ..ready = true
        ..missing.add(2)
        ..pending = Completer<void>();
      await _showMedia(tester, repo);
      await tap(tester, l10n.media.files);
      await tester.tap(find.text(l10n.media.select));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      MButton button(String label) => tester.widget<MButton>(
        find.ancestor(
          of: find.text(label).first,
          matching: find.byType(MButton),
        ),
      );
      expect(button(l10n.desktop.selectAll).onPressed, isNull);
      expect(button(l10n.media.selectDay).onPressed, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(button(l10n.media.exportFolder).onPressed, isNull);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      expect(repo.folderRequests, 0);
      repo.pending!.complete();
      await tester.pumpAndSettle();
      await tap(tester, l10n.desktop.selectAll);
      expect(find.textContaining('3.00 KB'), findsOneWidget);
      await tap(tester, l10n.media.exportFolder);
      expect(repo.folderRequests, 1);
    },
  );
  testWidgets('a media link resolves the requested diary beyond page one', (
    tester,
  ) async {
    final repo = _Repository()..count = 61;
    await _showMedia(tester, repo, target: 61);
    expect(repo.offsets, containsAllInOrder([0, 60]));
    await tap(tester, 'Diary 61');
    expect(repo.opened, '61');
  });
  testWidgets('a failed linked page can retry and reports a missing target', (
    tester,
  ) async {
    final repo = _Repository()
      ..count = 61
      ..failNextPage = true;
    await _showMedia(tester, repo, target: 62);
    expect(find.text(l10n.media.loadError), findsOneWidget);
    expect(find.text('Diary 1'), findsNothing);
    repo.failNextPage = false;
    await tap(tester, l10n.common.retry);
    expect(find.text(l10n.media.linkMissing), findsOneWidget);
    expect(find.text('Diary 1'), findsNothing);
  });
  testWidgets('holding space through viewer entry does not dismiss it', (
    tester,
  ) async {
    final repo = _Repository()..ready = true;
    await _showMedia(tester, repo);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
  });
  testWidgets(
    'failed native creation and hanging cleanup release the probe queue',
    (tester) async {
      final stuck = _Port()
        ..fail = true
        ..cleanup = Completer<void>();
      final valid = _Port();
      final queue = [stuck, valid].iterator;
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          videoPlayerPortFactoryProvider.overrideWithValue((_) {
            queue.moveNext();
            return queue.current;
          }),
          for (final name in ['broken.mp4', 'valid.mp4'])
            localMediaProvider(.video, name).overrideWith(
              (_) async =>
                  (file: _File(name), bytes: 10, modified: DateTime(2026)),
            ),
        ],
      );
      final first = visualInfoProvider(.video, 'broken.mp4'),
          second = visualInfoProvider(.video, 'valid.mp4');
      container.listen(first, (_, _) {});
      container.listen(second, (_, _) {});
      await tester.pump();
      expect(stuck.disposed, isTrue);
      expect(valid.disposed, isFalse);
      await tester.pump(const Duration(seconds: 3));
      expect(container.read(first).hasError, isTrue);
      expect(container.read(second).requireValue?.width, 1920);
      expect(valid.disposed, isTrue);
      stuck.cleanup!.complete();
      await tester.pump();
    },
  );
  testWidgets('retry disappears after the fifth failed playback attempt', (
    tester,
  ) async {
    final repo = _Repository()..ready = true;
    await _showMedia(tester, repo);
    await tap(tester, l10n.media.videos);
    repo.failVideo = true;
    final probes = repo.ports.length;
    await tap(tester, l10n.media.playVideo);
    for (var attempt = 1; attempt < 5; attempt++) {
      await tap(tester, l10n.common.retry);
    }
    expect(repo.ports.length - probes, 5);
    expect(find.text(l10n.common.retry), findsNothing);
  });
  testWidgets('select all excludes waiting files from the count and total', (
    tester,
  ) async {
    final repo = _Repository()
      ..ready = true
      ..missing.add(2);
    await _showMedia(tester, repo);
    await tap(tester, l10n.media.files);
    await tap(tester, l10n.media.select);
    await tap(tester, l10n.desktop.selectAll);
    expect(find.textContaining('3.00 KB'), findsOneWidget);
    expect(find.text(l10n.media.clearDay), findsNWidgets(2));
    await tap(tester, l10n.media.clearDay);
    expect(find.textContaining('· 1.50 KB'), findsOneWidget);
  });
  testWidgets(
    'day selection, all and canceled folder choice preserve selection until Escape',
    (tester) async {
      final repo = _Repository()..ready = true;
      await _showMedia(tester, repo);
      await tap(tester, l10n.media.select);
      await tap(tester, l10n.media.selectDay);
      expect(find.text(l10n.media.clearDay), findsOneWidget);
      expect(find.textContaining('3.00 KB'), findsOneWidget);
      await tap(tester, l10n.desktop.selectAll);
      expect(find.text(l10n.media.clearDay), findsNWidgets(2));
      await tap(tester, l10n.media.exportFolder);
      expect(find.text(l10n.media.clearAll), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(repo.details.last, isTrue);
    },
  );
  testWidgets(
    'image viewer zooms, steps across days and returns to the last entry',
    (tester) async {
      final repo = _Repository()..ready = true;
      await _showMedia(tester, repo);
      await tap(tester, l10n.media.view);
      expect(find.text('1 / 3'), findsOneWidget);
      expect(tester.element(find.text('1 / 3')).theme.isDark, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pump();
      expect(find.text('125%'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
      }
      expect(find.text('3 / 3'), findsOneWidget);
      await tap(tester, l10n.media.copyImage);
      expect(repo.copies, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Diary 3'), findsOneWidget);
    },
  );
  testWidgets(
    'video uses the bound player surface and releases probes and player',
    (tester) async {
      final repo = _Repository()..ready = true;
      await _showMedia(tester, repo);
      await tap(tester, l10n.media.videos);
      expect(find.text('0:42'), findsWidgets);
      expect(repo.ports.every((p) => p.disposed), isTrue);
      await tap(tester, l10n.media.playVideo);
      expect(find.text('surface'), findsOneWidget);
      expect(repo.ports.last.played, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyF);
      expect(repo.fullscreenRequests, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(repo.ports.last.seek, const Duration(seconds: 5));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(repo.ports.every((p) => p.disposed), isTrue);
    },
  );
}
