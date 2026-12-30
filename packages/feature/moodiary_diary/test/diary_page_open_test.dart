import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_editor/src/application/photo_imports.dart'
    show PhotoInsertion;
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;

import 'support/pump.dart';

class _PhotoLibrary extends Fake implements PhotoLibrary {
  final saveGate = Completer<String?>();
}

class _Insertion extends Fake implements PhotoInsertion {
  @override
  void dispose() {}
}

class _TrackingRepository implements DiaryRepository {
  _TrackingRepository([Diary? initial]) : diaries = {?initial?.id: ?initial};

  final Map<String, Diary> diaries;
  final writes = <Diary>[];
  Completer<void>? writeGate;
  bool failWrites = false;
  final pendingReads = <String, Completer<Diary?>>{};
  final lookups = <String>[];
  List<Diary> forwardLinks = const [];
  List<Diary> backlinks = const [];
  int forwardCalls = 0;
  int backlinkCalls = 0;
  final events = StreamController<DiaryEvent>.broadcast();

  @override
  Stream<DiaryEvent> get diaryEvents => events.stream;

  @override
  Future<Diary?> getDiaryByBusinessId(String id) async {
    lookups.add(id);
    if (pendingReads[id] case final pending?) return pending.future;
    return diaries[id];
  }

  @override
  Future<List<Diary>> getForwardLinks(String id) async {
    forwardCalls++;
    return forwardLinks;
  }

  @override
  Future<List<Diary>> getBacklinks(String id) async {
    backlinkCalls++;
    return backlinks;
  }

  @override
  Future<void> insertADiary(
    Diary diary, {
    bool fromSync = false,
    IndexMode index = .inline,
  }) async {
    diaries[diary.id] = diary;
    writes.add(diary);
    events.add(DiaryCreated(diary, fromSync: fromSync));
  }

