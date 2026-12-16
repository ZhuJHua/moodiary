import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fast_press/fast_press.dart' as press;
import 'package:fast_press/src/rust/frb_generated.dart' show FastPressLibApi;
import 'package:fast_zip/fast_zip.dart' as zip;
import 'package:fast_zip/src/rust/frb_generated.dart' show FastZipLibApi;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_export/src/presentation/export_page.dart';
import 'package:moodiary_export/src/presentation/format_export_page.dart';
import 'package:moodiary_export/src/presentation/markdown_import_page.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/testing.dart';
import 'package:path/path.dart' as p;

enum _LockDuring { generation, picker, collision }

class _Decoder extends Fake implements IHeifDecoder {}

class _PressApi extends Fake implements FastPressLibApi {
  @override
  press.CancelToken crateApiCancelCancelTokenNew() => _Token();
}

class _Token extends Fake implements press.CancelToken {
  bool cancelled = false;
  @override
  void cancel() => cancelled = true;
  @override
  bool isCancelled() => cancelled;
  @override
  void dispose() {}
}

class _ZipApi extends Fake implements FastZipLibApi {
  late _ZipWriter writer;
  @override
  Future<zip.Zip> crateApiZipZipNew({required String filePath}) async =>
      writer = _ZipWriter();
}

class _ZipWriter extends Fake implements zip.Zip {
  final entries = <String, String>{};
  @override
  Future<void> addFile({
    required String filePath,
    required String zipPath,
    String? password,
    bool? stored,
  }) async {
    entries[zipPath] = await File(filePath).readAsString();
  }

  @override
  Future<void> finish() async {}
  @override
  void dispose() {}
}

class _Backup extends Fake implements IBackupArchive {
  _Backup(this.path);
  final String path;
  @override
  Future<String> export() async => path;
}

Future<bool> _publish(String staged, String path) async {
  if (await File(path).exists()) return false;
  await File(staged).rename(path);
  return true;
}

