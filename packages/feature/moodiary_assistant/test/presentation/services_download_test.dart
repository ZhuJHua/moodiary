import 'dart:async';
import 'dart:io' show Directory, File;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_ml/moodiary_ml.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Token extends Fake implements CancelToken {
  final stopped = Completer<void>();
  bool disposed = false;
  @override
  void cancel() => stopped.complete();
  @override
  bool isCancelled() => stopped.isCompleted;
  @override
  void dispose() => disposed = true;
}

class _Client extends Fake implements IHttpClient {
  _Token? token;
  late void Function(int, int) report;
  @override
  Future<void> downloadFile(
    String url,
    String destPath, {
    Map<String, dynamic>? headers,
    void Function(int, int)? onProgress,
    Duration? timeout,
    bool silent = false,
    CancelToken? cancel,
  }) async {
    File(destPath).writeAsStringSync('data');
    if (onProgress == null) return;
    report = onProgress;
    token = cancel! as _Token;
    await token!.stopped.future;
    throw const HttpException(.unknown, 'cancelled');
  }
}

class _Models extends EmbeddingModelManager {
  _Models(super.http, this.root);
  final Directory root;
  @override
  Future<CancelToken> createDownloadToken() async => _Token();
  @override
  String modelPathOf(EmbeddingModelSpec spec) =>
      File.fromUri(root.uri.resolve(spec.modelFileName)).path;
  @override
  String tokenizerPathOf(EmbeddingModelSpec spec) =>
      File.fromUri(root.uri.resolve(spec.tokenizerFileName)).path;
}

class _Index extends Fake implements EmbedIndexService {}

void main() {
  setUpAll(setupPluralResolvers);
  for (final (close, desktop) in [
    (false, false),
    (true, false),
    (true, true),
  ]) {
    testWidgets(
      desktop
          ? 'desktop can resume progress and cancel after closing the picker'
          : close
          ? 'dismissing the picker leaves the transfer running'
          : 'model progress and cancellation restore an uninstalled row without an error',
      (tester) async {
        KVStore.installForTesting(MemoryKVStorage());
        SecureKVStore.installForTesting(MemorySecureKVStorage());
        addTearDown(KVStore.resetForTesting);
        addTearDown(SecureKVStore.resetForTesting);
        MoodiaryKVs.assistantEnabled.set(false);
        final root = Directory.systemTemp.createTempSync('embedding-');
        addTearDown(() => root.deleteSync(recursive: true));
        final client = _Client();
        final manager = _Models(client, root);
        final spec = embeddingModelCatalog.single;
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              embeddingModelManagerProvider.overrideWithValue(manager),
              embedIndexServiceProvider.overrideWithValue(_Index()),
            ],
            child: TranslationProvider(
              child: MuiTestApp(
                navigatorKey: key,
                builder: (_, child) =>
                    MToastHost(navigatorKey: key, child: child!),
                density: close
                    ? const MuiDensity.pointer()
                    : const MuiDensity.touch(),
                home: desktop
                    ? const DesktopServicesPage()
                    : const MobileServicesPage(),
              ),
            ),
          ),
        );
        Future<void> until(bool Function() ready) async {
          for (var i = 0; i < 100 && !ready(); i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(ready(), isTrue);
        }

        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.app.semanticModelTitle));
        await tester.pumpAndSettle();
        await tester.tap(find.text(spec.displayName));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.app.semanticEnableConfirm));
        await tester.pumpAndSettle();
        await until(() => client.token != null);
        final token = client.token!;
        client.report(381 << 20, 0);
        await tester.pump();
        expect(
          find.text(l10n.app.semanticDownloading(percent: 64)),
          desktop ? findsNWidgets(2) : findsOneWidget,
        );
        client.report(381 << 20, 596 << 20);
        await tester.pump();
        expect(
          find.textContaining(desktop ? '381 / 596 MB' : '64% · 381 / 596 MB'),
          findsOneWidget,
        );
        final cancel = find.widgetWithText(
          MButton,
          l10n.app.semanticCancelDownload,
        );
        expect(tester.widget<MButton>(cancel).variant, MButtonVariant.danger);
        if (close) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(cancel, findsNothing);
          expect(token.isCancelled(), isFalse);
          expect(token.disposed, isFalse);
          if (!desktop) {
            token.cancel();
          } else {
            client.report(400 << 20, 596 << 20);
            await tester.pump();
            expect(
              find.text(l10n.app.semanticDownloading(percent: 67)),
              findsOneWidget,
            );
            await tester.tap(find.text(l10n.app.semanticModelTitle));
            await tester.pumpAndSettle();
            expect(find.byType(MProgressBar), findsOneWidget);
            await tester.tap(cancel);
          }
        } else {
          await tester.tap(cancel);
        }
        await until(() => token.disposed);
        await tester.pump(const Duration(milliseconds: 300));
        expect(token.isCancelled(), isTrue);
        expect(manager.active, isNull);
        expect(manager.isDownloaded(spec), isFalse);
        expect(root.listSync().where((f) => f.path.endsWith('.part')), isEmpty);
        expect(find.text(l10n.app.servicesModelDownloadFailed), findsNothing);
        expect(find.text(l10n.app.semanticEnableFailed), findsNothing);
        expect(cancel, findsNothing);
        if (!close) {
          await tester.tap(find.text(spec.displayName));
          await tester.pumpAndSettle();
          expect(find.text(l10n.app.semanticEnableConfirm), findsOneWidget);
        }
      },
    );
  }
}
