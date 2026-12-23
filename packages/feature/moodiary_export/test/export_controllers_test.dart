import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_export/src/presentation/format/format_export_controller.dart';
import 'package:moodiary_export/src/presentation/image/card_style.dart';
import 'package:moodiary_export/src/presentation/image/image_export_controller.dart';
import 'package:moodiary_export/src/presentation/markdown_import/markdown_import_controller.dart';
import 'package:moodiary_export/src/presentation/pdf_font/pdf_font_controller.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

class _Service extends Fake implements ExportService {
  final requests = <Completer<List<Diary>>>[];

  @override
  Future<List<Diary>> resolve(ExportScope scope) {
    final result = Completer<List<Diary>>();
    requests.add(result);
    return result.future;
  }

  @override
  Future<List<ExportDoc>> previewDocs(
    List<Diary> diaries, {
    required bool includePosition,
  }) async => [
    for (final diary in diaries)
      ExportDoc(
        id: diary.id,
        fileNameSnippet: '',
        time: diary.time,
        blocks: const [],
      ),
  ];
}

class _Importer extends Fake implements MarkdownImporter {
  final release = Completer<void>();

  @override
  Future<MarkdownImportReport> run(
    MarkdownImportSource source, {
    void Function(int, int)? onProgress,
    void Function(MarkdownEntryOutcome)? onEntry,
    bool Function()? isCancelled,
  }) async {
    await release.future;
    expect(source.root.existsSync(), isTrue);
    onProgress?.call(1, source.count);
    return MarkdownImportReport(
      diaries: 0,
      categories: 0,
      places: 0,
      skipped: 0,
      failed: 0,
      missingMedia: 0,
      cancelled: isCancelled!(),
    );
  }
}

void main() {
  test('a slow initial scan cannot hide a newly imported font', () async {
    final scans = <Completer<List<Font>>>[];
    final controller = PdfFontController(() {
      final scan = Completer<List<Font>>();
      scans.add(scan);
      return scan.future;
    });
    addTearDown(controller.dispose);
    final initial = controller.load();
    final refresh = controller.load();
    const font = Font(fontFileName: 'New.ttf', fontWghtAxisMap: {});
    scans.last.complete([font]);
    await refresh;
    scans.first.complete([]);
    await initial;
    expect(controller.fonts, [font]);
    expect(controller.loading, isFalse);
  });

  testWidgets('replacing and closing an image preview releases its bands', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final service = _Service();
    final controller = ImageExportController(
      service,
      scope: const AllDiariesScope(),
    );
    Future<void> render() => controller.render(
      palette: MoodPalette.classic,
      style: ImageCardStyle.of(
        buildMuiTheme(brightness: .light),
        widthDp: 400,
        watermark: false,
      ),
      devicePixelRatio: 1,
    );
    await tester.runAsync(() async {
      final first = render();
      service.requests.single.complete([Diary.empty(type: .tiptap)]);
      await first;
      expect(controller.error, isNull);
      final original = controller.bands.single;
      expect(original.debugDisposed, isFalse);
      await render();
      expect(original.debugDisposed, isTrue);
      final replacement = controller.bands.single;
      expect(replacement.debugDisposed, isFalse);
      controller.dispose();
      expect(replacement.debugDisposed, isTrue);
    });
  });

  test(
    'a late count cannot replace a newer count for the same scope',
    () async {
      final service = _Service();
      final controller = FormatExportController(service, .image);
      addTearDown(controller.dispose);
      final first = controller.refreshCount();
      final next = controller.selectScope(const AllDiariesScope());
      expect(controller.previewScope, isNull);
      service.requests.last.complete([Diary.empty(type: .tiptap)]);
      await next;
      service.requests.first.complete([]);
      await first;
      expect(controller.scopeCount, 1);
      expect(controller.previewScope, same(controller.scope));
    },
  );
  test('image brightness follows the theme until explicitly toggled', () {
    final controller = ImageExportController(
      _Service(),
      scope: const AllDiariesScope(),
    );
    addTearDown(controller.dispose);
    expect(controller.effectiveBrightness(.dark), Brightness.dark);
    controller.toggleBrightness(.dark);
    expect(controller.effectiveBrightness(.dark), Brightness.light);
    controller.toggleBrightness(.light);
    expect(controller.effectiveBrightness(.light), Brightness.dark);
  });
  test(
    'an active import retains staged files through cancellation and disposal',
    () async {
      final root = Directory.systemTemp.createTempSync('import-');
      addTearDown(() => root.deleteSync(recursive: true));
      PlatformService.get().applicationCachePath = root.path;
      addTearDown(PlatformService.resetForTesting);
      final input = File('${root.path}/entry.md')..writeAsStringSync('Hello');
      final controller = MarkdownImportController();
      expect(await controller.scan(input.path), 1);
      final staged = controller.source!.root;
      final importer = _Importer();
      final run = controller.run(importer);
      controller.cancelRun();
      controller.dispose();
      importer.release.complete();
      expect((await run)?.cancelled, isTrue);
      expect(staged.existsSync(), isFalse);
      expect(input.existsSync(), isTrue);
    },
  );
}
