import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/shell/commands.dart';
import 'package:moodiary_desktop/app/window/exit_barrier.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_lock/moodiary_lock.dart';
import 'package:moodiary_media/moodiary_media.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:mui/testing.dart';

class _SlowSource extends Fake implements File {
  final resume = Completer<void>();
  bool copying = false;
  @override
  Stream<List<int>> openRead([int? start, int? end]) async* {
    yield [1, 2, 3];
    copying = true;
    await resume.future;
    yield [4, 5, 6];
  }
}

class _Repository extends Fake implements DiaryRepository {
  @override
  Stream<DiaryEvent> get diaryEvents => const Stream.empty();
  @override
  Future<Diary?> getDiaryByBusinessId(String id) async => null;
  @override
  Future<List<MediaItem>> getMediaItems({
    required MediaType type,
    int? offset,
    int? limit,
  }) async => [
    MediaItem(
      fileName: '${type.value}-test.bin',
      diaryId: 'entry',
      time: DateTime(2026),
    ),
  ];
}

class _Audio extends Fake implements AudioPlaybackController {
  _Audio(this.path, this.gate);
  @override
  final String path;
  final Completer<void>? gate;
  @override
  final progress = ValueNotifier(AudioProgress.zero);
  bool playing = false;
  @override
  Future<void> prepare() async => gate?.future;
  @override
  Future<void> toggle() async {
    playing = !playing;
  }

  @override
  Future<void> pause() async {
    playing = false;
  }

  @override
  void dispose() => progress.dispose();
}

class _Video extends Fake implements VideoPlaybackPort {
  _Video(this.gate);
  final Completer<void>? gate;
  bool playing = false;
  @override
  Stream<VideoPortSnapshot> get snapshots => changes.stream;
  final changes = StreamController<VideoPortSnapshot>.broadcast();
  @override
  VideoPortSnapshot get snapshot => VideoPortSnapshot(
    isInitialized: true,
    isPlaying: playing,
    isBuffering: false,
    isCompleted: false,
    position: Duration.zero,
    duration: const Duration(seconds: 42),
    width: 640,
    height: 480,
    rotationDegrees: 0,
    errorMessage: null,
  );
  @override
  Future<void> initialize() async => gate?.future;
  @override
  Future<void> play() async {
    playing = true;
    changes.add(snapshot);
  }

  @override
  Future<void> pause() async {
    playing = false;
    changes.add(snapshot);
  }

  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setLooping(bool looping) async {}
  @override
  Future<void> setPlaybackSpeed(double speed) async {}
  @override
  Future<void> dispose() => changes.close();
}

