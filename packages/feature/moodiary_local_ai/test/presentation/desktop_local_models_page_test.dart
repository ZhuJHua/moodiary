import 'dart:async';
import 'dart:convert';
import 'dart:io' hide HttpException;

import 'package:crypto/crypto.dart';
import 'package:fast_llama/fast_llama.dart' show HardwareInfo;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_local_ai/moodiary_local_ai.dart';
import 'package:moodiary_local_ai/src/models/local_models.dart';
import 'package:moodiary_local_ai/src/models/model_catalog.dart';
import 'package:moodiary_local_ai/src/presentation/desktop_local_models_page.dart';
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

HardwareInfo _unified(int gb) =>
    HardwareInfo(ramBytes: gb << 30, vramBytes: gb << 30, unified: true);

void main() {
  setUpAll(setupPluralResolvers);
  late Directory temp;

  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    temp = Directory.systemTemp.createTempSync('local-models-ui-');
    addTearDown(() => temp.delete(recursive: true));
  });

  ModelStore createStore({
    HardwareInfo? hardware,
    List<CatalogModel>? catalog,
    Future<int> Function(String)? prepare,
  }) {
    final store = ModelStore(
      root: temp.path,
      http: _Http(),
      tokenFactory: () async => _Token(),
      prepare: prepare ?? (_) async => 1 << 40,
      hardware: hardware ?? _unified(36),
      catalog: catalog,
    );
    addTearDown(store.close);
    return store;
  }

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
            localHardwareProvider.overrideWith((_) async => _unified(36)),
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
            localHardwareProvider.overrideWith((_) async => _unified(36)),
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
        i < 500 && store.status(.chat27).value.phase != ModelPhase.verifying;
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
        i < 500 && find.text(l10n.common.cancel).evaluate().isNotEmpty;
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

  testWidgets(
    'DesktopLocalModelsPage shows spinner while hardware loads and unsupported copy when unavailable',
    (tester) async {
      final hardwareCompleter = Completer<HardwareInfo?>();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            localHardwareProvider.overrideWith((_) => hardwareCompleter.future),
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

      hardwareCompleter.complete(_unified(8));
      await tester.pumpAndSettle();
      expect(find.byType(MSpinner), findsNothing);
      expect(
        find.text(l10n.assistant.localHardwareUnsupported),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'DesktopLocalModelsPage displays VRAM and RAM on Windows discrete GPU and remove-only requirements',
    (tester) async {
      const hardware = HardwareInfo(
        ramBytes: 51024044032,
        vramBytes: 16303 << 20,
        unified: false,
      );
      final hash = 'a' * 64;
      for (final role in [ModelRole.chat27, ModelRole.chat35q6]) {
        final dir = Directory(p.join(temp.path, role.name, hash))
          ..createSync(recursive: true);
        File(p.join(dir.path, '${role.name}.gguf'))
            .writeAsBytesSync([1, 2, 3, 4]);
      }
      final populated = createStore(
        hardware: hardware,
        catalog: [
          for (final role in ModelRole.values)
            CatalogModel(role, [
              (
                name: '${role.name}.gguf',
                bytes: 4,
                sha256: hash,
                sources: {.huggingFace: 'a', .modelScope: 'b'},
              ),
            ]),
        ],
      );

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 1000);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            localHardwareProvider.overrideWith((_) async => hardware),
            localModelsProvider.overrideWithValue(populated),
            indexingPercentProvider.overrideWithValue(null),
          ],
          child: TranslationProvider(
            child: const MuiTestApp(
              platform: TargetPlatform.windows,
              density: MuiDensity.pointer(),
              home: DesktopLocalModelsPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(l10n.assistant.localMemoryDiscrete(vram: 16, ram: 48)),
        findsOneWidget,
      );
      expect(find.text(l10n.assistant.localRecommended), findsOneWidget);
      expect(
        find.textContaining(
          l10n.assistant.localRequiredDiscrete(vram: 24, ram: 16),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          l10n.assistant.localRequiredDiscreteTotal(
            vram: 16,
            ram: 48,
            total: 72,
          ),
        ),
        findsOneWidget,
      );
    },
  );
}
