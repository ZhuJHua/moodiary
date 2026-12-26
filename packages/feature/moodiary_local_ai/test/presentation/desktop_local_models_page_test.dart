import 'dart:async';
import 'dart:convert';
import 'dart:io' hide HttpException;

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_local_ai/moodiary_local_ai.dart';
import 'package:moodiary_local_ai/src/models/local_models.dart';
import 'package:moodiary_local_ai/src/models/model_catalog.dart';
import 'package:moodiary_local_ai/src/presentation/desktop_local_models_page.dart';
import 'package:moodiary_local_ai/src/presentation/model_status_labels.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
import 'package:path/path.dart' as p;

class _Token extends Fake implements CancelToken {
  @override
  void cancel() {}
}

/// Publishes an already complete partial file, as an import leaves it.
class _Http extends Fake implements IHttpClient {
  @override
  Future<void> downloadFile(
    String url,
    String destPath, {
    required int size,
    required String sha256,
    Map<String, dynamic>? headers,
    void Function(int, int)? onProgress,
    Duration? timeout,
    bool silent = false,
    CancelToken? cancel,
  }) => File('$destPath.part').rename(destPath);
}

class _Picker extends Fake implements IFilePicker {
  _Picker(this.files);
  final List<XFile> files;
  List<String>? lastExtensions;

  @override
  Future<List<XFile>> pickFiles({List<String>? allowedExtensions}) async {
    lastExtensions = allowedExtensions;
    return files;
  }
}