void main() {
  setUpAll(() async {
    setupPluralResolvers();
    final root = Directory.systemTemp.createTempSync('lock-media-');
    addTearDown(() => root.deleteSync(recursive: true));
    PlatformService.get().applicationSupportPath = root.path;
    await AppFiles.initCreateDir();
    for (final kind in ['video', 'audio', 'file']) {
      File(AppFiles.getRealPath(kind, '$kind-test.bin')).writeAsBytesSync([1]);
    }
  });
  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 60 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(ready(), isTrue);
  }

  for (final (bulk, failCleanup) in [
    (false, false),
    (true, false),
    (true, true),
  ]) {
    testWidgets(
      'quit waits for ${bulk ? "bulk" : "single"} export ${failCleanup ? "cleanup failure" : "cleanup"}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final barrier = ExitBarrier(flush: () async => true, reveal: () {})
          ..navigatorKey = GlobalKey<NavigatorState>();
        final source = _SlowSource();
        final dir = Directory.systemTemp.createTempSync('media-quit-');
        addTearDown(() => dir.deleteSync(recursive: true));
        final target = File.fromUri(dir.uri.resolve('old.bin'))
          ..writeAsStringSync('original');
        const panel = BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.moodiary_native.FileStagingApi.showSavePanel',
          FileStagingApi.pigeonChannelCodec,
        );
        tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
          panel,
          (_) async => [target.path],
        );
        const mac = BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.moodiary_native.FileStagingApi.replacementDirectory',
          FileStagingApi.pigeonChannelCodec,
        );
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockDecodedMessageHandler<Object?>(
          mac,
          (_) async => [dir.createTempSync().path],
        );
        addTearDown(
          () => messenger.setMockDecodedMessageHandler<Object?>(mac, null),
        );
        late bool Function() allowed;
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              diaryRepositoryProvider.overrideWithValue(_Repository()),
            ],
            child: TranslationProvider(
              child: MuiTestApp(
                navigatorKey: barrier.navigatorKey,
                navigatorObservers: [
                  MBlockingTaskObserver(coversTasks: barrier.coversTasks),
                ],
                builder: (_, child) =>
                    ExitInputGuard(barrier: barrier, child: child!),
                density: const MuiDensity.pointer(),
                home: DesktopMediaPage(
                  initialType: .file,
                  details: true,
                  gridSize: 1,
                  onGridSize: (_) {},
                  openDiary: (_) {},
                  pickFolder: () async => dir.path,
                  saveFile: (_, name, {folder, required canDeliver}) {
                    expect(folder, bulk ? dir.path : null);
                    allowed = canDeliver;
                    return FileDelivery.save(
                      source,
                      name,
                      folder: folder,
                      canDeliver: canDeliver,
                    );
                  },
                  fullScreen: () => false,
                  setFullScreen: (_) {},
                ),
              ),
            ),
          ),
        );
        await waitFor(
          tester,
          () => find.text(l10n.media.download).evaluate().isNotEmpty,
        );
        await tester.pumpAndSettle();
        if (bulk) {
          await tester.tap(find.text(l10n.media.select));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.common.selectAll));
          await tester.pumpAndSettle();
        }
        await tester.tap(
          find.text(bulk ? l10n.media.downloadToFolder : l10n.media.download),
        );
        await waitFor(tester, () => source.copying);
        final stage = dir.listSync().whereType<Directory>().single;
        expect(File.fromUri(stage.uri.resolve('payload')).readAsBytesSync(), [
          1,
          2,
          3,
        ]);
        final decision = barrier.request();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text(l10n.desktop.exportRunning), findsOneWidget);
        await tester.tap(find.text(l10n.desktop.continueExport));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(await decision, ExitDecision.cancel);
        expect(allowed(), isTrue);
        ExitDecision? result;
        final quit = barrier.request().then((decision) => result = decision);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text(l10n.desktop.cancelQuit));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(result, isNull);
        expect(allowed(), isFalse);
        if (failCleanup) File.fromUri(stage.uri.resolve('busy')).createSync();
        source.resume.complete();
        await waitFor(tester, () => result != null);
        expect(
          await quit,
          failCleanup ? ExitDecision.cancel : ExitDecision.discard,
        );
        if (failCleanup) {
          expect(barrier.blocked.value, isFalse);
          expect(
            File.fromUri(stage.uri.resolve('payload')).existsSync(),
            isFalse,
          );
        } else {
          expect(dir.listSync().map((f) => f.path), [target.path]);
        }
        expect(target.readAsStringSync(), 'original');
        await tester.pumpAndSettle();
        expect(await barrier.request(), ExitDecision.saved);
      },
    );
  }
  for (final kind in [MediaType.video, MediaType.audio]) {
    for (final pending in [false, true]) {
      for (final manual in [
        false,
        if (kind == MediaType.video && !pending) true,
      ]) {
        const modifier = LogicalKeyboardKey.metaLeft;
        testWidgets(
          '${manual ? "manual" : "idle"} lock stops ${pending ? "pending" : "active"} ${kind.value} through unlock',
          (tester) async {
            await tester.binding.setSurfaceSize(const Size(1200, 800));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final navigator = GlobalKey<NavigatorState>();
            var creations = 0;
            final locked = ValueNotifier(false);
            addTearDown(locked.dispose);
            final gate = pending ? Completer<void>() : null;
            _Audio? audio;
            _Video? video;
            var opening = false;
            await tester.pumpWidget(
              ProviderScope(
                retry: (_, _) => null,
                overrides: [
                  diaryRepositoryProvider.overrideWithValue(_Repository()),
                  audioDurationProvider('audio-test.bin')
                      .overrideWith((_) async => const Duration(seconds: 42)),
                  videoPlayerPortFactoryProvider.overrideWithValue(
                    (_) => opening ? video = _Video(gate) : _Video(null),
                  ),
                  videoSurfaceBuilderProvider.overrideWithValue(
                    (_) => const Text('video surface'),
                  ),
                ],
                child: TranslationProvider(
                  child: MuiTestApp(
                    navigatorKey: navigator,
                    platform: TargetPlatform.macOS,
                    density: const MuiDensity.pointer(),
                    builder: (_, child) => DesktopIdleLock(
                      timeout: const Duration(minutes: 1),
                      lockedNotifier: locked,
                      onLockedChanged: (value) => locked.value = value,
                      lockFrameBuilder: (_, _) => const Text('locked'),
                      child: DesktopCommands(
                        enabled: true,
                        modalNavigator: navigator,
                        navigate: (_) {},
                        search: () {},
                        create: () => creations++,
                        settings: (_) {},
                        toggleSidebar: () {},
                        toggleMetadata: () {},
                        theme: (_) {},
                        lock: () => locked.value = true,
                        child: child!,
                      ),
                    ),
                    home: DesktopMediaPage(
                      initialType: kind,
                      details: true,
                      gridSize: 1,
                      onGridSize: (_) {},
                      openDiary: (_) {},
                      pickFolder: () async => null,
                      saveFile: (_, _, {folder, required canDeliver}) async =>
                          false,
                      fullScreen: () => false,
                      setFullScreen: (_) {},
                      locked: locked,
                      audioFactory: (path) => audio = _Audio(path, gate),
                    ),
                  ),
                ),
              ),
            );
            await waitFor(
              tester,
              () => find.text(l10n.media.download).evaluate().isNotEmpty,
            );
            await tester.pumpAndSettle();
            opening = true;
            await tester.sendKeyEvent(LogicalKeyboardKey.space);
            await waitFor(tester, () => audio != null || video != null);
            await tester.pump(const Duration(seconds: 1));
            bool playing() => audio?.playing ?? video!.playing;
            expect(playing(), !pending);
            if (manual) {
              expect(navigator.currentState!.canPop(), isTrue);
              await tester.sendKeyDownEvent(modifier);
              await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
              expect(creations, 0);
              await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
              await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
              await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
              await tester.sendKeyUpEvent(modifier);
              await tester.pumpAndSettle();
            } else {
              await tester.pump(const Duration(minutes: 1));
            }
            expect(find.text('locked'), findsOneWidget);
            expect(playing(), isFalse);
            locked.value = false;
            gate?.complete();
            await tester.pumpAndSettle();
            expect(find.text('locked'), findsNothing);
            expect(playing(), isFalse);
            if (manual) {
              // The double-tap recognizer delays a surface click until after lock.
              final surface = find.text('video surface');
              await tester.tap(surface);
              await tester.sendKeyDownEvent(modifier);
              await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
              await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
              await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
              await tester.sendKeyUpEvent(modifier);
              await tester.pump();
              expect(find.text('locked'), findsOneWidget);
              await tester.pump(const Duration(milliseconds: 400));
              expect(playing(), isFalse);
              locked.value = false;
              await tester.pumpAndSettle();
              expect(playing(), isFalse);
              await tester.tap(surface);
              await tester.pump(const Duration(milliseconds: 400));
              expect(playing(), isTrue);
              final menus = tester
                  .widget<PlatformMenuBar>(find.byType(PlatformMenuBar))
                  .menus;
              final app = menus.first as PlatformMenu;
              app.menus
                  .firstWhere((i) => i.label == l10n.desktop.lockNow)
                  .onSelected!();
              await tester.pumpAndSettle();
              expect(find.text('locked'), findsOneWidget);
            }
          },
          variant: TargetPlatformVariant.only(TargetPlatform.macOS),
        );
      }
    }
  }

  testWidgets(
    'Windows manual lock via Ctrl+Shift+L stops active video without PlatformMenuBar',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final navigator = GlobalKey<NavigatorState>();
      var creations = 0;
      final locked = ValueNotifier(false);
      addTearDown(locked.dispose);
      _Video? video;
      var opening = false;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            diaryRepositoryProvider.overrideWithValue(_Repository()),
            videoPlayerPortFactoryProvider.overrideWithValue(
              (_) => opening ? video = _Video(null) : _Video(null),
            ),
            videoSurfaceBuilderProvider.overrideWithValue(
              (_) => const Text('video surface'),
            ),
          ],
          child: TranslationProvider(
            child: MuiTestApp(
              navigatorKey: navigator,
              platform: TargetPlatform.windows,
              density: const MuiDensity.pointer(),
              builder: (_, child) => DesktopIdleLock(
                timeout: const Duration(minutes: 1),
                lockedNotifier: locked,
                onLockedChanged: (value) => locked.value = value,
                lockFrameBuilder: (_, _) => const Text('locked'),
                child: DesktopCommands(
                  enabled: true,
                  modalNavigator: navigator,
                  navigate: (_) {},
                  search: () {},
                  create: () => creations++,
                  settings: (_) {},
                  toggleSidebar: () {},
                  toggleMetadata: () {},
                  theme: (_) {},
                  lock: () => locked.value = true,
                  child: child!,
                ),
              ),
              home: DesktopMediaPage(
                initialType: .video,
                details: true,
                gridSize: 1,
                onGridSize: (_) {},
                openDiary: (_) {},
                pickFolder: () async => null,
                saveFile: (_, _, {folder, required canDeliver}) async => false,
                fullScreen: () => false,
                setFullScreen: (_) {},
                locked: locked,
              ),
            ),
          ),
        ),
      );
      await waitFor(
        tester,
        () => find.text(l10n.media.download).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(find.byType(PlatformMenuBar), findsNothing);
      opening = true;
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await waitFor(tester, () => video != null);
      await tester.pump(const Duration(seconds: 1));
      expect(video!.playing, isTrue);
      expect(navigator.currentState!.canPop(), isTrue);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      expect(creations, 0);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.text('locked'), findsOneWidget);
      expect(video!.playing, isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