void main() {
  // The root Flutter harness omits FastPress and FastZip. With the host
  // libraries supplied, exercise the same export through native ZIP extraction.
  final native = Platform.environment.containsKey(
    'FRB_DART_LOAD_EXTERNAL_LIBRARY_NATIVE_LIB_DIR',
  );
  final archive = _ZipApi();
  setUpAll(() {
    if (!native) {
      press.FastPressLib.initMock(api: _PressApi());
      zip.FastZipLib.initMock(api: archive);
    }
  });
  late Directory root;
  late DiaryRepository diaries;
  late CategoryRepository categories;
  late MoodiaryDatabase db;
  setUpAll(setupPluralResolvers);
  setUp(() async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    root = Directory.systemTemp.createTempSync('desktop-export');
    addTearDown(() => root.deleteSync(recursive: true));
    PlatformService.get().applicationCachePath = root.path;
    PlatformService.get().applicationSupportPath = root.path;
    addTearDown(PlatformService.resetForTesting);
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    diaries = DiaryRepository(db);
    categories = CategoryRepository(db);
  });
  Future<void> mount(
    WidgetTester tester,
    Widget child, {
    IBackupArchive? archive,
    bool settle = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 480);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          if (archive != null) backupArchiveProvider.overrideWithValue(archive),
          diaryRepositoryProvider.overrideWithValue(diaries),
          categoryRepositoryProvider.overrideWithValue(categories),
          tagRepositoryProvider.overrideWithValue(TagRepository(db)),
          placeRepositoryProvider.overrideWithValue(
            PlaceRepository(db, diaries),
          ),
          heifDecoderProvider.overrideWithValue(_Decoder()),
        ],
        child: TranslationProvider(
          child: MuiTestApp(density: const MuiDensity.pointer(), home: child),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  Diary entry(String text) => Diary.empty(type: .tiptap).copyWith(
    id: text,
    content:
        '{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"$text"}]}]}',
  );
  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 200 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(ready(), isTrue);
  }

  Future<Map<String, String>> readArchive(ExportOutcome result) async {
    if (!native) return archive.writer.entries;
    final out = Directory(p.join(root.path, 'unpacked'))..createSync();
    final token = zip.CancelToken();
    try {
      await zip.Zip.extract(
        zipPath: result.path,
        destDir: out.path,
        cancel: token,
      );
    } finally {
      token.dispose();
    }
    return {
      for (final file in out.listSync(recursive: true).whereType<File>())
        p.relative(file.path, from: out.path): file.readAsStringSync(),
    };
  }

  for (final policy in ExportMediaPolicy.values) {
    test('Markdown ZIP honors $policy for every media type', () async {
      final assets = {
        'image': 'image-x.png',
        'audio': 'audio-x.mp3',
        'video': 'video-x.mp4',
        'file': 'file-x.pdf',
      };
      for (final item in assets.entries) {
        final file = File(AppFiles.getRealPath(item.key, item.value));
        file.parent.createSync(recursive: true);
        file.writeAsStringSync('private ${item.key}');
      }
      await diaries.insertDiaries([
        entry('Other'),
        entry('Media').copyWith(
          content: """
        {"type":"doc","content":[
          {"type":"paragraph","content":[{"type":"text","text":"Keep this"}]},
          {"type":"image","attrs":{"src":"image-x.png","name":"Beach"}},
          {"type":"audio","attrs":{"src":"audio-x.mp3","name":"Song"}},
          {"type":"video","attrs":{"src":"video-x.mp4","name":"Trip"}},
          {"type":"attachment","attrs":{"src":"file-x.pdf","name":"Report"}}
        ]}""",
        ),
      ], index: .skip);
      final service = ExportService(
        diaries,
        categories,
        TagRepository(db),
        PlaceRepository(db, diaries),
      );
      final result = await service.run(
        format: .markdown,
        scope: const AllDiariesScope(),
        settings: ExportSettings(
          common: ExportCommon(merge: false, media: policy),
        ),
        videoLabel: 'video',
        audioLabel: 'audio',
        attachmentLabel: 'attachment',
        palette: .classic,
      );
      expect(result.skippedMedia, 0);
      final entries = await readArchive(result);
      final body = entries.values.singleWhere(
        (text) => text.contains('Keep this'),
      );
      if (policy == .embed) {
        expect(entries, hasLength(6));
        for (final item in assets.entries) {
          expect(
            entries[p.join('assets', item.key, item.value)],
            'private ${item.key}',
          );
          expect(body, contains('assets/${item.key}/${item.value}'));
        }
      } else {
        expect(entries, hasLength(2));
        expect(entries.keys, everyElement(endsWith('.md')));
        expect(body, isNot(contains('assets/')));
        expect(body, isNot(contains('](')));
        for (final label in ['Beach', 'Song', 'Trip', 'Report']) {
          expect(
            body,
            policy == .placeholder ? contains(label) : isNot(contains(label)),
          );
        }
      }
    });
  }

  for (final disappears in [false, true]) {
    test(
      'Markdown omits unavailable audio, video and files, removed during staging $disappears',
      () async {
        final files = [
          File(AppFiles.getRealPath('audio', 'audio-x.mp3')),
          File(AppFiles.getRealPath('video', 'video-x.mp4')),
          File(AppFiles.getRealPath('file', 'file-x.pdf')),
        ];
        final kept = File(AppFiles.getRealPath('file', 'kept.txt'));
        kept.parent.createSync(recursive: true);
        kept.writeAsStringSync('present');
        if (disappears) {
          for (final file in files) {
            file.parent.createSync(recursive: true);
            file.writeAsStringSync('payload');
          }
        }
        await diaries.insertADiary(
          entry('Media').copyWith(
            content: """
        {"type":"doc","content":[
          {"type":"paragraph","content":[{"type":"text","text":"Keep this"}]},
          {"type":"attachment","attrs":{"src":"kept.txt"}},
          {"type":"audio","attrs":{"src":"audio-x.mp3"}},
          {"type":"video","attrs":{"src":"video-x.mp4"}},
          {"type":"attachment","attrs":{"src":"file-x.pdf"}}
        ]}""",
          ),
          index: .skip,
        );
        final service = ExportService(
          diaries,
          categories,
          TagRepository(db),
          PlaceRepository(db, diaries),
        );
        final result = await service.run(
          format: .markdown,
          scope: const AllDiariesScope(),
          settings: const ExportSettings(),
          videoLabel: 'video',
          audioLabel: 'audio',
          attachmentLabel: 'attachment',
          palette: .classic,
          onProgress: (progress) {
            if (disappears && progress.phase == .converting) {
              for (final file in files) {
                file.deleteSync();
              }
            }
          },
        );
        expect(result.skippedMedia, 3);
        expect(result.diaryCount, 1);
        final entries = await readArchive(result);
        expect(entries, hasLength(2));
        expect(entries[p.join('assets', 'file', 'kept.txt')], 'present');
        final markdown = entries.entries
            .singleWhere((e) => e.key.endsWith('.md'))
            .value;
        expect(markdown, contains('Keep this'));
        expect(markdown, contains('assets/file/kept.txt'));
        for (final file in files) {
          expect(markdown, isNot(contains(p.basename(file.path))));
        }
      },
    );
  }

  test(
    'separate Markdown files survive a case-insensitive round trip',
    () async {
      await diaries.insertDiaries([entry('Work'), entry('work')]);
      final service = ExportService(
        diaries,
        categories,
        TagRepository(db),
        PlaceRepository(db, diaries),
      );
      final result = await service.run(
        format: .markdown,
        scope: const AllDiariesScope(),
        settings: const ExportSettings(
          common: ExportCommon(merge: false, nameTemplate: '{title}'),
        ),
        videoLabel: 'video',
        audioLabel: 'audio',
        attachmentLabel: 'attachment',
        palette: .classic,
      );
      expect(result.diaryCount, 2);
      expect(p.extension(result.path), '.zip');
      final entries = await readArchive(result);
      expect(
        entries.keys.map((name) => name.toLowerCase()),
        unorderedEquals(['work.md', 'work (2).md']),
      );
      expect(
        entries.values.map(
          (text) =>
              MarkdownFrontMatter.parse(text).body.trim().split('\n').last,
        ),
        unorderedEquals(['Work', 'work']),
      );
    },
  );

  testWidgets('backup stays registered through picker and atomic publication', (
    tester,
  ) async {
    final source = File(p.join(root.path, 'backup.zip'))
      ..writeAsStringSync('complete backup');
    final out = Directory(p.join(root.path, 'out'))..createSync();
    final picker = Completer<String?>();
    final commit = Completer<void>();
    var picking = false;
    var registered = false;
    String? payload;
    await mount(
      tester,
      TransferScope(
        register: (kind, {cancel, progress}) {
          expect(kind, TransferKind.backup);
          registered = true;
          return () => registered = false;
        },
        child: DesktopExportPage(
          files: DesktopExportFiles(
            canDeliver: () => true,
            pickFolder: () {
              picking = true;
              return picker.future;
            },
            publish: (staged, dest) async {
              payload = staged;
              await commit.future;
              return _publish(staged, dest);
            },
          ),
        ),
      ),
      archive: _Backup(source.path),
    );
    await tester.scrollUntilVisible(
      find.text(l10n.export.backupExport),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.export.backupExport));
    await waitFor(tester, () => picking);
    expect(registered, isTrue);
    picker.complete(out.path);
    await waitFor(tester, () => payload != null);
    expect(registered, isTrue);
    expect(File(payload!).readAsStringSync(), 'complete backup');
    final target = File(p.join(out.path, 'backup.zip'));
    expect(target.existsSync(), isFalse);
    commit.complete();
    await waitFor(tester, () => !registered);
    expect(target.readAsStringSync(), 'complete backup');
    expect(out.listSync(), hasLength(1));
  });

  test(
    'cancelling a partial desktop copy cleans staging and stops the batch',
    () async {
      final source = File(p.join(root.path, 'first.png'))
        ..writeAsBytesSync(List.filled(1024 * 1024, 1));
      final next = File(p.join(root.path, 'second.png'))
        ..writeAsStringSync('next');
      final out = Directory(p.join(root.path, 'out'))..createSync();
      var partial = false;
      var publications = 0;
      await DesktopExportFiles(
        canDeliver: () => true,
        pickFolder: () async => out.path,
        publish: (staged, dest) async {
          publications++;
          return _publish(staged, dest);
        },
      ).save(
        [source.path, next.path],
        l10n,
        isCancelled: () {
          final payload = out
              .listSync(recursive: true)
              .whereType<File>()
              .firstOrNull;
          if (payload != null &&
              payload.lengthSync() > 0 &&
              payload.lengthSync() < source.lengthSync()) {
            partial = true;
          }
          return partial;
        },
      );
      expect(partial, isTrue);
      expect(publications, 0);
      expect(out.listSync(), isEmpty);
    },
  );

  for (final phase in _LockDuring.values) {
    testWidgets('format export stops on lock during ${phase.name}', (
      tester,
    ) async {
      await diaries.insertDiaries([entry('Private')]);
      final out = Directory(p.join(root.path, 'out'))..createSync();
      final picker = Completer<String?>();
      final collision = Completer<bool>();
      var locked = false;
      var finished = false;
      var requests = 0;
      var attempts = 0;
      await mount(
        tester,
        TransferScope(
          register: (kind, {cancel, progress}) {
            expect(kind, TransferKind.export);
            if (phase == _LockDuring.generation) {
              scheduleMicrotask(() => locked = true);
            }
            return () => finished = true;
          },
          child: DesktopFormatExportPage(
            format: .markdown,
            files: DesktopExportFiles(
              canDeliver: () => !locked,
              pickFolder: () {
                requests++;
                return picker.future;
              },
              publish: (staged, dest) async {
                attempts++;
                if (attempts == 1) return collision.future;
                return _publish(staged, dest);
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text(l10n.export.runButton(count: 1)));
      await waitFor(tester, () => finished || requests > 0);
      expect(requests, phase == _LockDuring.generation ? 0 : 1);
      if (phase != _LockDuring.generation) {
        if (phase == _LockDuring.picker) locked = true;
        picker.complete(out.path);
        await waitFor(tester, () => finished || attempts > 0);
        if (phase == _LockDuring.collision) {
          expect(attempts, 1);
          locked = true;
          collision.complete(false);
          await waitFor(tester, () => finished);
        }
      }
      expect(locked, isTrue);
      expect(finished, isTrue);
      expect(attempts, phase == _LockDuring.collision ? 1 : 0);
      expect(out.listSync(), isEmpty);
      final markdown = root
          .listSync(recursive: true)
          .whereType<File>()
          .singleWhere((file) => file.path.endsWith('.md'));
      expect(markdown.readAsStringSync(), contains('Private'));
    });
  }

  testWidgets('format Cancel stops delivery during a destination collision', (
    tester,
  ) async {
    await diaries.insertDiaries([entry('Work')]);
    final out = Directory(p.join(root.path, 'out'))..createSync();
    final conflict = Completer<bool>();
    var attempts = 0;
    await mount(
      tester,
      DesktopFormatExportPage(
        format: .markdown,
        files: DesktopExportFiles(
          canDeliver: () => true,
          pickFolder: () async => out.path,
          publish: (staged, dest) async {
            attempts++;
            if (attempts == 1) return conflict.future;
            return _publish(staged, dest);
          },
        ),
      ),
    );
    await tester.tap(find.text(l10n.export.runButton(count: 1)));
    await waitFor(tester, () => attempts == 1);
    await tester.tap(find.text(l10n.common.cancel));
    conflict.complete(false);
    await waitFor(
      tester,
      () => find.text(l10n.export.runButton(count: 1)).evaluate().isNotEmpty,
    );
    expect(attempts, 1);
    expect(out.listSync(), isEmpty);
  });

  Future<void> openMarkdown(
    WidgetTester tester,
    Set<String> ids,
    void Function(String) save,
  ) async {
    await mount(
      tester,
      Builder(
        builder: (context) => MButton(
          label: 'Share',
          onPressed: () => MSheet.show<void>(
            context,
            width: MSheet.wideWidth,
            height: 620,
            builder: (_) => DesktopDiaryExport(
              ids: ids,
              canDeliver: () => true,
              copyImage: (_) => false,
              saveFile: (path, _, _) async {
                save(File(path).readAsStringSync());
                return true;
              },
            ),
          ),
        ),
      ),
    );
    tester.view.physicalSize = const Size(920, 720);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Markdown'));
    await tester.pumpAndSettle();
  }

  testWidgets('sharing honors placeholder settings in preview and file', (
    tester,
  ) async {
    MoodiaryKVs.exportSettings.set(
      const ExportSettings(common: ExportCommon(media: .placeholder)).encode(),
    );
    await diaries.insertDiaries([
      entry('Media').copyWith(
        content: '{"type":"doc","content":[{"type":"attachment","attrs":{"src":"private.pdf","name":"Report"}}]}',
      ),
    ]);
    String? saved;
    await openMarkdown(tester, {'Media'}, (text) => saved = text);
    expect(find.textContaining('Report'), findsOneWidget);
    expect(find.textContaining('private.pdf'), findsNothing);
    await tester.tap(find.text(l10n.desktop.saveFile));
    await waitFor(tester, () => saved != null);
    expect(saved, contains('Report'));
    expect(saved, isNot(contains('private.pdf')));
    expect(saved, isNot(contains('](')));
  });

  testWidgets(
    'batch preview and merged Markdown start with the same oldest entry',
    (tester) async {
      await diaries.insertDiaries([
        entry('Newest').copyWith(time: DateTime(2026, 2)),
        entry('Oldest').copyWith(time: DateTime(2026, 1)),
      ]);
      String? saved;
      await openMarkdown(tester, {'Newest', 'Oldest'}, (text) => saved = text);
      expect(find.textContaining('id: Oldest'), findsOneWidget);
      expect(find.textContaining('id: Newest'), findsNothing);
      await tester.tap(find.text(l10n.desktop.saveFile));
      await waitFor(tester, () => saved != null);
      expect(saved, contains('id: Oldest'));
      expect(saved, contains('id: Newest'));
      expect(
        saved!.indexOf('id: Oldest'),
        lessThan(saved!.indexOf('id: Newest')),
      );
    },
  );

  testWidgets(
    'sharing requires confirmation for missing entries, images and unsupported nodes',
    (tester) async {
      await diaries.insertDiaries([
        entry('Kept').copyWith(
          content: '{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"Kept"}]},{"type":"image","attrs":{"src":"missing.png"}},{"type":"audio","attrs":{"src":"missing.mp3"}},{"type":"unsupportedBlock"}]}',
        ),
        entry('Gone'),
      ]);
      String? saved;
      await openMarkdown(tester, {'Kept', 'Gone'}, (text) => saved = text);
      await diaries.setVisibility(
        (await diaries.getDiaryByBusinessId('Gone'))!,
        show: false,
      );
      await tester.tap(find.text(l10n.desktop.saveFile));
      await waitFor(
        tester,
        () => find.text(l10n.export.partialTitle).evaluate().isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(saved, isNull);
      expect(
        find.textContaining(
          l10n.export.partialEntries(actual: 1, requested: 2),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(l10n.export.skippedMedia(count: 2)),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          l10n.export.unsupportedNodes(count: 1, types: 'unsupportedBlock'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.desktop.saveFile).last);
      await tester.pumpAndSettle();
      expect(saved, contains('id: Kept'));
      expect(saved, isNot(contains('id: Gone')));
      expect(saved, isNot(contains('missing.png')));
    },
  );

  testWidgets(
    'desktop sharing switches image options and previews the selected entry',
    (tester) async {
      await diaries.insertDiaries([
        Diary.empty(type: .tiptap).copyWith(
          id: 'selected',
          content: '{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"Selected entry"}]}]}',
        ),
      ]);
      await mount(
        tester,
        Builder(
          builder: (context) => MButton(
            label: 'Open',
            onPressed: () => MSheet.show<void>(
              context,
              width: MSheet.wideWidth,
              height: 620,
              builder: (_) => DesktopDiaryExport(
                ids: const {'selected'},
                canDeliver: () => true,
                copyImage: (_) => true,
                saveFile: (_, _, _) async => true,
              ),
            ),
          ),
        ),
      );
      tester.view.physicalSize = const Size(920, 720);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.share.sheetTitle), findsOneWidget);
      expect(find.text(l10n.media.copyImage), findsOneWidget);
      expect(find.byType(RawImage), findsWidgets);
      expect(find.byType(MSwitch), findsNWidgets(2));
      await tester.tap(find.byType(MSwitch).first);
      await tester.tap(find.byType(MSwitch).last);
      await tester.tap(find.text(l10n.export.imageBrightnessDark));
      await tester.pumpAndSettle();
      expect(tester.widget<MSwitch>(find.byType(MSwitch).first).value, isTrue);
      expect(tester.widget<MSwitch>(find.byType(MSwitch).last).value, isFalse);
      await tester.tap(find.text('Markdown'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Selected entry'), findsWidgets);
      expect(find.textContaining('id: selected'), findsOneWidget);
      expect(find.text(l10n.media.copyImage), findsNothing);
      await tester.tap(find.text('PDF'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.export.noFontSelected), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopDiaryExport), findsNothing);
    },
  );

  test(
    'desktop export keeps existing files and saves a numbered copy',
    () async {
      final source = File(p.join(root.path, 'entry.pdf'))
        ..writeAsStringSync('updated');
      final target = Directory(p.join(root.path, 'out'))..createSync();
      final previous = File(p.join(target.path, 'entry.pdf'))
        ..writeAsStringSync('existing');
      await DesktopExportFiles(
        canDeliver: () => true,
        pickFolder: () async => target.path,
        publish: _publish,
      ).save([source.path], l10n);
      expect(previous.readAsStringSync(), 'existing');
      expect(
        File(p.join(target.path, 'entry (1).pdf')).readAsStringSync(),
        'updated',
      );
    },
  );
  testWidgets(
    'PDF scope returns a category selection and retains the font requirement',
    (tester) async {
      final work = Category.create(categoryName: 'Work');
      await categories.insertACategory(work);
      await categories.insertACategory(Category.create(categoryName: 'Empty'));
      await diaries.insertDiaries([
        Diary.empty(type: .tiptap).copyWith(id: 'one', categoryId: work.id),
        Diary.empty(type: .tiptap).copyWith(id: 'two'),
      ]);
      await mount(
        tester,
        DesktopFormatExportPage(
          format: .pdf,
          files: DesktopExportFiles(
            canDeliver: () => true,
            pickFolder: () async => root.path,
            publish: _publish,
          ),
        ),
      );
      final hint = find.text(l10n.export.pickFontFirst);
      expect(
        tester.widget<Text>(hint).style?.color,
        tester.element(hint).theme.colors.textMuted,
      );
      await tester.tap(find.text(l10n.export.selectDiaries));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.export.scopeByCategory));
      await tester.pumpAndSettle();
      expect(find.text('Empty'), findsOneWidget);
      final category = find.text('Work');
      await tester.scrollUntilVisible(
        category,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(category);
      await tester.pumpAndSettle();
      expect(
        find.text('Work · ${l10n.export.entryCount(count: 1)}'),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.export.confirm));
      await tester.pumpAndSettle();
      expect(find.text('Work'), findsOneWidget);
      expect(
        tester
            .widget<MButton>(
              find.widgetWithText(MButton, l10n.export.runButton(count: 1)),
            )
            .onPressed,
        isNull,
      );
    },
  );
  testWidgets('restore identifies the chosen archive before confirmation', (
    tester,
  ) async {
    final file = File(p.join(root.path, 'diaries.zip'))
      ..writeAsStringSync('test');
    await mount(
      tester,
      Consumer(
        builder: (context, ref, _) => MButton(
          label: 'Open',
          onPressed: () =>
              restoreBackup(context, ref, desktop: true, dropped: file.path),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byIcon(LucideIcons.archiveRestore), findsOneWidget);
    expect(find.text('diaries.zip'), findsOneWidget);
    final confirm = tester.widget<MActionButton<bool>>(
      find.widgetWithText(MActionButton<bool>, l10n.export.restoreConfirmLabel),
    );
    expect(confirm.action.isDestructive, isFalse);
    expect(confirm.action.isPrimary, isTrue);
    expect(find.text(desktopFileSize(file.lengthSync())), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('diaries.zip'), findsNothing);
  });
  testWidgets(
    'multiple dropped Markdown files keep duplicate basenames and preview before import',
    (tester) async {
      final paths = [
        for (final name in ['A', 'B'])
          (File(
            p.join(root.createTempSync().path, 'entry.md'),
          )..writeAsStringSync(name)).path,
      ];
      await mount(
        tester,
        DesktopMarkdownImportPage(
          filePaths: paths,
          dropBuilder: (child, _) => child,
        ),
        settle: false,
      );
      final run = find.text(l10n.export.importRunButton(count: 2));
      for (var i = 0; i < 100 && run.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(run, findsOneWidget);
      expect(find.text('entry.md'), findsNWidgets(2));
      expect(await diaries.getAllDiaries(), isEmpty);
      await tester.tap(run);
      for (
        var i = 0;
        i < 100 && find.text(l10n.export.importFinished).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(
        (await diaries.getAllDiaries()).map((d) => d.contentText.trim()),
        unorderedEquals(['A', 'B']),
      );
    },
  );

  testWidgets('dropped Markdown previews metadata, imports and starts over', (
    tester,
  ) async {
    final file = File(p.join(root.path, 'entry.md'))
      ..writeAsStringSync('---\ncategory: Work\n---\nHello');
    late ValueChanged<List<String>> drop;
    await mount(
      tester,
      DesktopMarkdownImportPage(
        dropBuilder: (child, onFiles) {
          drop = onFiles;
          return child;
        },
      ),
    );
    Future<void> until(Finder target) async {
      for (var i = 0; i < 100 && target.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(target, findsOneWidget);
    }

    expect(find.byType(MDropZone), findsOneWidget);
    drop([file.path]);
    await until(find.text(l10n.export.importPreview));
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('entry.md'), findsNWidgets(2));
    await tester.tap(find.text(l10n.export.importRunButton(count: 1)));
    await tester.pump();
    expect(find.byType(MProgressBar), findsOneWidget);
    await until(find.text(l10n.export.importFinished));
    expect(find.text(l10n.desktop.importSuccess(count: 1)), findsOneWidget);
    expect(
      (await diaries.getAllDiaries()).single.contentText,
      contains('Hello'),
    );
    await tester.tap(find.text(l10n.export.importMore));
    await tester.pumpAndSettle();
    expect(find.text(l10n.export.dropMarkdown), findsOneWidget);
  });
}