  @override
  Future<void> updateADiary({
    required Diary newDiary,
    IndexMode index = .inline,
    bool fromSync = false,
  }) async {
    if (writeGate case final gate?) await gate.future;
    if (failWrites) throw StateError('write failed');
    diaries[newDiary.id] = newDiary;
    writes.add(newDiary);
    events.add(DiaryUpdated(newDiary, fromSync: fromSync));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Categories extends CategoryController {
  @override
  FutureOr<List<Category>> build() => [];
}

class _StubPlacesRepo extends Fake implements PlaceRepository {
  final byId = <String, Place>{};
  @override
  Future<Place?> getPlaceById(String id) async => byId[id];
  @override
  Future<Place?> getPlaceByName(String name) async =>
      byId.values.where((p) => p.name == name).firstOrNull;
  @override
  Future<void> insertAPlace(Place place, {bool fromSync = false}) async =>
      byId[place.id] = place;
}

class _StubGeoRepo extends Fake implements GeoRepository {
  Completer<LatLng?> fix = Completer<LatLng?>();
  String city = 'Shanghai Pudong';
  @override
  Future<CoordinatesResult> currentCoordinates() async {
    final coords = await fix.future;
    return (
      coords: coords,
      failure: coords == null ? GeoFailure.lookupFailed : null,
    );
  }

  @override
  Future<GeoResult> getGeo(
    Locale locale, {
    LatLng? coords,
    bool Function()? isCurrent,
  }) async => (name: city, coords: coords, failure: null);
}

class _StubWeatherRepo extends Fake implements WeatherRepository {
  final requested = Completer<void>();
  Completer<WeatherResult>? pending;
  DiaryWeather weather = const DiaryWeather(
    icon: '100',
    temp: '22',
    text: 'Sunny',
  );
  @override
  Future<WeatherResult> getWeather({
    required Locale locale,
    required LatLng coords,
    bool Function()? isCurrent,
  }) {
    if (!requested.isCompleted) requested.complete();
    return pending?.future ?? Future.value((weather: weather, failure: null));
  }
}

List<Override> _pageOverrides({
  required DiaryRepository repo,
  required OpenDiaryRegistry registry,
  required Override tagsOverride,
  String? qweatherKey,
}) => [
  filePickerProvider.overrideWithValue(
    NativeFilePicker(onImagesSkipped: (_) {}),
  ),
  diaryShareHandlerProvider.overrideWithValue((_, _) async {}),
  diaryRepositoryProvider.overrideWithValue(repo),
  tombstoneRepositoryProvider.overrideWithValue(EmptyTombstones()),
  openDiaryRegistryProvider.overrideWithValue(registry),
  tagsOverride,
  categoryControllerProvider.overrideWith(_Categories.new),
  orderedPlacesProvider.overrideWithValue(const AsyncData([])),
  secretKvProvider(MoodiarySecureKVs.qweatherKey)
      .overrideWithValue(AsyncData(qweatherKey)),
];

Diary _diary(String id, String text) => Diary.empty(type: .tiptap).copyWith(
  id: id,
  content: TiptapContent.wrapPlainText(text),
  contentText: text,
);

EditorBody _body(WidgetTester tester) =>
    tester.widget<EditorBody>(find.byType(EditorBody));

MobileDiaryPage _page(WidgetTester tester) =>
    tester.widget<MobileDiaryPage>(find.byType(MobileDiaryPage));

void _type(WidgetTester tester, String text, {bool composing = false}) {
  final input = tester.testTextInput;
  final before = TextEditingValue.fromJSON(input.editingState!);
  final start = before.selection.start;
  final end = start + text.length;
  input.updateEditingValue(
    TextEditingValue(
      text: before.text.replaceRange(start, before.selection.end, text),
      selection: TextSelection.collapsed(offset: end),
      composing: composing
          ? TextRange(start: start, end: end)
          : TextRange.empty,
    ),
  );
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() ready) async {
  for (var attempt = 0; !ready() && attempt < 100; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(ready(), isTrue);
}

Future<GoRouter> _openDiary(
  WidgetTester tester,
  DiaryRepository repo,
  MoodiaryRouteBase route,
) async {
  final registry = OpenDiaryRegistry();
  addTearDown(registry.dispose);
  final router = GoRouter(
    initialLocation: '/',
    observers: [moodiaryRouteObserver],
    routes: [
      moodiaryRoute(
        path: '/',
        builder: (_, _) => const MScaffold(body: SizedBox.expand()),
      ),
      ...diaryRoutes(),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    muiTestApp(
      Router.withConfig(config: router),
      wrapScaffold: false,
      overrides: _pageOverrides(
        repo: repo,
        registry: registry,
        tagsOverride: tagsByIdProvider.overrideWithValue(const AsyncData({})),
      ),
    ),
  );
  unawaited(router.pushRoute<void>(route));
  await pumpTransition(tester);
  return router;
}

void main() {
  setUpAll(setupPluralResolvers);

  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
    const channel = MethodChannel(
      'dev.flutter.pigeon.moodiary_native.KeyboardHeightEvents.keyboardHeight',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  });

  group('DiaryEditSession', () {
    late _TrackingRepository repo;
    late OpenDiaryRegistry registry;
    late ProviderContainer container;
    late _StubGeoRepo geo;
    late _StubWeatherRepo weather;
    const id = 'editing';
    setUp(() {
      repo = _TrackingRepository(_diary(id, 'Original'));
      registry = OpenDiaryRegistry();
      geo = _StubGeoRepo();
      weather = _StubWeatherRepo();
      addTearDown(repo.events.close);
      addTearDown(registry.dispose);
      container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          diaryRepositoryProvider.overrideWithValue(repo),
          openDiaryRegistryProvider.overrideWithValue(registry),
          tombstoneRepositoryProvider.overrideWithValue(EmptyTombstones()),
          geoRepositoryProvider.overrideWithValue(geo),
          weatherRepositoryProvider.overrideWithValue(weather),
          placeRepositoryProvider.overrideWithValue(_StubPlacesRepo()),
        ],
      );
    });

    Future<DiaryEditSession> open({bool draft = false}) async {
      final session = DiaryEditSession(
        container,
        diaryId: draft ? null : id,
        editor: MoodiaryEditorController(),
        shouldCount: () => true,
      );
      expect(await session.enterEdit(), isTrue);
      return session;
    }

    test(
      'pending photos reserve an otherwise clean diary until cancellation',
      () async {
        final session = await open();
        addTearDown(session.dispose);
        final photos = session.editor.photos;
        addTearDown(photos.dispose);
        final library = _PhotoLibrary();
        photos.add(
          library,
          [MobileSystemPhoto(XFile('pending'), isVideo: false)],
          _Insertion(),
          (_, _) => library.saveGate.future,
        );
        await session.flush();
        expect(registry.editingSnapshot(), {id});
        expect(
          await registry.runRemoteWrite(id, () async => fail('reserved')),
          RemoteWriteResult.deferredEditing,
        );
        library.saveGate.complete(null);
        await Future<void>.delayed(Duration.zero);
        expect(registry.editingSnapshot(), {id});
        photos.remove(photos.visible.single);
        expect(registry.editingSnapshot(), isEmpty);
      },
    );
    test('closing while waiting for a remote write releases only the pending editor', () async {
      final gate = Completer<void>();
      final writing = registry.runRemoteWrite(id, () => gate.future);
      final session = DiaryEditSession(
        container,
        diaryId: id,
        editor: MoodiaryEditorController(),
        shouldCount: () => true,
      );
      final entering = session.enterEdit();
      await container.pump();
      expect(registry.editingSnapshot(), {id});
      session.dispose();
      expect(registry.editingSnapshot(), isEmpty);
      expect(registry.snapshot(), isEmpty);
      gate.complete();
      await writing;
      expect(await entering, isFalse);
      expect(repo.lookups, [id]);
    });

    test('typing invalidates an active registry flush before the debounce without rebuilding the page', () async {
      final session = await open();
      var notifications = 0;
      session.addListener(() => notifications++);
      var passes = 0;
      final unregister = registry.registerFlush(() async {
        if (++passes == 1) {
          session.editor.onDocumentEdited!();
          session.editor.onDocumentEdited!();
        }
        return true;
      });
      expect(await registry.flushPendingEdits(), isTrue);
      expect(passes, 2);
      expect(notifications, 0);
      expect(repo.writes, isEmpty);
      unregister();
      session.dispose();
    });

    test('flush stays dirty until the newest revision commits', () async {
      final session = await open();
      final statuses = <DiarySaveStatus>[];
      session.addListener(() => statuses.add(session.saveStatus));
      final first = repo.writeGate = Completer<void>();
      session.changeContent(TiptapContent.wrapPlainText('A'), 'A');
      final flushing = registry.flushPendingEdits();
      await container.pump();
      expect(statuses, [DiarySaveStatus.saving]);
      final second = repo.writeGate = Completer<void>();
      session.changeContent(TiptapContent.wrapPlainText('B'), 'B');
      first.complete();
      await container.pump();
      expect(repo.writes.single.contentText, 'A');
      expect(session.dirty, isTrue);
      expect(session.sessionSavedAt, isNull);
      expect(statuses, [DiarySaveStatus.saving]);
      second.complete();
      expect(await flushing, isTrue);
      expect(repo.writes.map((d) => d.contentText), ['A', 'B']);
      expect(statuses, [DiarySaveStatus.saving, DiarySaveStatus.saved]);
      expect(session.dirty, isFalse);
      expect(session.sessionSavedAt, isNotNull);
      session.dispose();
    });

    test('closing during a save retains the last snapshot and both guards until commit', () async {
      final session = await open();
      final gate = repo.writeGate = Completer<void>();
      session.changeContent(TiptapContent.wrapPlainText('A'), 'A');
      final pending = session.flush();
      await container.pump();
      expect(session.saveStatus, DiarySaveStatus.saving);
      session.deactivate();
      session.changeContent(TiptapContent.wrapPlainText('Final'), 'Final');
      session.dispose();
      expect(registry.snapshot(), {id});
      expect(registry.editingSnapshot(), {id});
      expect(await session.flush(), isTrue);
      final closed = registry.closed.first;
      gate.complete();
      expect(await pending, isTrue);
      expect(await closed, id);
      expect(repo.writes.map((d) => d.contentText), ['A', 'Final']);
      expect(registry.snapshot(), isEmpty);
      expect(registry.editingSnapshot(), isEmpty);
    });

    test(
      'closing one editor leaves the other registered for media and flush',
      () async {
        final first = await open();
        final second = await open();
        first.dispose();
        expect(registry.snapshot(), {id});
        second.editor.onDocumentEdited!();
        expect(registry.editingSnapshot(), {id});
        await expectLater(
          registry.reloadMedia(_diary(id, 'Optimized')),
          throwsStateError,
        );
        second.changeContent(TiptapContent.wrapPlainText('Second'), 'Second');
        await expectLater(
          registry.reloadMedia(_diary(id, 'Optimized')),
          throwsStateError,
        );
        expect(await registry.flushPendingEdits(), isTrue);
        expect(repo.writes.single.contentText, 'Second');
        second.dispose();
        expect(registry.snapshot(), isEmpty);
        expect(registry.editingSnapshot(), isEmpty);
      },
    );

    test(
      'a lookup from a previous edit cannot change a reopened editor',
      () async {
        final session = await open();
        final metadata = DiaryMetadataController(session);
        geo.fix.complete(const LatLng(31, 121));
        final response = weather.pending = Completer<WeatherResult>();
        final result = metadata.fetchWeather(const Locale('en'));
        await weather.requested.future;
        expect(await session.saveAndExit(), DiaryExitResult.unchanged);
        expect(await session.enterEdit(), isTrue);
        response.complete((weather: weather.weather, failure: null));
        expect(await result, isNull);
        expect(session.diary!.weather, isNull);
        expect(session.dirty, isFalse);
        metadata.dispose();
        session.dispose();
      },
    );

    test(
      'manual weather and clearing the place win over pending draft auto-fill',
      () async {
        MoodiaryKVs.qweatherApiHost.set('https://devapi.qweather.com/');
        await MoodiarySecureKVs.qweatherKey.set('qw-key');
        MoodiaryKVs.autoWeather.set(true);
        MoodiaryKVs.autoPosition.set(true);
        final session = await open(draft: true);
        final metadata = DiaryMetadataController(session);
        final pending = metadata.maybeAutoFill(const Locale('en'));
        await container.pump();
        const manual = DiaryWeather(icon: '307', text: 'Heavy rain');
        metadata.changeWeather(manual);
        metadata.changePlace(null);
        geo.fix.complete(const LatLng(31, 121));
        await pending;
        expect(session.diary!.weather, manual);
        expect(session.diary!.placeId, isNull);
        expect(await session.flush(), isTrue);
        expect(repo.writes, isEmpty);
        metadata.dispose();
        session.dispose();
      },
    );
  });

  testWidgets('editing a retained diary preserves the renamed attachment', (
    tester,
  ) async {
    final db = MoodiaryDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) => raw.execute('PRAGMA foreign_keys = ON'),
      ),
    );
    addTearDown(db.close);
    final repo = DiaryRepository(db);
    addTearDown(repo.dispose);
    final diary = withDerivedMedia(
      _diary('existing', 'Original').copyWith(
        content: jsonEncode({
          'type': 'doc',
          'attrs': {'v': 3},
          'content': [
            {
              'type': 'paragraph',
              'content': [
                {'type': 'text', 'text': 'Original'},
              ],
            },
            {
              'type': 'attachment',
              'attrs': {'src': 'file-1.pdf', 'name': 'Old.pdf', 'size': 1},
            },
          ],
        }),
      ),
    );
    await repo.insertADiary(diary, index: .skip);
    await _openDiary(tester, repo, DiaryRoute(diaryId: diary.id, edit: true));
    final registry = ProviderScope.containerOf(
      tester.element(find.byType(MobileDiaryPage)),
      listen: false,
    ).read(openDiaryRegistryProvider);
    expect(await registry.flushPendingEdits(), isTrue);
    expect(
      await repo.renameMedia(
        .file,
        'file-1.pdf',
        'New.pdf',
        onWritten: registry.reloadMedia,
      ),
      1,
    );
    await tester.pump();
    await _body(tester).editorController!.focus();
    await tester.pump();
    _type(tester, 'Edited ');
    await tester.pump();
    expect(await registry.flushPendingEdits(), isTrue);
    final saved = (await repo.getDiaryByBusinessId(diary.id))!;
    expect(saved.contentText, contains('Edited'));
    expect(saved.content, contains('New.pdf'));
    expect(saved.content, isNot(contains('Old.pdf')));
  });

  testWidgets(
    'diary date and time suspend and resume editor input on cancellation',
    (tester) async {
      final diary = _diary(
        'calendar',
        'Body',
      ).copyWith(time: DateTime(1949, 10, 1, 14, 30).toUtc());
      final repo = _TrackingRepository(diary);
      addTearDown(repo.events.close);
      await _openDiary(tester, repo, DiaryRoute(diaryId: diary.id, edit: true));
      final editor = _body(tester).editorController!;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      for (final date in [true, false]) {
        await editor.focus();
        await tester.pump();
        final label = date
            ? TimeFormat.anchorDate(diary.time)
            : TimeFormat.weekdayTimeHms(diary.time);
        await tester.tap(find.text(label));
        await pumpTransition(tester);
        expect(editor.focusTarget.value, EditorFocusTarget.none);
        if (date) {
          expect(
            tester.getSemantics(find.text('1')).flagsCollection.isSelected ==
                .isTrue,
            isTrue,
          );
          expect(
            tester
                .widget<MIconButton>(
                  find.widgetWithIcon(MIconButton, LucideIcons.chevronLeft),
                )
                .onPressed,
            isNull,
          );
        } else {
          final wheel = tester.widget<MTimeWheel>(find.byType(MTimeWheel));
          expect((wheel.hour, wheel.minute), (14, 30));
        }
        await tester.binding.handlePopRoute();
        await pumpTransition(tester);
        await _pumpUntil(
          tester,
          () => editor.focusTarget.value == EditorFocusTarget.editor,
        );
      }
      expect(repo.writes, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final action in [
    'save',
    'pop',
    'back',
    'swap',
    'new draft',
    'failed stop',
    'failed write',
    'drain input',
    'rejected handoff',
    'link',
    'undo',
    'done',
  ]) {
    testWidgets(
      'recording is resolved before saving the outgoing diary on $action',
      (tester) async {
        final root = Directory.systemTemp.createTempSync('diary-recording-');
        addTearDown(() => root.deleteSync(recursive: true));
        PlatformService.resetForTesting();
        PlatformService.get().applicationSupportPath = root.path;
        addTearDown(PlatformService.resetForTesting);
        const messages = MethodChannel('com.llfbandit.record/messages');
        final messenger = tester.binding.defaultBinaryMessenger;
        void stub(MethodChannel channel) {
          messenger.setMockMethodCallHandler(
            channel,
            (_) async => <String, Object?>{},
          );
          addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        }

        const audio = MethodChannel('com.ryanheise.just_audio.methods');
        messenger.setMockMethodCallHandler(audio, (call) async {
          if (call.method == 'init') {
            for (final kind in ['methods', 'events', 'data']) {
              stub(
                MethodChannel(
                  'com.ryanheise.just_audio.$kind.${(call.arguments as Map)['id']}',
                ),
              );
            }
          }
          return <String, Object?>{};
        });
        addTearDown(() => messenger.setMockMethodCallHandler(audio, null));
        final stop = Completer<void>();
        late String file;
        var stops = 0;
        messenger.setMockMethodCallHandler(messages, (call) async {
          final args = call.arguments as Map;
          switch (call.method) {
            case 'create':
              final events = MethodChannel(
                'com.llfbandit.record/events/${args['recorderId']}',
              );
              messenger.setMockMethodCallHandler(events, (_) async => null);
              addTearDown(
                () => messenger.setMockMethodCallHandler(events, null),
              );
            case 'hasPermission':
              return true;
            case 'start':
              file = args['path'] as String;
              File(file)
                ..createSync(recursive: true)
                ..writeAsBytesSync([1, 2]);
            case 'stop':
              stops++;
              await stop.future;
              if (action == 'failed stop') return null;
              return file;
          }
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(messages, null));
        final initial = _diary('recording', 'Original');
        final repo = _TrackingRepository(initial);
        final target = _diary('target', 'Untouched');
        repo.diaries[target.id] = target;
        addTearDown(repo.events.close);
        repo.forwardLinks = [target];
        final router = await _openDiary(
          tester,
          repo,
          DiaryRoute(diaryId: initial.id, edit: true),
        );
        final editor = _body(tester).editorController!;
        await pumpTransition(tester);
        await tester.tap(find.byIcon(LucideIcons.plus));
        await pumpTransition(tester);
        await tester.tap(find.text(l10n.editor.toolbar.record));
        await pumpTransition(tester);
        expect(editor.panel.panel, EditorPanel.record);
        expect(editor.recording.phase, RecordingPhase.recording);
        editor.panel.showKeyboard();
        await editor.focus();
        await tester.pump();
        _type(tester, ' updated');
        await pumpTransition(tester);
        final chipTime = find.descendant(
          of: find.byType(MobileRecordingChip),
          matching: find.textContaining(RegExp(r'^\d+:\d{2}$')),
        );
        expect(chipTime, findsOneWidget);
        switch (action) {
          case 'done':
            await tester.tap(chipTime);
            await pumpTransition(tester);
            await tester.tap(find.text(l10n.common.done));
          case 'undo':
            await tester.tap(chipTime);
            await pumpTransition(tester);
            expect(editor.panel.panel, EditorPanel.record);
            await tester.tap(find.text(l10n.editor.recording.discard));
            await pumpTransition(tester);
            expect(editor.panel.panel, EditorPanel.insert);
            expect(File(file).existsSync(), isTrue);
            await tester.tap(find.text(l10n.common.undo));
            await pumpTransition(tester);
            expect(editor.recording.canResume, isTrue);
            expect(editor.panel.panel, EditorPanel.record);
            await tester.tap(find.bySemanticsLabel(l10n.common.save));
          case 'link':
            _body(tester).onOpenDiaryLink!(target.id);
          case 'save':
            await tester.tap(find.bySemanticsLabel(l10n.common.save));
          case 'rejected handoff':
            editor.recording.finish((_) async => false).ignore();
            router.pop();
          case 'failed write':
            repo.failWrites = true;
            router.pop();
          case 'drain input':
            await tester.tap(find.bySemanticsLabel(l10n.common.save));
            await tester.pump();
            expect(tester.testTextInput.hasAnyClients, isFalse);
            expect(find.byIcon(LucideIcons.check).hitTestable(), findsNothing);
          case 'pop' || 'failed stop':
            router.pop();
          case 'new draft':
            const NewDiaryRoute().replace(
              tester.element(find.byType(MobileDiaryPage)),
            );
          case 'back':
            await tester.binding.handlePopRoute();
          case 'swap':
            DiaryRoute(diaryId: target.id)
                .replace(tester.element(find.byType(MobileDiaryPage)));
        }
        await tester.pump();
        await tester.pump();
        if (action == 'save') {
          await tester.pump(const Duration(seconds: 3));
        }
        expect(stops, 1);
        expect(repo.writes, isEmpty);
        expect(find.byType(MobileDiaryPage), findsOneWidget);
        if (action == 'save') repo.writeGate = Completer<void>();
        final elapsed = TimeFormat.mediaDuration(editor.recording.elapsed);
        void expectFinishingPanel() {
          expect(find.text(l10n.editor.recording.finishing), findsOneWidget);
          expect(find.text(elapsed), findsOneWidget);
          expect(find.text(l10n.editor.recording.resume), findsOneWidget);
          expect(find.text(l10n.editor.recording.discard), findsOneWidget);
          expect(find.text(l10n.common.done), findsOneWidget);
        }

        if (action == 'done') expectFinishingPanel();
        stop.complete();
        if (action == 'failed write') {
          await _pumpUntil(
            tester,
            () => find
                .widgetWithText(MAppBar, l10n.diary.unsaved)
                .evaluate()
                .isNotEmpty,
          );
          await pumpTransition(tester);
          expect(find.byType(MobileDiaryPage), findsOneWidget);
          expect(repo.writes, isEmpty);
          repo.failWrites = false;
          router.pop();
          await tester.pumpAndSettle();
        }
        if (action == 'rejected handoff') {
          await _pumpUntil(tester, () => editor.recording.stopped);
          await pumpTransition(tester);
          expect(find.byType(MobileDiaryPage), findsOneWidget);
          expect(File(file).existsSync(), isTrue);
          expect(editor.panel.panel, EditorPanel.record);
          expect(find.text(l10n.editor.recording.discard), findsOneWidget);
          await tester.tap(find.text(l10n.common.done));
          await _pumpUntil(tester, () => !editor.recording.active);
          expect(stops, 1);
          await pumpTransition(tester);
          router.pop();
          await tester.pumpAndSettle();
        }
        if (action == 'save') {
          await _pumpUntil(
            tester,
            () => editor.recording.phase == RecordingPhase.idle,
          );
          editor.insertItem!(InsertItem.record);
          await tester.pump();
          expect(editor.recording.phase, RecordingPhase.idle);
          repo.writeGate!.complete();
        }
        if (action == 'done') {
          await _pumpUntil(
            tester,
            () => editor.recording.phase == RecordingPhase.idle,
          );
          expect(editor.panel.panel, isNull);
          expect(_body(tester).editable, isTrue);
          await tester.pump(const Duration(milliseconds: 50));
          expectFinishingPanel();
          await tester.tap(find.bySemanticsLabel(l10n.common.save));
        }
        await _pumpUntil(tester, () => repo.writes.isNotEmpty);
        await pumpTransition(tester);
        final saved = repo.writes.single;
        expect(saved.id, initial.id);
        expect(saved.contentText, contains('Original updated'));
        expect(saved.content, contains(File(file).uri.pathSegments.last));
        expect(saved.content, contains('"type":"audio"'));
        expect(saved.content, contains(l10n.editor.recording.name(time: '')));
        expect(File(file).existsSync(), isTrue);
        if (action == 'new draft') {
          expect(_body(tester).editable, isTrue);
          expect(_body(tester).initialContent, isNot(contains('Original')));
        } else if (action == 'pop' ||
            action == 'back' ||
            action == 'failed stop' ||
            action == 'failed write' ||
            action == 'rejected handoff') {
          await tester.pumpAndSettle();
          expect(find.byType(MobileDiaryPage), findsNothing);
        } else if (action == 'swap' || action == 'link') {
          expect(_body(tester).initialContent, target.content);
        } else {
          expect(_body(tester).editable, isFalse);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('exit waits for IME edits and a failed write can be retried', (
    tester,
  ) async {
    MoodiaryKVs.showWordCount.set(false);
    MoodiaryKVs.showWritingTime.set(false);
    final diary = _diary('existing', 'Original');
    final repo = _TrackingRepository(diary);
    addTearDown(repo.events.close);
    await _openDiary(tester, repo, DiaryRoute(diaryId: diary.id, edit: true));
    await _body(tester).editorController!.focus();
    await tester.pump();
    _type(tester, '最后编辑', composing: true);
    await tester.pump();
    expect(repo.writes, isEmpty);

    final registry = ProviderScope.containerOf(
      tester.element(find.byType(MobileDiaryPage)),
      listen: false,
    ).read(openDiaryRegistryProvider);
    repo.failWrites = true;
    expect(await registry.flushPendingEdits(), isFalse);
    expect(repo.writes, isEmpty);

    await tester.pump();
    expect(find.widgetWithText(MAppBar, l10n.diary.unsaved), findsOneWidget);
    repo.failWrites = false;
    final gate = repo.writeGate = Completer<void>();
    bool? result;
    final flushing = registry.flushPendingEdits().then(
      (saved) => result = saved,
    );
    await tester.pump();
    expect(result, isNull);
    gate.complete();
    await flushing;
    expect(result, isTrue);
    expect(repo.writes.single.contentText, 'Original最后编辑');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(await registry.flushPendingEdits(), isTrue);
  });

  for (final existing in [true, false]) {
    testWidgets(
      'popping ${existing ? 'an existing diary' : 'a new draft'} flushes IME edits before the debounce',
      (tester) async {
        final initial = existing ? _diary('existing', 'Original') : null;
        final repo = _TrackingRepository(initial);
        addTearDown(repo.events.close);
        final router = await _openDiary(
          tester,
          repo,
          initial == null
              ? const NewDiaryRoute()
              : DiaryRoute(diaryId: initial.id, edit: true),
        );
        await _body(tester).editorController!.focus();
        await tester.pump();
        _type(tester, '最后编辑', composing: true);
        await tester.pump();
        expect(repo.writes, isEmpty);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(MobileDiaryPage)),
        );
        final provider = editControllerProvider(
          initial?.id,
          defaultType: .tiptap,
        );
        final finalText = '${initial?.contentText ?? ''}最后编辑';
        router.pop();
        await tester.pump();
        expect(container.read(provider).value?.contentText, finalText);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(MobileDiaryPage), findsNothing);
        expect(tester.takeException(), isNull);
        final saved = repo.writes.single;
        expect(saved.contentText, finalText);
        expect(TiptapContent.parse(saved.content).plainText, saved.contentText);
        expect(repo.diaries[saved.id], saved);
        if (initial != null) expect(saved.id, initial.id);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('unmount saves final text while large edit metadata is pending', (
    tester,
  ) async {
    final initial = _diary('large-edit', 'Original');
    final repo = _TrackingRepository(initial);
    addTearDown(repo.events.close);
    final registry = OpenDiaryRegistry();
    addTearDown(registry.dispose);
    final showing = ValueNotifier(true);
    addTearDown(showing.dispose);
    await tester.pumpWidget(
      muiTestApp(
        ValueListenableBuilder(
          valueListenable: showing,
          builder: (_, visible, _) => visible
              ? MobileDiaryPage(diaryId: initial.id, startInEdit: true)
              : const SizedBox.shrink(),
        ),
        wrapScaffold: false,
        overrides: _pageOverrides(
          repo: repo,
          registry: registry,
          tagsOverride: tagsByIdProvider.overrideWithValue(const AsyncData({})),
        ),
      ),
    );
    await tester.pump();
    final editor = _body(tester).editorController!;
    await editor.focus();
    await tester.pump();
    final large = 'Large edit ' * 2400;
    _type(tester, large);
    expect(editor.state.value.canUndo, isTrue);
    var flushed = false;
    final flush = editor.flush().then((_) => flushed = true);
    expect(flushed, isFalse);
    showing.value = false;
    await tester.pump();

    expect(tester.takeException(), isNull);
    final saved = repo.writes.single;
    expect(saved.contentText, '${initial.contentText}$large');
    expect(TiptapContent.parse(saved.content).plainText, saved.contentText);
    await _pumpUntil(tester, () => flushed);
    await flush;
    expect(repo.writes, [saved]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final edit in [false, true]) {
    testWidgets(
      edit
          ? 'linked diary outline opens while editing at 320 wide with large text'
          : 'system back closes the outline before leaving a linked diary',
      (tester) async {
        if (edit) {
          await tester.binding.setSurfaceSize(const Size(320, 800));
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(() => tester.binding.setSurfaceSize(null));
        }
        final source = _diary('source', 'Source body');
        final target = _diary('target', 'Linked heading').copyWith(
          content: jsonEncode(
            TiptapContent.newDoc([
              {
                'type': 'heading',
                'attrs': {'level': 1},
                'content': [
                  {'type': 'text', 'text': 'Linked heading'},
                ],
              },
            ]),
          ),
        );
        final repo = _TrackingRepository(source)..diaries[target.id] = target;
        addTearDown(repo.events.close);
        await _openDiary(tester, repo, DiaryRoute(diaryId: source.id));
        _body(tester).onOpenDiaryLink!(target.id);
        final outline = find.byTooltip(l10n.diary.outline);
        await _pumpUntil(
          tester,
          () =>
              _page(tester).diaryId == target.id &&
              outline.evaluate().isNotEmpty,
        );
        if (edit) {
          await tester.tap(find.byTooltip(l10n.diary.edit));
          await _pumpUntil(tester, () => _body(tester).editable);
          expect(outline.hitTestable(), findsOneWidget);
        }
        await tester.tap(outline);
        await pumpTransition(tester);
        final panel = find.widgetWithText(MSidePanel, 'Linked heading');
        expect(panel, findsOneWidget);
        if (edit) {
          await tester.pumpWidget(const SizedBox.shrink());
          return;
        }
        await tester.binding.handlePopRoute();
        await pumpTransition(tester);
        expect(panel, findsNothing);
        expect(_page(tester).diaryId, target.id);
        await tester.binding.handlePopRoute();
        await _pumpUntil(tester, () => _page(tester).diaryId == source.id);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'large linked diaries retain their content through hops and edits',
    (tester) async {
      final source = _diary('source', 'Source body');
      final target = _diary(
        'target',
        'Target heading\n${List.filled(90, 'Target payload ' * 20).join('\n')}',
      );
      final next = _diary('next', 'Next body');
      expect(target.content.length, greaterThanOrEqualTo(24 * 1024));
      final repo = _TrackingRepository(source);
      repo.diaries.addAll({target.id: target, next.id: next});
      addTearDown(repo.events.close);
      await _openDiary(tester, repo, DiaryRoute(diaryId: source.id));

      _body(tester).onOpenDiaryLink!(target.id);
      await tester.pump();
      expect(_page(tester).diaryId, source.id);
      expect(_body(tester).initialContent, target.content);
      await _pumpUntil(tester, () => _page(tester).diaryId == target.id);
      await tester.pump();

      _body(tester).onOpenDiaryLink!(next.id);
      await _pumpUntil(tester, () => _page(tester).diaryId == next.id);
      await tester.tap(find.byTooltip(l10n.diary.goBack));
      await tester.pump();
      expect(_body(tester).initialContent, target.content);
      await _pumpUntil(tester, () => _page(tester).diaryId == target.id);

      final editor = _body(tester).editorController!;
      editor.setScrollY(900);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.diary.edit));
      await tester.pump();
      await tester.pump();
      expect(editor.focusTarget.value, EditorFocusTarget.none);
      await tester.tap(find.bySemanticsLabel(l10n.editor.toolbar.showKeyboard));
      await tester.pump();
      _type(tester, ' Edited');
      await tester.tap(find.bySemanticsLabel(l10n.common.save));
      await _pumpUntil(tester, () => !_body(tester).editable);

      final saved = repo.writes.single;
      expect(saved.id, target.id);
      expect(saved.contentText, '${target.contentText} Edited');
      expect(TiptapContent.parse(saved.content).plainText, saved.contentText);
      expect(repo.diaries[source.id], source);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('external swaps save outgoing edits and ignore an older lookup', (
    tester,
  ) async {
    final first = _diary('first', 'First body');
    final slow = _diary('slow', 'Slow body');
    final latest = _diary('latest', 'Latest body');
    final repo = _TrackingRepository(first);
    repo.diaries.addAll({slow.id: slow, latest.id: latest});
    final pending = repo.pendingReads[slow.id] = Completer<Diary?>();
    addTearDown(repo.events.close);
    await _openDiary(tester, repo, DiaryRoute(diaryId: first.id, edit: true));
    final page = find.byType(MobileDiaryPage);
    await _body(tester).editorController!.focus();
    await tester.pump();
    _type(tester, ' Outgoing edit');
    expect(repo.writes, isEmpty);

    DiaryRoute(diaryId: slow.id).replace(tester.element(page));
    await tester.pump();
    await tester.pump();
    expect(repo.lookups.where((id) => id == slow.id), hasLength(2));
    expect(repo.diaries[first.id]!.contentText, 'First body Outgoing edit');
    DiaryRoute(diaryId: latest.id).replace(tester.element(page));
    await tester.pump();
    await tester.pump();
    expect(_page(tester).diaryId, latest.id);
    expect(_body(tester).initialContent, latest.content);

    pending.complete(slow);
    await tester.pump();
    await tester.pump();
    expect(_page(tester).diaryId, latest.id);
    expect(_body(tester).initialContent, latest.content);
    await tester.tap(find.byTooltip(l10n.diary.edit));
    await tester.pump();
    await tester.pump();
    _type(tester, ' Incoming edit');
    await tester.tap(find.bySemanticsLabel(l10n.common.save));
    await tester.pump();
    await tester.pump();
    expect(repo.diaries[latest.id]!.contentText, 'Latest body Incoming edit');
    expect(repo.diaries[slow.id], slow);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'new diary mounts EditorBody, registry guard, and app bar stats on frame 1 without link or tag SQL',
    (tester) async {
      final repo = _TrackingRepository();
      addTearDown(repo.events.close);
      final registry = OpenDiaryRegistry();
      addTearDown(registry.dispose);
      var tagsByIdReads = 0;

      await tester.pumpWidget(
        muiTestApp(
          const MobileDiaryPage(startInEdit: true),
          wrapScaffold: false,
          overrides: _pageOverrides(
            repo: repo,
            registry: registry,
            tagsOverride: tagsByIdProvider.overrideWith((_) async {
              tagsByIdReads++;
              return const {};
            }),
          ),
        ),
      );

      expect(find.byType(EditorBody), findsOneWidget);
      expect(registry.snapshot(), hasLength(1));
      expect(repo.forwardCalls, 0);
      expect(repo.backlinkCalls, 0);
      expect(tagsByIdReads, 0);

      expect(
        find.descendant(
          of: find.byType(MAppBar),
          matching: find.text('${l10n.diary.wordCount(count: 0)} · 0:00'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel(l10n.common.save));
      await tester.pump();
      await tester.pump();
      expect(repo.forwardCalls, 1);
      expect(repo.backlinkCalls, 1);
      expect(registry.editingSnapshot(), isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'read mode resolves warm tags on first body frame, skips empty-link setState, and removes duplicate-name tag IDs',
    (tester) async {
      final legacy = Tag.legacy('Trip');
      final created = Tag.create('Trip');
      final keep = Tag.create('Keep');
      final diary = Diary.empty(type: .tiptap).copyWith(
        id: 'd-read',
        content: TiptapContent.wrapPlainText('Hello world'),
        contentText: 'Hello world',
        tagIds: [legacy.id, created.id, keep.id],
      );
      final repo = _TrackingRepository(diary);
      addTearDown(repo.events.close);
      final registry = OpenDiaryRegistry();
      addTearDown(registry.dispose);

      await tester.pumpWidget(
        muiTestApp(
          MobileDiaryPage(diaryId: diary.id),
          wrapScaffold: false,
          overrides: _pageOverrides(
            repo: repo,
            registry: registry,
            tagsOverride: tagsByIdProvider.overrideWithValue(
              AsyncData({
                legacy.id: legacy,
                created.id: created,
                keep.id: keep,
              }),
            ),
          ),
        ),
      );

      await tester.pump();
      final body1 = tester.widget<EditorBody>(find.byType(EditorBody));
      final meta = jsonDecode(body1.metaJson!) as Map<String, dynamic>;
      expect(meta['tags'], ['Trip', 'Keep']);
      expect(body1.editable, isFalse);
      expect(repo.forwardCalls, 1);
      expect(repo.backlinkCalls, 1);

      await tester.pump();
      expect(
        identical(body1, tester.widget<EditorBody>(find.byType(EditorBody))),
        isTrue,
      );

      repo.events.add(DiaryUpdated(Diary.empty(type: .tiptap)));
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(repo.forwardCalls, 2);
      expect(repo.backlinkCalls, 2);
      expect(
        identical(body1, tester.widget<EditorBody>(find.byType(EditorBody))),
        isTrue,
      );

      await tester.tap(find.byTooltip(l10n.diary.edit));
      await tester.pump();
      expect(
        find.textContaining(
          l10n.diary.wordCount(
            count: TiptapContent.countCharacters(diary.contentText),
          ),
        ),
        findsOneWidget,
      );

      final editBody = tester.widget<EditorBody>(find.byType(EditorBody));
      editBody.onRemoveTag!(0);
      await tester.pump();
      final body3 = tester.widget<EditorBody>(find.byType(EditorBody));
      final metaAfter = jsonDecode(body3.metaJson!) as Map<String, dynamic>;
      expect(metaAfter['tags'], ['Keep']);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'diaryRoutes disables transition snapshotting only on MobileDiaryPage routes',
    (tester) async {
      final diary = Diary.empty(type: .tiptap).copyWith(id: 'd-snap');
      final repo = _TrackingRepository(diary);
      addTearDown(repo.events.close);
      final registry = OpenDiaryRegistry();
      addTearDown(registry.dispose);
      final routes = diaryRoutes().whereType<GoRoute>().toList();

      final router = GoRouter(
        initialLocation: CategoryManagerRoute.path,
        routes: routes,
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        muiTestApp(
          Router.withConfig(config: router),
          wrapScaffold: false,
          overrides: _pageOverrides(
            repo: repo,
            registry: registry,
            tagsOverride: tagsByIdProvider.overrideWithValue(
              const AsyncData({}),
            ),
          ),
        ),
      );
      await tester.pump();

      final siblingRoute =
          ModalRoute.of(tester.element(find.byType(MobileCategoryManagerPage)))!
              as PageRoute;
      expect(siblingRoute.allowSnapshotting, isTrue);
      final context = tester.element(find.byType(MobileCategoryManagerPage));
      for (final route in routes) {
        final page = route.pageBuilder!(context, router.state);
        final snapshot =
            (page.createRoute(context) as PageRoute).allowSnapshotting;
        expect(
          snapshot,
          !{NewDiaryRoute.path, DiaryRoute.path}.contains(route.path),
          reason: route.path,
        );
      }

      unawaited(
        DiaryRoute(diaryId: diary.id)
            .push<void>(tester.element(find.byType(MobileCategoryManagerPage))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final detailRoute =
          ModalRoute.of(tester.element(find.byType(MobileDiaryPage)))!
              as PageRoute;
      expect(detailRoute.allowSnapshotting, isFalse);

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      unawaited(
        const NewDiaryRoute().push<void>(
          tester.element(find.byType(MobileCategoryManagerPage)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final newRoute =
          ModalRoute.of(tester.element(find.byType(MobileDiaryPage)))!
              as PageRoute;
      expect(newRoute.allowSnapshotting, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  for (final typeBeforeResolve in [false, true]) {
    testWidgets(
      'new draft auto-fills weather and position (${typeBeforeResolve ? 'typing while in-flight' : 'before typing'})',
      (tester) async {
        MoodiaryKVs.qweatherApiHost.set('https://devapi.qweather.com/');
        await MoodiarySecureKVs.qweatherKey.set('qw-key');
        MoodiaryKVs.autoWeather.set(true);
        MoodiaryKVs.autoPosition.set(true);

        final repo = _TrackingRepository();
        addTearDown(repo.events.close);
        final registry = OpenDiaryRegistry();
        addTearDown(registry.dispose);
        final places = _StubPlacesRepo();
        final geo = _StubGeoRepo();
        final weather = _StubWeatherRepo();

        await tester.pumpWidget(
          muiTestApp(
            DesktopDiaryPage(onOpenDiary: (_) {}),
            wrapScaffold: false,
            overrides: [
              ..._pageOverrides(
                repo: repo,
                registry: registry,
                tagsOverride: tagsByIdProvider.overrideWithValue(
                  const AsyncData({}),
                ),
                qweatherKey: 'qw-key',
              ),
              placeRepositoryProvider.overrideWithValue(places),
              geoRepositoryProvider.overrideWithValue(geo),
              weatherRepositoryProvider.overrideWithValue(weather),
            ],
          ),
        );
        await tester.pump();

        final pane = tester
            .widget<DesktopEditorPane>(find.byType(DesktopEditorPane))
            .session;
        if (typeBeforeResolve) {
          _body(tester).onChanged(
            TiptapContent.wrapPlainText('Typed early'),
            'Typed early',
          );
          await tester.pump(const Duration(seconds: 3));
          expect(repo.writes.single.contentText, 'Typed early');
          expect(repo.writes.single.weather, isNull);
        }

        geo.fix.complete(const LatLng(31.23, 121.47));
        await tester.pump();
        await tester.pump();

        expect(pane.diary?.weather?.text, 'Sunny');
        expect(pane.diary?.placeId, Place.idForName('Shanghai Pudong'));
        if (!typeBeforeResolve) {
          expect(repo.writes, isEmpty);
          expect(pane.sessionSavedAt, isNull);
          _body(tester).onChanged(
            TiptapContent.wrapPlainText('Typed after'),
            'Typed after',
          );
        }

        await tester.pump(const Duration(seconds: 3));
        final saved = repo.writes.last;
        expect(
          saved.contentText,
          typeBeforeResolve ? 'Typed early' : 'Typed after',
        );
        expect(saved.weather?.text, 'Sunny');
        expect(saved.placeId, Place.idForName('Shanghai Pudong'));
        expect(pane.sessionSavedAt, isNotNull);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