void main() {
  setUpAll(setupPluralResolvers);
  late Directory temp;

  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    temp = Directory.systemTemp.createTempSync('local-models-ui-');
    addTearDown(() => temp.delete(recursive: true));
  });

  ModelStore createStore(
    int gb, {
    List<CatalogModel>? catalog,
    Future<int> Function(String)? prepare,
  }) {
    final store = ModelStore(
      root: temp.path,
      http: _Http(),
      tokenFactory: () async => _Token(),
      prepare: prepare ?? (_) async => 1 << 40,
      memory: gb << 30,
      catalog: catalog,
    );
    addTearDown(store.close);
    return store;
  }

  testWidgets('LocalModelStarter picks recommended model for Mac memory', (
    tester,
  ) async {
    final store = createStore(48);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          physicalMemoryProvider.overrideWith((_) async => 48 << 30),
          localModelsProvider.overrideWithValue(store),
        ],
        child: TranslationProvider(
          child: const MuiTestApp(
            density: MuiDensity.pointer(),
            home: LocalModelStarter(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining(ModelRole.chat35.model), findsOneWidget);
    expect(
      find.textContaining(l10n.assistant.localContext(k: 64)),
      findsOneWidget,
    );
  });

  testWidgets(
    'DesktopLocalModelsPage handles import action and recommended tag',
    (tester) async {
      final mainBytes = utf8.encode('gguf-27b-main');
      final draftBytes = utf8.encode('gguf-27b-dflash2-draft');
      final mainFile = File(p.join(temp.path, 'main.gguf'))
        ..writeAsBytesSync(mainBytes);
      final draftFile = File(p.join(temp.path, 'draft.gguf'))
        ..writeAsBytesSync(draftBytes);
      final picker = _Picker([XFile(mainFile.path), XFile(draftFile.path)]);
      final store = createStore(
        36,
        catalog: [
          for (final role in ModelRole.values)
            CatalogModel(
              role,
              [
                (
                  name: '${role.name}.gguf',
                  bytes: role == .chat27 ? mainBytes.length : 99,
                  sha256: role == .chat27
                      ? sha256.convert(mainBytes).toString()
                      : 'b' * 64,
                  sources: {.huggingFace: 'a', .modelScope: 'b'},
                ),
              ],
              draft: role == .chat27
                  ? (
                      name: 'draft.gguf',
                      bytes: draftBytes.length,
                      sha256: sha256.convert(draftBytes).toString(),
                      sources: {.huggingFace: 'a', .modelScope: 'b'},
                    )
                  : null,
            ),
        ],
      );

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            physicalMemoryProvider.overrideWith((_) async => 36 << 30),
            localModelsProvider.overrideWithValue(store),
            filePickerProvider.overrideWithValue(picker),
            indexingPercentProvider.overrideWithValue(null),
          ],
          child: TranslationProvider(
            child: const MuiTestApp(
              density: MuiDensity.pointer(),
              home: DesktopLocalModelsPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.assistant.localRecommended), findsOneWidget);
      expect(find.text(l10n.assistant.localImport), findsOneWidget);
      // 36 GB Mac: chat4 & chat9 -> 128K, chat9q6 -> 64K, chat27 -> 32K.
      expect(
        find.textContaining(l10n.assistant.localContext(k: 128)),
        findsNWidgets(2),
      );
      expect(
        find.textContaining(l10n.assistant.localContext(k: 64)),
        findsOneWidget,
      );
      expect(
        find.textContaining(l10n.assistant.localContext(k: 32)),
        findsOneWidget,
      );

      await tester.tap(find.text(l10n.assistant.localImport));
      for (
        var i = 0;
        i < 50 && store.status(.chat27).value.phase != ModelPhase.installed;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }

      expect(picker.lastExtensions, ['gguf']);
      expect(store.status(.chat27).value.phase, ModelPhase.installed);
    },
  );

  testWidgets(
    'DesktopLocalModelsPage surfaces file error toast when a batch import partially fails',
    (tester) async {
      final mainBytes = utf8.encode('gguf-27b-main');
      final draftBytes = utf8.encode('gguf-27b-dflash2-draft');
      final mainFile = File(p.join(temp.path, 'main.gguf'))
        ..writeAsBytesSync(mainBytes);
      final picker = _Picker([
        XFile(mainFile.path),
        XFile(p.join(temp.path, 'missing-draft.gguf')),
      ]);
      final store = createStore(
        36,
        catalog: [
          for (final role in ModelRole.values)
            CatalogModel(
              role,
              [
                (
                  name: '${role.name}.gguf',
                  bytes: role == .chat27 ? mainBytes.length : 99,
                  sha256: role == .chat27
                      ? sha256.convert(mainBytes).toString()
                      : 'b' * 64,
                  sources: {.huggingFace: 'a', .modelScope: 'b'},
                ),
              ],
              draft: role == .chat27
                  ? (
                      name: 'draft.gguf',
                      bytes: draftBytes.length,
                      sha256: sha256.convert(draftBytes).toString(),
                      sources: {.huggingFace: 'a', .modelScope: 'b'},
                    )
                  : null,
            ),
        ],
      );

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 800);
      addTearDown(tester.view.reset);

      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            physicalMemoryProvider.overrideWith((_) async => 36 << 30),
            localModelsProvider.overrideWithValue(store),
            filePickerProvider.overrideWithValue(picker),
            indexingPercentProvider.overrideWithValue(null),
          ],
          child: TranslationProvider(
            child: MuiTestApp(
              navigatorKey: key,
              density: const MuiDensity.pointer(),
              builder: (_, child) =>
                  MToastHost(navigatorKey: key, child: child!),
              home: const DesktopLocalModelsPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(l10n.assistant.localImport));
      await tester.pump();
      for (
        var i = 0;
        i < 50 &&
            (store.status(.chat27).value.phase != ModelPhase.paused ||
                find.text(l10n.common.cancel).evaluate().isNotEmpty);
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pump();

      expect(store.status(.chat27).value.phase, ModelPhase.paused);
      expect(find.text(l10n.diary.modelFileError), findsOneWidget);
      expect(find.text(l10n.assistant.localImportDone(count: 1)), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'DesktopLocalModelsPage Cancel button aborts running multi-file import without error toast',
    (tester) async {
      final mainBytes = utf8.encode('gguf-27b-main-cancel');
      final draftBytes = utf8.encode('gguf-27b-draft-cancel');
      final mainFile = File(p.join(temp.path, 'main-c.gguf'))
        ..writeAsBytesSync(mainBytes);
      final draftFile = File(p.join(temp.path, 'draft-c.gguf'))
        ..writeAsBytesSync(draftBytes);
      final picker = _Picker([XFile(mainFile.path), XFile(draftFile.path)]);
      final unblock = Completer<int>();
      final store = createStore(
        36,
        prepare: (_) => unblock.future,
        catalog: [
          for (final role in ModelRole.values)
            CatalogModel(
              role,
              [
                (
                  name: '${role.name}.gguf',
                  bytes: role == .chat27 ? mainBytes.length : 99,
                  sha256: role == .chat27
                      ? sha256.convert(mainBytes).toString()
                      : 'b' * 64,
                  sources: {.huggingFace: 'a', .modelScope: 'b'},
                ),
              ],
              draft: role == .chat27
                  ? (
                      name: 'draft.gguf',
                      bytes: draftBytes.length,
                      sha256: sha256.convert(draftBytes).toString(),
                      sources: {.huggingFace: 'a', .modelScope: 'b'},
                    )
                  : null,
            ),
        ],
      );

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 800);
      addTearDown(tester.view.reset);

      final showPage = ValueNotifier(true);
      addTearDown(showPage.dispose);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            physicalMemoryProvider.overrideWith((_) async => 36 << 30),
            localModelsProvider.overrideWithValue(store),
            filePickerProvider.overrideWithValue(picker),
            indexingPercentProvider.overrideWithValue(null),
          ],
          child: TranslationProvider(
            child: ValueListenableBuilder(
              valueListenable: showPage,
              builder: (_, visible, _) => MuiTestApp(
                navigatorKey: key,
                density: const MuiDensity.pointer(),
                builder: (_, child) =>
                    MToastHost(navigatorKey: key, child: child!),
                home: visible
                    ? const DesktopLocalModelsPage()
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(l10n.assistant.localImport));
      await tester.pump();
      for (
        var i = 0;
        i < 20 && store.status(.chat27).value.phase != ModelPhase.verifying;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(find.text(l10n.common.cancel), findsOneWidget);

      // Unmount and remount DesktopLocalModelsPage mid-import (simulating closing & reopening Settings).
      showPage.value = false;
      await tester.pump();
      expect(find.text(l10n.common.cancel), findsNothing);
      showPage.value = true;
      await tester.pump();
      expect(find.text(l10n.common.cancel), findsOneWidget);

      await tester.tap(find.text(l10n.common.cancel));
      unblock.complete(1 << 40);
      for (
        var i = 0;
        i < 20 && find.text(l10n.common.cancel).evaluate().isNotEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(store.status(.chat27).value.phase, ModelPhase.absent);
      expect(find.text(l10n.assistant.localImport), findsOneWidget);
      expect(find.text(l10n.assistant.localImportNoMatch), findsNothing);
      expect(find.text(l10n.diary.modelFileError), findsNothing);
    },
  );

  test('ModelStatusLabels.fraction guards total <= 0, clamps overflow, and shows paused progress', () {
    const downloadingZero = (
      phase: ModelPhase.downloading,
      received: 100,
      speed: 0,
      missing: 0,
    );
    expect(downloadingZero.fraction(0), isNull);

    const downloadingOver = (
      phase: ModelPhase.downloading,
      received: 1200,
      speed: 10,
      missing: 0,
    );
    expect(downloadingOver.fraction(1000), 1.0);

    const pausedHalf = (
      phase: ModelPhase.paused,
      received: 500,
      speed: 0,
      missing: 0,
    );
    expect(pausedHalf.fraction(1000), 0.5);

    const pausedZero = (
      phase: ModelPhase.paused,
      received: 0,
      speed: 0,
      missing: 0,
    );
    expect(pausedZero.fraction(1000), isNull);
  });

  testWidgets(
    'DesktopLocalModelsPage shows spinner while memory loads and hardware-unsupported copy when unavailable',
    (tester) async {
      final memoryCompleter = Completer<int?>();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            physicalMemoryProvider.overrideWith((_) => memoryCompleter.future),
            localModelsProvider.overrideWithValue(null),
          ],
          child: TranslationProvider(
            child: const MuiTestApp(
              density: MuiDensity.pointer(),
              home: DesktopLocalModelsPage(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(MSpinner), findsOneWidget);
      expect(find.text(l10n.assistant.localHardwareUnsupported), findsNothing);

      memoryCompleter.complete(8 << 30);
      await tester.pumpAndSettle();
      expect(find.byType(MSpinner), findsNothing);
      expect(
        find.text(l10n.assistant.localHardwareUnsupported),
        findsOneWidget,
      );
    },
  );
}
