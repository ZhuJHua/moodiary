import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;

import 'support/pump.dart';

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

List<Override> _pageOverrides({
  required DiaryRepository repo,
  required OpenDiaryRegistry registry,
  required Override tagsOverride,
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
      .overrideWithValue(const AsyncData(null)),
];

Diary _diary(String id, String text) => Diary.empty(type: .tiptap).copyWith(
  id: id,
  content: TiptapContent.wrapPlainText(text),
  contentText: text,
);

EditorBody _body(WidgetTester tester) =>
    tester.widget<EditorBody>(find.byType(EditorBody));

DiaryPage _page(WidgetTester tester) =>
    tester.widget<DiaryPage>(find.byType(DiaryPage));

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
    addTearDown(KVStore.resetForTesting);
    const channel = MethodChannel(
      'dev.flutter.pigeon.moodiary_native.KeyboardHeightEvents.keyboardHeight',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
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
      tester.element(find.byType(DiaryPage)),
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

  testWidgets('exit waits for IME edits and a failed write can be retried', (
    tester,
  ) async {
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
      tester.element(find.byType(DiaryPage)),
      listen: false,
    ).read(openDiaryRegistryProvider);
    repo.failWrites = true;
    expect(await registry.flushPendingEdits(), isFalse);
    expect(repo.writes, isEmpty);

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
    expect(repo.writes.single.contentText, '最后编辑Original');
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
          tester.element(find.byType(DiaryPage)),
        );
        final provider = editControllerProvider(
          initial?.id,
          defaultType: .tiptap,
        );
        final finalText = '最后编辑${initial?.contentText ?? ''}';
        router.pop();
        await tester.pump();
        expect(container.read(provider).value?.contentText, finalText);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(DiaryPage), findsNothing);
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
              ? DiaryPage(diaryId: initial.id, startInEdit: true)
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
    expect(saved.contentText, '$large${initial.contentText}');
    expect(TiptapContent.parse(saved.content).plainText, saved.contentText);
    await _pumpUntil(tester, () => flushed);
    await flush;
    expect(repo.writes, [saved]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final edit in [false, true]) {
    testWidgets(
      edit
          ? 'linked diary outline opens while editing at 360 wide'
          : 'system back closes the outline before leaving a linked diary',
      (tester) async {
        if (edit) {
          await tester.binding.setSurfaceSize(const Size(360, 800));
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

      await tester.tap(find.byTooltip(l10n.diary.edit));
      await tester.pump();
      await tester.pump();
      _type(tester, 'Edited ');
      await tester.tap(find.bySemanticsLabel(l10n.common.save));
      await _pumpUntil(tester, () => !_body(tester).editable);

      final saved = repo.writes.single;
      expect(saved.id, target.id);
      expect(saved.contentText, 'Edited ${target.contentText}');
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
    final page = find.byType(DiaryPage);
    await _body(tester).editorController!.focus();
    await tester.pump();
    _type(tester, 'Outgoing edit ');
    expect(repo.writes, isEmpty);

    DiaryRoute(diaryId: slow.id).replace(tester.element(page));
    await tester.pump();
    await tester.pump();
    expect(repo.lookups.where((id) => id == slow.id), hasLength(2));
    expect(repo.diaries[first.id]!.contentText, 'Outgoing edit First body');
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
    _type(tester, 'Incoming edit ');
    await tester.tap(find.bySemanticsLabel(l10n.common.save));
    await tester.pump();
    await tester.pump();
    expect(repo.diaries[latest.id]!.contentText, 'Incoming edit Latest body');
    expect(repo.diaries[slow.id], slow);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'new diary mounts EditorBody, registry guard, and opaque word count on frame 1 without link or tag SQL',
    (tester) async {
      final repo = _TrackingRepository();
      addTearDown(repo.events.close);
      final registry = OpenDiaryRegistry();
      addTearDown(registry.dispose);
      var tagsByIdReads = 0;

      await tester.pumpWidget(
        muiTestApp(
          const DiaryPage(startInEdit: true),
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
      expect(registry.editingSnapshot(), equals(registry.snapshot()));
      expect(repo.forwardCalls, 0);
      expect(repo.backlinkCalls, 0);
      expect(tagsByIdReads, 0);

      final countText = find.text(l10n.diary.wordCount(count: 0));
      expect(countText, findsOneWidget);
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: countText, matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 1.0);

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
          DiaryPage(diaryId: diary.id),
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
      expect(body1.statusBar, isNull);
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
        find.text(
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
    'diaryRoutes disables transition snapshotting only on DiaryPage routes',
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
          ModalRoute.of(tester.element(find.byType(CategoryManagerPage)))!
              as PageRoute;
      expect(siblingRoute.allowSnapshotting, isTrue);
      final context = tester.element(find.byType(CategoryManagerPage));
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
            .push<void>(tester.element(find.byType(CategoryManagerPage))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final detailRoute =
          ModalRoute.of(tester.element(find.byType(DiaryPage)))! as PageRoute;
      expect(detailRoute.allowSnapshotting, isFalse);

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      unawaited(
        const NewDiaryRoute().push<void>(
          tester.element(find.byType(CategoryManagerPage)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final newRoute =
          ModalRoute.of(tester.element(find.byType(DiaryPage)))! as PageRoute;
      expect(newRoute.allowSnapshotting, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
